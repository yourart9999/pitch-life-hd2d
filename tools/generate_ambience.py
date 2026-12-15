#!/usr/bin/env python3
"""Generates procedural ambience loops + extra SFX for the 7-channel audio mixer.

Outputs (22050 Hz mono 16-bit WAV, zero external dependencies):
  amb_stadium.wav   - looping stadium crowd murmur (Ambience bus)
  amb_town.wav      - looping town street / birds ambience (Ambience bus)
  sfx_cheer.wav     - crowd cheer burst after goals (MatchSFX bus)
  sfx_notify.wav    - soft UI notification chime (UISFX bus)
  sfx_tab.wav       - short soft tab switch tick (UISFX bus)
"""

import math
import os
import random
import struct
import wave

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)
SR = 22050
random.seed(2612)


def write_wav(filename, samples):
    path = os.path.join(OUT_DIR, filename)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        clamped = [max(-32767, min(32767, int(s * 32767.0))) for s in samples]
        wf.writeframes(struct.pack("<" + "h" * len(clamped), *clamped))


def lowpass(buf, alpha):
    out = [0.0] * len(buf)
    prev = 0.0
    for i, v in enumerate(buf):
        prev = prev + alpha * (v - prev)
        out[i] = prev
    return out


def seamless(buf, fade_s=0.5):
    """Crossfade the tail into the head so the loop has no click."""
    f = int(fade_s * SR)
    head = buf[:f]
    body = buf[f:]
    for i in range(f):
        k = i / f
        body[-f + i] = body[-f + i] * (1.0 - k) + head[i] * k
    return body


def gen_stadium(dur=8.0):
    n = int(dur * SR)
    noise = [random.uniform(-1.0, 1.0) for _ in range(n)]
    murmur = lowpass(noise, 0.06)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        swell = 0.75 + 0.25 * math.sin(2 * math.pi * 0.18 * t) + 0.1 * math.sin(2 * math.pi * 0.53 * t)
        out[i] = murmur[i] * 1.9 * swell
    # Distant chants: soft vowel-like tones
    for c in range(6):
        start = random.uniform(0.3, dur - 1.6)
        f0 = random.choice([196.0, 220.0, 247.0])
        for i in range(int(start * SR), int((start + 1.2) * SR)):
            t = i / SR - start
            e = math.sin(math.pi * t / 1.2)
            out[i] += 0.035 * e * (math.sin(2 * math.pi * f0 * t) + 0.5 * math.sin(2 * math.pi * f0 * 2 * t))
    return seamless(out)


def gen_town(dur=8.0):
    n = int(dur * SR)
    noise = [random.uniform(-1.0, 1.0) for _ in range(n)]
    wind = lowpass(noise, 0.02)
    out = [w * 1.2 for w in wind]
    # Birds chirps
    for _ in range(9):
        start = random.uniform(0.2, dur - 0.5)
        f0 = random.uniform(2400.0, 3600.0)
        length = random.uniform(0.08, 0.18)
        for i in range(int(start * SR), int((start + length) * SR)):
            t = i / SR - start
            e = math.sin(math.pi * t / length)
            f = f0 + 900.0 * math.sin(2 * math.pi * 14 * t)
            out[i] += 0.05 * e * math.sin(2 * math.pi * f * t)
    # Distant scooter hum
    for i in range(int(2.0 * SR), int(4.5 * SR)):
        t = i / SR - 2.0
        e = math.sin(math.pi * t / 2.5)
        out[i] += 0.025 * e * math.sin(2 * math.pi * 92 * t) * (0.7 + 0.3 * math.sin(2 * math.pi * 23 * t))
    return seamless(out)


def gen_cheer(dur=1.8):
    n = int(dur * SR)
    noise = [random.uniform(-1.0, 1.0) for _ in range(n)]
    roar = lowpass(noise, 0.18)
    out = []
    for i in range(n):
        t = i / SR
        e = min(1.0, t / 0.12) * max(0.0, 1.0 - max(0.0, t - 0.6) / (dur - 0.6))
        out.append(roar[i] * 1.6 * e)
    return out


def gen_notify():
    out = []
    for f, d in ((880.0, 0.09), (1320.0, 0.16)):
        for i in range(int(d * SR)):
            t = i / SR
            e = min(1.0, t / 0.005) * math.exp(-t * 18)
            out.append(0.32 * e * math.sin(2 * math.pi * f * t))
    return out


def gen_tab():
    out = []
    for i in range(int(0.05 * SR)):
        t = i / SR
        e = math.exp(-t * 90)
        out.append(0.28 * e * math.sin(2 * math.pi * 1500.0 * t))
    return out


if __name__ == "__main__":
    write_wav("amb_stadium.wav", gen_stadium())
    write_wav("amb_town.wav", gen_town())
    write_wav("sfx_cheer.wav", gen_cheer())
    write_wav("sfx_notify.wav", gen_notify())
    write_wav("sfx_tab.wav", gen_tab())
    print("Generated ambience + extra SFX in", os.path.normpath(OUT_DIR))
