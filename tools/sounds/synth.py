"""Building blocks for the sound scripts: everything here is numpy arrays of
samples, -1..1, at RATE. Each script in this folder makes the .wav files for
one group of sounds in assets/sounds/. Run one from the repo root, for example
python tools/sounds/honk.py, then open the project once so Godot imports them
(commit the .import files too). Needs numpy."""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'sounds')


def times(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds, rng):
    return rng.uniform(-1.0, 1.0, int(RATE * seconds))


def band(x, low=0.0, high=RATE / 2, soft=0.3):
    """Keep the frequencies from low to high (Hz). soft is how gradual the
    edges are, in octaves. Fades the wrap-around, so the ends stay clean."""
    n = len(x)
    f = np.fft.rfftfreq(2 * n, 1.0 / RATE)
    octv = np.log2(np.maximum(f, 1e-3))
    g = np.ones_like(f)
    if low > 0:
        g *= 1.0 / (1.0 + np.exp(-(octv - np.log2(low)) / soft * 4.0))
    if high < RATE / 2:
        g *= 1.0 / (1.0 + np.exp((octv - np.log2(high)) / soft * 4.0))
    return np.fft.irfft(np.fft.rfft(x, 2 * n) * g, 2 * n)[:n]


def ring(seconds, modes, rng=None):
    """Something struck: modes are (Hz, loudness, seconds to fade by 60 dB)."""
    t = times(seconds)
    out = np.zeros_like(t)
    for hz, amp, fade in modes:
        phase = rng.uniform(0, 0.6) if rng is not None else 0.0
        out += amp * np.sin(2 * np.pi * hz * t + phase) * 10.0 ** (-3.0 * t / fade)
    return out


def smoothstep(a, b, t):
    u = np.clip((t - a) / (b - a), 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


def mix(*parts):
    """Add sounds of different lengths together."""
    out = np.zeros(max(len(p) for p in parts))
    for p in parts:
        out[:len(p)] += p
    return out


def late(x, seconds):
    """The same sound, starting later."""
    return np.concatenate([np.zeros(int(RATE * seconds)), x])


def seamless(x, seconds):
    """Make a loop: blend the last `seconds` into the start (equal power)."""
    n = int(RATE * seconds)
    u = np.linspace(0, np.pi / 2, n)
    out = x[:-n].copy()
    out[:n] = out[:n] * np.sin(u) + x[-n:] * np.cos(u)
    return out


def save(name, x, peak=0.9, fade_out=0.01):
    """Write assets/sounds/<name>.wav (folders allowed), 16 bit mono, with its loudest sample
    at `peak`. Loops need fade_out=0."""
    x = np.asarray(x, dtype=float) * (peak / max(1e-9, np.abs(x).max()))
    n = int(RATE * fade_out)
    if n:
        x[-n:] *= np.linspace(1.0, 0.0, n)
    path = os.path.join(OUT, name + '.wav')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    print('%s.wav  %.2f s' % (name, len(x) / RATE))
