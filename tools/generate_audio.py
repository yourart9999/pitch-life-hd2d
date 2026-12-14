#!/usr/bin/env python3
"""Generates clean, warm procedural WAV BGM loops and SFX (zero external dependencies)."""

import math
import os
import random
import struct
import wave

OUT_DIR = "/home/antigravity/pitch-life-hd2d/assets/audio"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 22050


def write_wav(filename, samples):
    path = os.path.join(OUT_DIR, filename)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        clamped = [max(-32767, min(32767, int(s * 32767.0))) for s in samples]
        wf.writeframes(struct.pack("<" + "h" * len(clamped), *clamped))


def env(t, dur, atk=0.01, rel=0.08):
    if t < atk:
        return t / max(atk, 1e-5)
    if t > dur - rel:
        return max(0.0, (dur - t) / max(rel, 1e-5))
    return 1.0


def tri(phase):
    return 2.0 * abs(2.0 * (phase % 1.0) - 1.0) - 1.0


def gen_bgm_loop(filename, chords, melody, bpm=108.0, upbeat=False):
    beat = 60.0 / bpm
    total_beats = len(chords) * 4
    dur = total_beats * beat
    n = int(dur * SR)
    buf = [0.0] * n

    for ci, chord in enumerate(chords):
        t0 = ci * 4 * beat
        t1 = (ci + 1) * 4 * beat
        i0, i1 = int(t0 * SR), min(n, int(t1 * SR))
        for i in range(i0, i1):
            t = (i - i0) / SR
            local_e = env(t, 4 * beat, 0.04, 0.12)
            # Soft warm pad + triangle bass
            val = 0.0
            for f in chord:
                val += math.sin(2 * math.pi * f * (i / SR)) * 0.065
            bass_f = chord[0] * 0.5
            beat_pos = (t / beat) % 1.0
            bass_env = max(0.0, 1.0 - beat_pos * 1.4)
            val += tri(bass_f * (i / SR)) * 0.12 * bass_env
            if upbeat and beat_pos < 0.04:
                # Light kick pulse
                val += math.sin(2 * math.pi * (95 - beat_pos * 1200) * beat_pos) * 0.14
            buf[i] += val * local_e

    # Melody line (8th notes)
    step = beat * 0.5
    for mi, freq in enumerate(melody):
        if freq <= 0:
            continue
        t0 = mi * step
        i0 = int(t0 * SR)
        nd = int(step * 0.85 * SR)
        for j in range(nd):
            idx = i0 + j
            if idx >= n:
                break
            t = j / SR
            e = env(t, step * 0.85, 0.01, 0.06)
            buf[idx] += (math.sin(2 * math.pi * freq * (idx / SR)) * 0.11 + tri(freq * (idx / SR)) * 0.05) * e

    write_wav(filename, buf)


