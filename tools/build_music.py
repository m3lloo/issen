"""Compose the game music into assets/audio/*.wav.

Usage (from the project root):  python tools/build_music.py

Everything is synthesized from scratch (plucked strings via Karplus-Strong,
taiko drums, breathy flute, drones) in the Hirajoshi scale, so there are no
third-party samples to license. Loops are rendered with wrap-around so they
repeat seamlessly. Replace any file with a better recording of the same name
(and note its license in assets/audio/LICENSES.md).
"""
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets/audio"
SR = 24000
rng = np.random.default_rng(11)

# Hirajoshi in D: D E F A Bb
NOTE = {
    "D2": 73.42, "A2": 110.0, "Bb2": 116.54,
    "D3": 146.83, "E3": 164.81, "F3": 174.61, "A3": 220.0, "Bb3": 233.08,
    "D4": 293.66, "E4": 329.63, "F4": 349.23, "A4": 440.0, "Bb4": 466.16,
    "D5": 587.33, "E5": 659.25, "F5": 698.46, "A5": 880.0, "Bb5": 932.33,
}


def write(name, data):
    data = np.tanh(np.asarray(data, dtype=float) * 1.1)  # gentle glue/limiter
    peak = np.max(np.abs(data)) or 1
    pcm = np.int16(data / peak * 0.92 * 32767)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"{name}: {len(pcm) / SR:.1f}s")


def place(mix, s, t, g=1.0):
    """Add sample [s] at time t, wrapping around the end (for seamless loops)."""
    n = len(mix)
    i = int(t * SR) % n
    first = min(len(s), n - i)
    mix[i:i + first] += s[:first] * g
    rest = len(s) - first
    if rest > 0:
        mix[:rest] += s[first:first + rest] * g


def pluck(freq, dur, damp=0.9965, bright=0.5):
    """Karplus-Strong string (koto / shamisen-ish)."""
    n = int(SR * dur)
    N = max(2, int(SR / freq))
    buf = list(rng.uniform(-1, 1, N) * bright + rng.uniform(-1, 1, N) * (1 - bright) * 0.3)
    out = [0.0] * n
    for i in range(n):
        j = i % N
        k = (j + 1) % N
        v = buf[j]
        out[i] = v
        buf[j] = damp * 0.5 * (v + buf[k])
    arr = np.array(out)
    fade = np.minimum(1, (n - np.arange(n)) / (SR * 0.05))
    return arr * fade


def taiko(dur=0.55, pitch=62, hit=1.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * np.cumsum(pitch * 2.0 * np.exp(-t * 9) + pitch * 0.85) / SR)
    body *= np.exp(-t * 7.5)
    skin = rng.standard_normal(n) * np.exp(-t * 55) * 0.55
    skin = np.convolve(skin, np.ones(3) / 3, mode="same")
    return (body * 1.0 + skin) * hit


def shime(dur=0.18, hit=1.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * 330 * t) * np.exp(-t * 38)
    noise = rng.standard_normal(n) * np.exp(-t * 45)
    return (tone * 0.5 + noise * 0.45) * hit


def tick(dur=0.06):
    n = int(SR * dur)
    t = np.arange(n) / SR
    x = rng.standard_normal(n)
    x = x - np.convolve(x, np.ones(6) / 6, mode="same")  # high-passed
    return x * np.exp(-t * 90) * 0.45


def flute(freq, dur, vib=5.0, depth=0.012, breath=0.12):
    n = int(SR * dur)
    t = np.arange(n) / SR
    f = freq * (1 + depth * np.sin(2 * np.pi * vib * t) * np.minimum(1, t / 0.4))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.28 * np.sin(2 * ph) + 0.1 * np.sin(3 * ph)
    env = np.minimum(1, t / 0.18) * np.minimum(1, (dur - t) / 0.35)
    air = rng.standard_normal(n)
    air = np.convolve(air, np.ones(4) / 4, mode="same")
    return (tone + air * breath) * env * 0.55


def drone(length_s, freqs, gain=0.18):
    """Pad with whole cycles over the loop so it repeats without a click."""
    n = int(SR * length_s)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for i, f in enumerate(freqs):
        fq = round(f * length_s) / length_s
        lfo = 0.75 + 0.25 * np.sin(2 * np.pi * (2 + i) / length_s * t + i)
        for h, a in [(1, 1.0), (2, 0.5), (3, 0.28), (4, 0.15)]:
            out += np.sin(2 * np.pi * fq * h * t) * a * lfo
    return out * gain / max(1, len(freqs))


