#!/usr/bin/env python3
"""Generates placeholder footstep sounds (stdlib only). Run: python3 tools/make_sounds.py"""
import math, random, struct, wave, os

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "game", "audio")


def write(name, samples):
    peak = max(1e-9, max(abs(x) for x in samples))
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x / peak * 0.9)) * 32767)) for x in samples))
    print("wrote", path)


def thud(seed, dur, lp, body_hz, decay):
    """Muffled stone/dirt footstep: low-passed noise burst plus a low thump."""
    rnd = random.Random(seed)
    out, y = [], 0.0
    for i in range(int(RATE * dur)):
        t = i / RATE
        y += lp * (rnd.uniform(-1, 1) - y)
        out.append(y * math.exp(-t * decay) + 0.9 * math.sin(2 * math.pi * body_hz * t) * math.exp(-t * decay * 1.3))
    return out


def scrape(seed, dur):
    """Dragged foot: rising then falling band of rough noise."""
    rnd = random.Random(seed)
    out, y = [], 0.0
    n = int(RATE * dur)
    for i in range(n):
        x = rnd.uniform(-1, 1)
        y = 0.55 * y + 0.45 * x  # gentle low-pass
        env = math.sin(math.pi * i / n) ** 2
        out.append((x - y) * env * (0.6 + 0.4 * rnd.random()))
    return out


for i, (lp, hz) in enumerate([(0.12, 70), (0.16, 80), (0.10, 62)], start=1):
    write(f"step_{i}.wav", thud(i, 0.22, lp, hz, 26))
write("ghost_step.wav", thud(11, 0.40, 0.08, 48, 14))
write("ghost_drag.wav", scrape(12, 0.55))


def heartbeat():
    """A seamless 1.1 s lub-dub loop. Each beat is a soft, rounded thud (no noise, no sharp
    attack, so it cannot read as a gunshot): a low note with a couple of harmonics so it is
    still audible on laptop speakers, swelling in over ~25 ms and fading out slowly."""
    n = int(RATE * 1.1)
    out = [0.0] * n

    def thud(start, f, amp, length):
        phase = 0.0
        for i in range(int(RATE * length)):
            t = i / RATE
            idx = (int(RATE * start) + i) % n           # wraps: seamless loop
            fr = f * (1.0 + 0.25 * math.exp(-t * 10))    # gentle settle, not a sharp pitch drop
            phase += 2 * math.pi * fr / RATE
            attack = min(1.0, t / 0.025)
            attack = attack * attack * (3 - 2 * attack)  # smooth ramp
            env = attack * math.exp(-t * 9.0)
            out[idx] += amp * env * (math.sin(phase) + 0.45 * math.sin(2 * phase) + 0.2 * math.sin(3 * phase))

    thud(0.00, 62, 1.0, 0.40)   # lub
    thud(0.33, 54, 0.7, 0.36)   # dub
    peak = max(abs(x) for x in out)
    return [0.8 * x / peak for x in out]


write("heartbeat.wav", heartbeat())


# --- Music layers: 8 s seamless loops (every frequency fits a whole number of cycles) ---
LOOP = 8.0


def music_calm():
    out = []
    for i in range(int(RATE * LOOP)):
        t = i / RATE
        lfo = 0.6 + 0.4 * math.sin(2 * math.pi * 0.25 * t)
        out.append(0.6 * math.sin(2 * math.pi * 55 * t)
                   + 0.4 * lfo * math.sin(2 * math.pi * 82.5 * t)
                   + 0.12 * (0.5 + 0.5 * math.sin(2 * math.pi * 0.125 * t)) * math.sin(2 * math.pi * 330 * t))
    return out


def music_tense():
    rnd = random.Random(99)
    out, y = [], 0.0
    for i in range(int(RATE * LOOP)):
        t = i / RATE
        trem = 0.7 + 0.3 * math.sin(2 * math.pi * 4 * t)
        swell = 0.65 + 0.35 * math.sin(2 * math.pi * 0.125 * t)
        y += 0.05 * (rnd.uniform(-1, 1) - y)
        tones = (0.5 * math.sin(2 * math.pi * 110 * t)      # a dissonant cluster
                 + 0.45 * math.sin(2 * math.pi * 116.25 * t)
                 + 0.35 * math.sin(2 * math.pi * 233.75 * t)
                 + 0.5 * math.sin(2 * math.pi * 41.25 * t))
        out.append(tones * trem * swell + 0.9 * y)
    return out


write("music_calm.wav", music_calm())
write("music_tense.wav", music_tense())


# --- Her voice (placeholders): hiss, rasping breath, screech ---
def hiss(seed, dur):
    """Long breathy hiss: high-passed noise swelling and fading."""
    rnd = random.Random(seed)
    out, y = [], 0.0
    n = int(RATE * dur)
    for i in range(n):
        x = rnd.uniform(-1, 1)
        y = 0.7 * y + 0.3 * x
        env = math.sin(math.pi * i / n) ** 1.5
        out.append((x - y) * env)
    return out


def rasp(seed, dur):
    """Dry rattling exhale: low growl (AM noise) with a throaty wobble."""
    rnd = random.Random(seed)
    out, y = [], 0.0
    n = int(RATE * dur)
    for i in range(n):
        t = i / RATE
        y += 0.25 * (rnd.uniform(-1, 1) - y)
        env = math.sin(math.pi * i / n) ** 2
        grit = 0.5 + 0.5 * math.sin(2 * math.pi * (38 + 6 * math.sin(2 * math.pi * 3 * t)) * t)
        out.append(y * grit * env + 0.25 * math.sin(2 * math.pi * 72 * t) * env * grit)
    return out


def screech(seed, dur):
    """Hunt cry: two dissonant sliding tones plus noise."""
    rnd = random.Random(seed)
    out = []
    n = int(RATE * dur)
    p1 = p2 = 0.0
    for i in range(n):
        t = i / RATE
        k = i / n
        env = min(1.0, t / 0.05) * math.exp(-k * 2.2)
        p1 += 2 * math.pi * (520 + 700 * k + 40 * math.sin(2 * math.pi * 11 * t)) / RATE
        p2 += 2 * math.pi * (557 + 640 * k) / RATE
        out.append(env * (math.sin(p1) + 0.8 * math.sin(p2) + 0.5 * rnd.uniform(-1, 1)))
    return out


write("ghost_hiss.wav", hiss(21, 1.8))
write("ghost_rasp.wav", rasp(22, 1.6))
write("ghost_screech.wav", screech(23, 1.3))