def gen_sfx():
    # Click
    write_wav("sfx_click.wav", [
        math.sin(2 * math.pi * 780 * (i / SR)) * env(i / SR, 0.055, 0.002, 0.04) * 0.35
        for i in range(int(0.055 * SR))
    ])

    # Ball Kick (punchy low thump)
    kick = []
    for i in range(int(0.14 * SR)):
        t = i / SR
        f = 180.0 * math.exp(-t * 22.0) + 48.0
        kick.append((math.sin(2 * math.pi * f * t) * 0.65 + random.uniform(-0.12, 0.12) * math.exp(-t * 35.0)) * env(t, 0.14, 0.002, 0.09))
    write_wav("sfx_kick.wav", kick)

    # Referee Whistle (trilled 2.7kHz)
    wh = []
    for i in range(int(0.42 * SR)):
        t = i / SR
        trill = 1.0 + 0.04 * math.sin(2 * math.pi * 34.0 * t)
        wh.append(math.sin(2 * math.pi * 2650.0 * trill * t) * env(t, 0.42, 0.02, 0.08) * 0.38)
    write_wav("sfx_whistle.wav", wh)

    # Goal Cheer + Fanfare
    goal = []
    notes = [523.25, 659.25, 783.99, 1046.5]
    for i in range(int(1.25 * SR)):
        t = i / SR
        ni = min(len(notes) - 1, int(t / 0.18))
        fanfare = math.sin(2 * math.pi * notes[ni] * t) * 0.22 + tri(notes[ni] * t) * 0.12
        crowd = random.uniform(-1.0, 1.0) * 0.16 * env(t, 1.25, 0.08, 0.35)
        goal.append((fanfare * env(t, 1.25, 0.02, 0.30)) + crowd)
    write_wav("sfx_goal.wav", goal)

    # Gift Love (bright arpeggio)
    love = []
    lnotes = [523.25, 659.25, 783.99, 1046.5]
    for i in range(int(0.48 * SR)):
        t = i / SR
        f = lnotes[min(3, int(t / 0.11))]
        love.append(math.sin(2 * math.pi * f * t) * env(t, 0.48, 0.01, 0.12) * 0.38)
    write_wav("sfx_gift_love.wav", love)

    # Gift Polite (warm two-note chime)
    pol = []
    for i in range(int(0.28 * SR)):
        t = i / SR
        f = 440.0 if t < 0.12 else 554.37
        pol.append(math.sin(2 * math.pi * f * t) * env(t, 0.28, 0.01, 0.09) * 0.30)
    write_wav("sfx_gift_polite.wav", pol)

    # Gift Reject (low descending buzz)
    rej = []
    for i in range(int(0.32 * SR)):
        t = i / SR
        f = 240.0 if t < 0.15 else 175.0
        rej.append(tri(f * t) * env(t, 0.32, 0.01, 0.08) * 0.36)
    write_wav("sfx_gift_reject.wav", rej)

    # Bill alert
    bill = []
    for i in range(int(0.38 * SR)):
        t = i / SR
        f = 620.0 if int(t / 0.09) % 2 == 0 else 460.0
        bill.append(tri(f * t) * env(t, 0.38, 0.01, 0.05) * 0.34)
    write_wav("sfx_bill.wav", bill)

    # Coins
    coins = []
    for i in range(int(0.26 * SR)):
        t = i / SR
        f = 987.77 if t < 0.09 else 1318.5
        coins.append(math.sin(2 * math.pi * f * t) * env(t, 0.26, 0.005, 0.10) * 0.34)
    write_wav("sfx_coins.wav", coins)

    # Sleep lullaby
    slp = []
    snotes = [392.0, 329.63, 261.63]
    for i in range(int(0.65 * SR)):
        t = i / SR
        f = snotes[min(2, int(t / 0.20))]
        slp.append(math.sin(2 * math.pi * f * t) * env(t, 0.65, 0.03, 0.20) * 0.28)
    write_wav("sfx_sleep.wav", slp)

    # Shower water fizz
    shw = []
    prev = 0.0
    for i in range(int(0.55 * SR)):
        t = i / SR
        prev = prev * 0.72 + random.uniform(-1.0, 1.0) * 0.28
        shw.append(prev * env(t, 0.55, 0.05, 0.15) * 0.42)
    write_wav("sfx_shower.wav", shw)


if __name__ == "__main__":
    # Title BGM (warm nostalgic HD-2D football theme)
    gen_bgm_loop(
        "bgm_title.wav",
        [[261.63, 329.63, 392.0], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]],
        [523.25, 0, 659.25, 587.33, 523.25, 0, 392.0, 0, 440.0, 0, 523.25, 493.88, 440.0, 0, 329.63, 0,
         349.23, 0, 440.0, 523.25, 587.33, 0, 523.25, 0, 392.0, 440.0, 493.88, 587.33, 659.25, 0, 587.33, 0],
        bpm=96.0, upbeat=False
    )
    # Town BGM (chill cozy slice-of-life groove)
    gen_bgm_loop(
        "bgm_town.wav",
        [[293.66, 349.23, 440.0], [246.94, 293.66, 392.0], [261.63, 329.63, 392.0], [220.0, 261.63, 329.63]],
        [440.0, 0, 523.25, 0, 587.33, 523.25, 440.0, 0, 392.0, 0, 440.0, 0, 493.88, 0, 392.0, 0,
         523.25, 0, 587.33, 659.25, 523.25, 0, 392.0, 0, 440.0, 0, 392.0, 329.63, 349.23, 0, 329.63, 0],
        bpm=92.0, upbeat=False
    )
    # Match BGM (energetic stadium anthem)
    gen_bgm_loop(
        "bgm_match.wav",
        [[261.63, 329.63, 392.0], [196.0, 246.94, 293.66], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63]],
        [523.25, 523.25, 659.25, 783.99, 659.25, 0, 587.33, 659.25, 587.33, 493.88, 392.0, 493.88, 587.33, 0, 493.88, 0,
         440.0, 523.25, 659.25, 523.25, 659.25, 783.99, 880.0, 0, 783.99, 659.25, 587.33, 523.25, 587.33, 0, 659.25, 0],
        bpm=130.0, upbeat=True
    )
    gen_sfx()
    print("Generated all BGM and SFX WAV files successfully!")
