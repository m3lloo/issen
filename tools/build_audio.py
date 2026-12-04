"""Synthesize the placeholder SFX into assets/audio/*.wav.

Usage (from the project root):  python tools/build_audio.py

Every sound is generated from scratch by this script (noise + sines), so there
is no third-party license to track. Replace any file with a better recording
using the same file name and the game will pick it up.
"""
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets/audio"
rng = np.random.default_rng(7)  # seeded: output is reproducible


def write(name, data, sr):
    data = np.asarray(data, dtype=float)
    peak = np.max(np.abs(data)) or 1.0
    pcm = np.int16(np.clip(data / peak * 0.9, -1, 1) * 32767)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
    print(f"{name}: {len(pcm) / sr:.2f}s")


def bandpass_noise(n, sr, lo, hi, seed_rng=rng):
    """Periodic band-limited noise (FFT filtering => seamless when looped)."""
    spec = np.fft.rfft(seed_rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / sr)
    mask = ((f >= lo) & (f <= hi)).astype(float)
    # soften the band edges
    mask = np.convolve(mask, np.ones(9) / 9, mode="same")
    return np.fft.irfft(spec * mask, n)


def shing():
    """Piercing, high-frequency steel draw: the true cue."""
    sr = 44100
    n = int(sr * 0.55)
    t = np.arange(n) / sr
    env = np.exp(-t * 7.0) * np.minimum(t / 0.002, 1.0)
    out = np.zeros(n)
    for f0, amp in [(2900, 1.0), (4350, 0.8), (6100, 0.7), (8200, 0.5), (10400, 0.3)]:
        sweep = f0 * (1 + 0.12 * (1 - np.exp(-t * 18)))  # quick upward glide
        out += amp * np.sin(2 * np.pi * np.cumsum(sweep) / sr)
    noise = bandpass_noise(n, sr, 5000, 14000)
    out = out * env + noise * np.exp(-t * 14) * 1.4
    write("draw_shing.wav", out, sr)


def cloth():
    """Muted decoy for feints: soft rustle, never the true 'shing'."""
    sr = 44100
    n = int(sr * 0.30)
    t = np.arange(n) / sr
    noise = bandpass_noise(n, sr, 300, 2200)
    env = (np.sin(np.pi * np.clip(t / 0.30, 0, 1)) ** 2) * (0.6 + 0.4 * np.sin(2 * np.pi * 14 * t))
    write("feint_cloth.wav", noise * env * 0.5, sr)


def slash():
    sr = 44100
    n = int(sr * 0.45)
    t = np.arange(n) / sr
    noise = bandpass_noise(n, sr, 600, 9000)
    sweep = noise * np.exp(-t * 11) * np.minimum(t / 0.004, 1.0)
    thump = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t * 9) + 38) / sr) * np.exp(-t * 8)
    write("slash_heavy.wav", sweep * 0.9 + thump * 1.2, sr)


def wind():
    sr = 22050
    secs = 6
    n = sr * secs
    base = bandpass_noise(n, sr, 120, 900)
    t = np.arange(n) / sr
    gust = 0.65 + 0.35 * np.sin(2 * np.pi * (1 / secs) * 2 * t + 1.0)  # integer cycles => loops
    gust *= 0.85 + 0.15 * np.sin(2 * np.pi * (1 / secs) * 5 * t)
    write("wind_loop.wav", base * gust, sr)


def heartbeat():
    sr = 22050
    n = int(sr * 1.1)  # one beat per 1.1 s
    t = np.arange(n) / sr

    def thump(t0, amp):
        tt = np.clip(t - t0, 0, None)
        e = np.exp(-tt * 22) * (t >= t0)
        return amp * np.sin(2 * np.pi * np.cumsum(62 * np.exp(-tt * 6) + 40) / sr) * e

    write("heartbeat_tense.wav", thump(0.0, 1.0) + thump(0.21, 0.7), sr)


if __name__ == "__main__":
    shing()
    cloth()
    slash()
    wind()
    heartbeat()