# ------------------------------------------------------------------ battle
def battle():
    bpm = 150
    beat = 60 / bpm
    bar = beat * 4
    bars = 8
    L = bar * bars
    mix = np.zeros(int(SR * L))
    mix += drone(L, [NOTE["D2"], NOTE["A2"]], 0.5)
    step = beat / 4  # sixteenth

    # Cache a few plucks so the loop renders quickly.
    cache = {}

    def pl(name, dur=0.5, damp=0.996):
        key = (name, dur, damp)
        if key not in cache:
            cache[key] = pluck(NOTE[name], dur, damp)
        return cache[key]

    ostinato_a = ["D3", None, "D3", "F3", "D3", None, "A3", "D3",
                  "D3", None, "D3", "F3", "E3", "D3", None, None]
    ostinato_b = ["Bb2", None, "Bb2", "D3", "Bb2", None, "F3", "Bb2",
                  "A2", None, "A2", "D3", "E3", "D3", "A2", None]
    lead = ["D5", None, None, "F5", None, "A5", None, "F5",
            "E5", None, "D5", None, "A4", None, "Bb4", "A4"]

    for b in range(bars):
        t0 = b * bar
        # Taiko: big hits on 1 and 3, off-beat drive, roll every 4th bar.
        place(mix, taiko(0.6, 58), t0, 1.0)
        place(mix, taiko(0.5, 66), t0 + 2 * beat, 0.85)
        place(mix, taiko(0.35, 74), t0 + 2.5 * beat, 0.5)
        place(mix, taiko(0.35, 70), t0 + 3.5 * beat, 0.55)
        if b % 4 == 3:  # fill
            for k in range(8):
                place(mix, taiko(0.25, 70 + k * 3), t0 + 3 * beat + k * (beat / 8), 0.35 + 0.08 * k)
        # Shime / tick on the off beats.
        for k in range(8):
            place(mix, tick(), t0 + k * beat / 2 + beat / 4, 0.55)
        place(mix, shime(), t0 + beat, 0.6)
        place(mix, shime(), t0 + 3 * beat, 0.6)
        # Ostinato.
        pat = ostinato_a if b < 4 else ostinato_b
        for k, nm in enumerate(pat):
            if nm:
                place(mix, pl(nm, 0.42), t0 + k * step, 0.5 if k % 4 else 0.7)
        # Lead enters in the second half.
        if b >= 4:
            for k, nm in enumerate(lead):
                if nm:
                    place(mix, pl(nm, 0.7, 0.9975), t0 + k * step, 0.38)
    write("battle_theme.wav", mix)


# -------------------------------------------------------------------- menu
def menu():
    bpm = 62
    beat = 60 / bpm
    bar = beat * 4
    bars = 6
    L = bar * bars
    mix = np.zeros(int(SR * L))
    mix += drone(L, [NOTE["D2"], NOTE["A2"], NOTE["D3"]], 0.55)

    # Koto arpeggios.
    arp = [["D3", "A3", "D4", "F4"], ["D3", "A3", "D4", "E4"],
           ["Bb2", "F3", "Bb3", "D4"], ["A2", "E3", "A3", "D4"],
           ["D3", "A3", "D4", "F4"], ["Bb2", "F3", "A3", "D4"]]
    for b in range(bars):
        for k in range(8):
            nm = arp[b][k % 4] if k < 4 else arp[b][3 - (k % 4)]
            place(mix, pluck(NOTE[nm], 1.4, 0.9985, 0.6), b * bar + k * beat / 2, 0.32)
        place(mix, taiko(0.9, 52, 1.0), b * bar, 0.55 if b % 2 == 0 else 0.3)

    # Shakuhachi-like melody.
    mel = [("D5", 0, 2.0), ("A4", 2.5, 1.5), ("Bb4", 4.0, 2.0), ("A4", 6.0, 1.0),
           ("F4", 7.0, 2.0), ("E4", 9.0, 1.0), ("F4", 10.0, 1.5),
           ("D5", 12.0, 1.5), ("F5", 13.5, 1.0), ("E5", 14.5, 1.5),
           ("D5", 16.0, 2.0), ("A4", 18.0, 2.0), ("D4", 20.0, 3.5)]
    for nm, tb, db in mel:
        place(mix, flute(NOTE[nm], db * beat), tb * beat, 0.55)
    # Wind bed.
    n = len(mix)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    mask = ((f > 150) & (f < 1100)).astype(float)
    mix += np.fft.irfft(spec * mask, n) * 0.05
    write("menu_theme.wav", mix)


# ---------------------------------------------------------------- jingles
def victory():
    L = 3.6
    mix = np.zeros(int(SR * L))
    for k, nm in enumerate(["D4", "F4", "A4", "D5", "F5", "A5"]):
        place(mix, pluck(NOTE[nm], 1.6, 0.998, 0.6), 0.12 * k, 0.55)
    for k, tt in enumerate([0.0, 0.45, 0.9, 1.1]):
        place(mix, taiko(0.7, 60 + k * 4), tt, 0.9)
    place(mix, flute(NOTE["D5"], 2.4), 0.9, 0.6)
    place(mix, flute(NOTE["A5"], 2.0), 1.3, 0.4)
    write("jingle_victory.wav", mix)


def defeat():
    L = 4.0
    mix = np.zeros(int(SR * L))
    for k, nm in enumerate(["A3", "F3", "E3", "D3"]):
        place(mix, pluck(NOTE[nm], 2.2, 0.9985, 0.5), 0.55 * k, 0.6)
    place(mix, taiko(1.4, 44), 0.0, 1.0)
    place(mix, taiko(1.4, 40), 1.8, 0.8)
    mix += drone(L, [NOTE["D2"], NOTE["Bb2"]], 0.45) * np.linspace(1, 0.2, len(mix))
    # Gong-ish inharmonic partials.
    t = np.arange(int(SR * 3.2)) / SR
    gong = sum(a * np.sin(2 * np.pi * f * t) for f, a in
               [(92, 1.0), (141, 0.7), (203, 0.5), (276, 0.35), (391, 0.2)])
    place(mix, gong * np.exp(-t * 1.3) * 0.5, 1.8)
    write("jingle_defeat.wav", mix)


if __name__ == "__main__":
    battle()
    menu()
    victory()
    defeat()
