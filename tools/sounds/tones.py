"""Musical building blocks on top of synth.py, for menu_powers.py: note names,
pitch curves, a ballpark organ, knocks on wood, bells and a bit of echo."""
import numpy as np

from synth import RATE, band, times


def hz(note):
    """Frequency of a note name such as 'C5' or 'F#4'."""
    names = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
    semi = names[note[0]] + note.count('#') - note.count('b')
    return 440.0 * 2 ** ((semi - 9) / 12 + int(note[-1]) - 4)


def glide(dur, points):
    """Frequency (or level) curve through [(time, value), ...]."""
    at, val = zip(*points)
    return np.interp(times(dur), at, val)


def osc(freq):
    """Phase (radians) of an oscillator following a frequency curve."""
    return 2 * np.pi * np.cumsum(freq) / RATE


def env(dur, attack=0.004, release=0.03, decay=None):
    """Fade in, optional exponential decay (seconds to 1/e), fade out."""
    t = times(dur)
    e = np.clip(t / attack, 0, 1) * np.clip((dur - t) / release, 0, 1)
    return e * np.exp(-t / decay) if decay else e


def swept_noise(dur, centre, width, seed):
    """Noise whose pitch follows a curve: a noisy sine with a random phase
    walk, `width` Hz wide."""
    r = np.random.default_rng(seed)
    n = len(centre)
    m = lambda: band(r.standard_normal(n), 1, width)
    ph = osc(centre)
    out = m() * np.cos(ph) + m() * np.sin(ph)
    return out / (np.abs(out).max() + 1e-9)


def place(*parts):
    """Add up (start_seconds, samples) parts."""
    end = max(int(at * RATE) + len(x) for at, x in parts)
    out = np.zeros(end)
    for at, x in parts:
        i = int(at * RATE)
        out[i:i + len(x)] += x
    return out


def modes(base, partials, dur, seed=1):
    """A struck object: [(ratio, level, decay seconds), ...]."""
    t = times(dur)
    r = np.random.default_rng(seed)
    out = sum(a * np.exp(-t / d) * np.sin(2 * np.pi * base * k * t + r.uniform(0, 0.6)) for k, a, d in partials)
    return out * env(dur, 0.0008, min(0.02, dur / 3))


def wood(base, dur=0.09, click=0.35, seed=1):
    """A knock on wood."""
    body = modes(base, [(1, 1, 0.018), (2.57, 0.45, 0.010), (4.95, 0.22, 0.006)], dur, seed)
    n = band(np.random.default_rng(seed).standard_normal(len(body)), 1500, 7000) * np.exp(-times(dur) / 0.003)
    return body + click * n


def organ(note, dur, level=1.0, release=0.05):
    """The ballpark organ: drawbars, a key click and a slow rotating wobble."""
    f = hz(note) if isinstance(note, str) else note
    t = times(dur)
    ph = 2 * np.pi * f * t + 0.16 * np.sin(2 * np.pi * 6.3 * t)
    bars = [(0.5, 0.35), (1, 1.0), (1.5, 0.30), (2, 0.6), (3, 0.32), (4, 0.26), (6, 0.10), (8, 0.08)]
    x = sum(a * np.sin(k * ph + k) for k, a in bars) / 2.4
    x *= 1 + 0.12 * np.sin(2 * np.pi * 6.3 * t + 1)
    click = band(np.random.default_rng(int(f)).standard_normal(len(t)), 900, 4000) * np.exp(-t / 0.004) * 0.18
    return level * (x * env(dur, 0.006, release) + click)


def bell(f, dur, level=1.0):
    return level * modes(f, [(1, 1, dur * 0.35), (2.0, 0.35, dur * 0.2), (2.99, 0.25, dur * 0.12), (5.1, 0.12, dur * 0.06)], dur)


def room(x, amount=0.18, dur=0.5, seed=99):
    """A little open-air echo behind the sound."""
    n = int(RATE * dur)
    ir = band(np.random.default_rng(seed).standard_normal(n), 250, 5000) * np.exp(-times(dur)[:n] / (dur * 0.22))
    ir /= np.sqrt((ir ** 2).sum())
    size = len(x) + n
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)
    out = np.concatenate([x, np.zeros(n)]) + amount * wet
    return out * np.minimum(1, (size - np.arange(size)) / (0.05 * RATE))


def loudness(x):
    """RMS of the loudest 50 ms, about how loud a short sound seems."""
    n = int(RATE * 0.05)
    p = np.convolve(x ** 2, np.ones(n) / n)
    return np.sqrt(p.max())


def level(x, loud):
    """Trim the silence off the end and set the loudness (dB) without clipping."""
    x = x - x.mean()
    keep = np.nonzero(np.abs(x) > np.abs(x).max() * 0.001)[0]
    x = x[:keep[-1] + 1]
    return x * min(10 ** (loud / 20) / loudness(x), 0.89 / np.abs(x).max())
