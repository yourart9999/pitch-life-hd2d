class_name UITokens
extends RefCounted
## FC 26 x Pitch Life HD-2D Design System Tokens, Role Themes, Pixel Icons & Character Portraits.
## Standalone leaf class with zero dependency on UIFactory or RoleSystem.

# Surface & Neutral Palette (Obsidian Night Stadium + Crisp Slate Borders)
const BG_OBSIDIAN := Color(0x0B / 255.0, 0x0F / 255.0, 0x19 / 255.0, 0.97)
const BG_SURFACE := Color(0x13 / 255.0, 0x1A / 255.0, 0x2A / 255.0, 0.96)
const BG_CARD := Color(0x19 / 255.0, 0x22 / 255.0, 0x36 / 255.0, 0.96)
const BG_ELEVATED := Color(0x22 / 255.0, 0x2E / 255.0, 0x47 / 255.0, 0.98)
const BORDER_SUBTLE := Color(0x38 / 255.0, 0x4A / 255.0, 0x6B / 255.0, 0.72)
const BORDER_STRONG := Color(0x57 / 255.0, 0x6F / 255.0, 0x96 / 255.0, 0.90)

# Typography & Semantic Status Palette
const TEXT_PRIMARY := Color(0xF4 / 255.0, 0xF8 / 255.0, 0xFF / 255.0, 1.0)
const TEXT_MUTED := Color(0xA0 / 255.0, 0xB2 / 255.0, 0xD0 / 255.0, 1.0)
const COL_SUCCESS := Color(0x1E / 255.0, 0xC8 / 255.0, 0x78 / 255.0, 1.0)  # #1EC878
const COL_WARNING := Color(0xE8 / 255.0, 0x9B / 255.0, 0x26 / 255.0, 1.0)  # #E89B26
const COL_DANGER := Color(0xE5 / 255.0, 0x44 / 255.0, 0x4D / 255.0, 1.0)   # #E5444D
const COL_INFO := Color(0x2A / 255.0, 0x8B / 255.0, 0xF2 / 255.0, 1.0)     # #2A8BF2
const COL_GOLD := Color(0xF7 / 255.0, 0xC9 / 255.0, 0x40 / 255.0, 1.0)     # #F7C940

# Canonical Role Accents (exact hex per PROJECT.md Contract #1)
const ROLE_PLAYER_ACCENT := COL_SUCCESS                                     # #1EC878
const ROLE_PLAYER_DARK := Color(0x0B / 255.0, 0x4D / 255.0, 0x30 / 255.0, 1.0)
const ROLE_PLAYER_SOFT := Color(0x1E / 255.0, 0xC8 / 255.0, 0x78 / 255.0, 0.16)

const ROLE_COACH_ACCENT := COL_INFO                                         # #2A8BF2
const ROLE_COACH_DARK := Color(0x10 / 255.0, 0x39 / 255.0, 0x6B / 255.0, 1.0)
const ROLE_COACH_SOFT := Color(0x2A / 255.0, 0x8B / 255.0, 0xF2 / 255.0, 0.16)

const ROLE_BOARD_ACCENT := COL_WARNING                                      # #E89B26
const ROLE_BOARD_DARK := Color(0x5C / 255.0, 0x3A / 255.0, 0x0C / 255.0, 1.0)
const ROLE_BOARD_SOFT := Color(0xE8 / 255.0, 0x9B / 255.0, 0x26 / 255.0, 0.16)

# Scale, Radii & Touch Constants
const TOUCH_MIN_H := 48
const RADIUS_SM := 8
const RADIUS_MD := 12
const RADIUS_LG := 16
const FONT_HERO := 32
const FONT_H1 := 22
const FONT_H2 := 18
const FONT_H3 := 16
const FONT_BODY := 15
const FONT_SUB := 14
const FONT_CAPTION := 12

# Pure String-only path lookup cache (holds zero Resource/Object references -> zero exit leaks).
static var _icon_path_cache: Dictionary = {}


