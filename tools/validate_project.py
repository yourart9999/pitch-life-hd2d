#!/usr/bin/env python3
"""Static validator ensuring every res:// asset/scene/script reference resolves on disk
and confirming zero romance/girlfriend references remain in gameplay/UI code."""

from pathlib import Path
import argparse
import os
import re
import sys

ROOT = Path(__file__).resolve().parent.parent
EXCLUDE_DIRS = {".godot", ".git", ".agents", "build", "__pycache__"}
RES_SCAN_EXTS = (".gd", ".tscn", ".tres", ".godot", ".cfg")
ROMANCE_SCAN_EXTS = (".gd", ".tscn", ".tres", ".json", ".godot", ".cfg")
ROMANCE_SKIP_TOP_DIRS = {"tests", "tools"}

# Legacy disclaimer scheduled for removal in M5 (ui/shared/role_views.gd is owned by M5).
LEGACY_DISCLAIMER_FILE = "ui/shared/role_views.gd"

# Expanded res:// pattern captures template chars (%, {, }, <, >) so dynamic templates
# are skipped cleanly instead of truncating into false-positive missing prefixes.
RES_RE = re.compile(r'res://([A-Za-z0-9_./\-%{}<>]+)')
DYNAMIC_CONCAT_RE = re.compile(r'["\']\s*\+')
DYNAMIC_CHARS = frozenset("%{}<>")

# Active romance-free rules (English + Thai), carefully scoped against football/UI false positives
# (e.g. rollover, updating, แฟนบอล, คนรักสโมสร, อัปเดต, แคนดิเดต, พรีเมียร์ลีก).
ROMANCE_RULES = [
    (
        "en_unambiguous",
        re.compile(
            r'(?:romance|romantic|girlfriend|boyfriend|waifu|sweetheart|valentine)',
            re.IGNORECASE,
        ),
    ),
    (
        "en_bounded",
        re.compile(
            r'(?<![A-Za-z])(?:dating|lovers?|flirt(?:ing)?|marry|marriage)(?![A-Za-z])',
            re.IGNORECASE,
        ),
    ),
    (
        "th_fan",
        re.compile(
            r'(?<!ไม่มีระบบ)แฟน(?!บอล|ฟุตบอล|คลับ|ทีม|สโมสร|กีฬา|เจ้าบ้าน|ทีมเยือน|พันธุ์แท้)'
        ),
    ),
    (
        "th_romance",
        re.compile(
            r'จีบ'
            r'|คนรัก(?!สโมสร|ฟุตบอล|บอล|กีฬา|ครอบครัว)'
            r'|คบหา'
            r'|ความรัก'
            r'|แต่งงาน'
            r'|คู่รัก'
            r'|คู่ครอง'
            r'|หวานใจ'
            r'|วาเลนไทน์'
            r'|(?<!อัป)(?<!อัพ)(?<!แคนดิ)เด[ตท]'
            r'|ออกเด[ตท]'
            r'|นัดเด[ตท]'
            r'|ชวนเด[ตท]'
            r'|ไปเด[ตท]'
        ),
    ),
]
TH_DISCLAIMER_RE = re.compile(r'ไม่มีระบบแฟน')


def strip_gd_comment(line: str) -> str:
    """Strip GDScript # comments while preserving # inside quoted string literals (e.g. \"#1EC878\")."""
    in_quote = None
    escaped = False
    for idx, ch in enumerate(line):
        if escaped:
            escaped = False
            continue
        if ch == "\\" and in_quote is not None:
            escaped = True
            continue
        if in_quote is not None:
            if ch == in_quote:
                in_quote = None
            continue
        if ch in ('"', "'"):
            in_quote = ch
        elif ch == "#":
            return line[:idx]
    return line


def strip_line_for_ext(line: str, ext: str) -> str:
    if ext == ".gd":
        return strip_gd_comment(line)
    if ext in (".godot", ".cfg"):
        stripped = line.lstrip()
        if stripped.startswith(";"):
            return ""
    return line


def is_dynamic_res_match(line: str, match: re.Match) -> bool:
    rel = match.group(1)
    if rel.endswith("/") or any(c in rel for c in DYNAMIC_CHARS):
        return True
    tail = line[match.end():]
    if DYNAMIC_CONCAT_RE.match(tail):
        return True
    return False


def validate(strict: bool = False) -> int:
    missing: list[tuple[str, int, str]] = []
    romance_violations: list[tuple[str, int, str, str]] = []
    deferred_notes: list[tuple[str, int, str]] = []
    checked = 0
    romance_files_scanned = 0

    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)
        for fn in sorted(filenames):
            full = Path(dirpath) / fn
            ext = full.suffix.lower()
            if ext not in RES_SCAN_EXTS and ext not in ROMANCE_SCAN_EXTS:
                continue

            rel_path = full.relative_to(ROOT).as_posix()
            top_dir = rel_path.split("/", 1)[0] if "/" in rel_path else ""
            scan_res = ext in RES_SCAN_EXTS
            scan_romance = (ext in ROMANCE_SCAN_EXTS) and (top_dir not in ROMANCE_SKIP_TOP_DIRS)
            if scan_romance:
                romance_files_scanned += 1

            try:
                raw_lines = full.read_text(encoding="utf-8", errors="ignore").splitlines()
            except OSError as exc:
                missing.append((rel_path, 0, f"<unreadable: {exc}>"))
                continue

            for line_no, raw_line in enumerate(raw_lines, start=1):
                clean_line = strip_line_for_ext(raw_line, ext)
                if not clean_line:
                    continue

                if scan_res:
                    for m in RES_RE.finditer(clean_line):
                        if is_dynamic_res_match(clean_line, m):
                            continue
                        rel_res = m.group(1)
                        checked += 1
                        target = ROOT / rel_res
                        if not target.exists():
                            missing.append((rel_path, line_no, f"res://{rel_res}"))

                if scan_romance:
                    for rule_name, pattern in ROMANCE_RULES:
                        for rm in pattern.finditer(clean_line):
                            romance_violations.append(
                                (rel_path, line_no, rule_name, rm.group(0))
                            )
                    for dm in TH_DISCLAIMER_RE.finditer(clean_line):
                        if rel_path == LEGACY_DISCLAIMER_FILE and not strict:
                            deferred_notes.append((rel_path, line_no, dm.group(0)))
                        else:
                            romance_violations.append(
                                (rel_path, line_no, "th_disclaimer", dm.group(0))
                            )

    if deferred_notes:
        for src, line_no, token in deferred_notes:
            print(
                f"[NOTE] Deferred legacy disclaimer ({token}) in {src}:{line_no} "
                f"(scheduled for removal in M5; pass --strict to enforce fatal)."
            )

    failed = False
    if missing:
        failed = True
        print("BROKEN RES:// REFERENCES:")
        for src, line_no, ref in missing:
            print(f"  {src}:{line_no} -> {ref}")

    if romance_violations:
        failed = True
        print("ROMANCE-FREE POLICY VIOLATIONS:")
        for src, line_no, rule_name, token in romance_violations:
            print(f"  {src}:{line_no} [{rule_name}] -> {token!r}")

    if failed:
        return 1

    print(
        f"Validator PASS: {checked} res:// references verified, 0 broken paths, "
        f"0 romance violations ({romance_files_scanned} gameplay/UI files scanned)."
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Validate Pitch Life HD-2D res:// references and romance-free policy."
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="Treat legacy deferred disclaimer in ui/shared/role_views.gd as fatal.",
    )
    args = parser.parse_args()
    return validate(strict=args.strict)


if __name__ == "__main__":
    sys.exit(main())