static func role_theme(role: String) -> Dictionary:
	match role.strip_edges().to_lower():
		"coach":
			return {
				"accent": ROLE_COACH_ACCENT,
				"accent_dark": ROLE_COACH_DARK,
				"accent_soft": ROLE_COACH_SOFT,
				"badge": "COACH",
				"title": "โค้ชผู้จัดการทีม",
				"subtitle": "วางแท็กติก • จัด 11 ตัวจริง • ส่งแมวมอง",
				"sprite_path": "res://assets/sprites/coach.png",
				"icon_key": "coach",
			}
		"board":
			return {
				"accent": ROLE_BOARD_ACCENT,
				"accent_dark": ROLE_BOARD_DARK,
				"accent_soft": ROLE_BOARD_SOFT,
				"badge": "BOARD",
				"title": "บอร์ดบริหารสโมสร",
				"subtitle": "คลังการเงิน • อนุมัติซื้อขาย • สัญญา & สนาม",
				"sprite_path": "res://assets/sprites/board.png",
				"icon_key": "board",
			}
		_:
			return {
				"accent": ROLE_PLAYER_ACCENT,
				"accent_dark": ROLE_PLAYER_DARK,
				"accent_soft": ROLE_PLAYER_SOFT,
				"badge": "PLAYER",
				"title": "นักเตะอาชีพ",
				"subtitle": "ลงสนาม 2.5D • พัฒนาฝีเท้า • ใช้ชีวิต 24 ชม.",
				"sprite_path": "res://assets/sprites/player.png",
				"icon_key": "player",
			}


static func get_icon(icon_key: String) -> Texture2D:
	var key: String = icon_key.strip_edges().to_lower()
	if key.ends_with(".png"):
		key = key.substr(0, key.length() - 4)
	const ALIASES: Dictionary = {"people": "team", "gift": "star", "food": "shop", "life": "home", "job": "briefcase", "league": "trophy", "match": "stadium"}
	if ALIASES.has(key):
		key = str(ALIASES[key])

	if _icon_path_cache.has(key):
		var cached_path: String = str(_icon_path_cache[key])
		if cached_path != "":
			var cached_tex := load(cached_path) as Texture2D
			if cached_tex != null:
				return cached_tex
		return _make_placeholder_icon(key)

	var candidates: Array[String] = []
	if key != "":
		if key.begins_with("ui_"):
			candidates.append("res://assets/icons/%s.png" % key)
		else:
			candidates.append("res://assets/icons/ui_%s.png" % key)
			candidates.append("res://assets/icons/%s.png" % key)

	for path: String in candidates:
		if ResourceLoader.exists(path):
			var loaded := load(path) as Texture2D
			if loaded != null:
				_icon_path_cache[key] = path
				return loaded

	_icon_path_cache[key] = ""
	return _make_placeholder_icon(key)


static func get_character_portrait(sprite_key: String) -> AtlasTexture:
	var key: String = sprite_key.strip_edges().to_lower()
	if key.begins_with("res://assets/sprites/"):
		key = key.substr("res://assets/sprites/".length())
	if key.ends_with(".png"):
		key = key.substr(0, key.length() - 4)
	if key == "":
		key = "player"

	var path: String = "res://assets/sprites/%s.png" % key
	if not ResourceLoader.exists(path):
		path = "res://assets/sprites/player.png"

	var sheet: Texture2D = null
	if ResourceLoader.exists(path):
		sheet = load(path) as Texture2D
	if sheet == null:
		sheet = _make_placeholder_icon(key)

	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	var frame_w: int = mini(32, maxi(1, int(sheet.get_width())))
	var frame_h: int = mini(32, maxi(1, int(sheet.get_height())))
	atlas.region = Rect2(0.0, 0.0, float(frame_w), float(frame_h))
	atlas.filter_clip = true
	return atlas


static func clear_caches() -> void:
	_icon_path_cache.clear()


static func _make_placeholder_icon(seed_key: String) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var h: int = absi(seed_key.hash())
	var hue: float = float(h % 360) / 360.0
	var fill_col: Color = Color.from_hsv(hue, 0.58, 0.84, 1.0) if seed_key != "" else COL_INFO
	var border_col := Color(0x0E / 255.0, 0x12 / 255.0, 0x1C / 255.0, 1.0)
	var hi_col: Color = fill_col.lightened(0.32)
	for y in range(1, 15):
		for x in range(1, 15):
			var is_corner: bool = (x == 1 or x == 14) and (y == 1 or y == 14)
			if is_corner:
				continue
			var is_edge: bool = (x == 1 or x == 14 or y == 1 or y == 14)
			img.set_pixel(x, y, border_col if is_edge else fill_col)
	for y in range(6, 10):
		for x in range(6, 10):
			img.set_pixel(x, y, hi_col)
	return ImageTexture.create_from_image(img)
