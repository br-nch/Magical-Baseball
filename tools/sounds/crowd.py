"""Builds the crowd sounds in assets/sounds/crowd/.

    pip install numpy scipy      (ffmpeg must be on the PATH)
    python tools/sounds/crowd.py [name ...]

Cheering and clapping are real recordings (crowd_sources/, public domain),
layered at different speeds and places in the stands so a short clip of a small
crowd becomes a long one of a big crowd. What the recordings don't have, the
murmur, "ooh", "aww" and gasps, is sung by synthesised voices: a buzzing source
through the resonances of a mouth, a different person each time.

Every file ends up equally loud; how loud each is played is set in the game
(scripts/audio/crowd.gd). They are .ogg because they are long and in stereo: as
.wav they would be ten times the size.
"""
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy import signal

SR = 44100
HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / "assets" / "sounds" / "crowd"
LOUDNESS = -17.0        # LUFS, every file
rng = np.random.default_rng(1)

# resonances of a man's mouth (Hz); women's are 17% higher, children's 30%
VOWELS = {
    "a": (750, 1150, 2500), "e": (530, 1800, 2500), "i": (290, 2250, 3000),
    "o": (520, 850, 2450), "aw": (610, 900, 2500), "u": (330, 850, 2300), "uh": (620, 1200, 2450),
}


# ------------------------------------------------------------------ pieces

def secs(t):
    return int(t * SR)


def ramp(n, points):
    """Values over n samples through (0..1 position, value) points."""
    x, y = zip(*points)
    return np.interp(np.linspace(0, 1, n), x, y)


def slow_noise(n, hz):
    """Smooth random wander, about -1..1."""
    k = max(4, int(n / SR * hz) + 3)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), rng.normal(0, 0.5, k))


def bandpass(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, (lo, hi), "band", fs=SR, output="sos"), x)


def lowpass(x, hz, order=1):
    return signal.sosfilt(signal.butter(order, hz, "low", fs=SR, output="sos"), x, axis=-1)


def highpass(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, "high", fs=SR, output="sos"), x, axis=-1)


def mouth(src, vowel, size, lift=0.0):
    """The source through one vowel. A shouted note above the first resonance pulls it up."""
    out = np.zeros_like(src)
    for i, f in enumerate(VOWELS[vowel]):
        f *= size
        if i == 0:
            f = max(f, lift * 1.05)
        bw = (110, 130, 200)[i]
        b, a = signal.iirpeak(f, f / bw, fs=SR)
        out += signal.lfilter(b, a, src) * (1.0, 0.7, 0.35)[i]
    return out


def person():
    """(pitch of a relaxed voice, mouth size)"""
    r = rng.random()
    if r < 0.5:
        return rng.uniform(95, 150), rng.uniform(0.95, 1.05)
    if r < 0.88:
        return rng.uniform(175, 250), rng.uniform(1.12, 1.22)
    return rng.uniform(260, 330), rng.uniform(1.25, 1.35)


def voice(f0, path, size, effort=0.5, breath=0.15):
    """One voice. f0: Hz per sample. path: [(vowel, weight per sample)]. effort 0 talk .. 1 yell."""
    n = len(f0)
    f0 = f0 * (1 + 0.012 * slow_noise(n, 25) + 0.02 * slow_noise(n, 5))
    ph = np.cumsum(f0) / SR + rng.random()
    saw = 1 - 2 * (ph % 1.0)
    src = lowpass(saw, 500 + 2500 * effort)
    if effort > 0.7:   # a yell breaks up
        src *= 1 + 0.35 * slow_noise(n, 70)
    src += breath * rng.normal(0, 0.5, n)
    top = float(np.median(f0))
    return sum(mouth(src, v, size, top) * w for v, w in path)


def place(mix, mono, at, pan, gain=1.0):
    """Adds a mono sound at a time and a place left to right (-1..1)."""
    i = max(0, secs(at))
    m = min(len(mono), mix.shape[1] - i)
    if m <= 0:
        return
    a = (pan + 1) * np.pi / 4
    late = int(abs(pan) * 0.0006 * SR)      # the far ear hears it a touch later
    for ch, g in enumerate((np.cos(a), np.sin(a))):
        d = late if (ch == 0) == (pan > 0) else 0
        k = min(m, mix.shape[1] - i - d)
        if k > 0:
            mix[ch, i + d:i + d + k] += mono[:k] * g * gain


_air = None


def outdoors(x, wet=0.6, wrap=False):
    """The stands around a small park: a short, dull, spread-out echo."""
    global _air
    if _air is None:
        r = np.random.default_rng(7)
        n = secs(1.1)
        t = np.arange(n) / SR
        _air = r.normal(0, 1, (2, n)) * np.exp(-t / 0.2) * np.clip(t / 0.012, 0, 1)
        for ms, g in ((23, 9), (41, 7), (67, 6), (110, 4)):
            for ch in range(2):
                _air[ch, secs((ms + r.uniform(-6, 6)) / 1000)] += g
        _air = lowpass(_air, 2600)
        _air /= np.sqrt((_air ** 2).sum(axis=1, keepdims=True))
    n = x.shape[1]
    if wrap:   # a loop's echo runs on into its own start
        size = n
        tail = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(_air, size), size)
    else:
        tail = np.stack([signal.fftconvolve(x[c], _air[c])[:n] for c in range(2)])
    return x * (1 - wet) + tail * wet


_clips = {}


def clip(name):
    if name not in _clips:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(HERE / "crowd_sources" / (name + ".flac")),
                              "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
        x = highpass(np.frombuffer(raw, np.float32).astype(float), 130)
        x = x[:np.flatnonzero(np.abs(x) > 0.004)[-1]]
        _clips[name] = x / np.sqrt((x[:SR * 2] ** 2).mean())
    return _clips[name]


def grain(name, a, b, speed=1.0):
    """Seconds a..b of a recording, played faster (smaller, higher) or slower."""
    x = clip(name)[secs(a):secs(b)]
    n = int(len(x) / speed)
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def bed(dur, parts, spacing=0.45, wrap=False):
    """A steady stretch of crowd: overlapping pieces of [(clip, from, to)], evened out."""
    n = secs(dur)
    pad = secs(2.5)
    mix = np.zeros((2, n + pad))
    t = 0.0 if wrap else -1.2
    side = 1
    while t < dur:
        name, a, b = parts[rng.integers(len(parts))]
        span = min(b - a, rng.uniform(1.4, 2.2))
        s = rng.uniform(a, max(a, b - span))
        g = grain(name, s, s + span, rng.uniform(0.9, 1.1))
        g = g / np.sqrt((g ** 2).mean()) * np.sin(np.linspace(0, np.pi, len(g))) ** 0.8
        if t < 0:
            g = g[secs(-t):]
        side = -side
        place(mix, g, t, side * rng.uniform(0.15, 0.95))
        t += spacing * rng.uniform(0.7, 1.3)
    if wrap:
        mix[:, :pad] += mix[:, n:]
    return mix[:, :n]


# ------------------------------------------------------------------ voices

def babble(dur, talk=0.55, lively=0.0):
    """Somebody chatting in the stands, on and off. Wraps around for a loop."""
    f, size = person()
    f *= 1 + 0.35 * lively
    n = secs(dur)
    out = np.zeros(n)
    t = rng.uniform(0, 3)
    while t < dur:
        syll = rng.integers(3, 12)
        at = t
        base = f * rng.uniform(0.92, 1.15)
        for k in range(syll):
            d = rng.uniform(0.11, 0.24)
            m = secs(d)
            fall = 1.12 - 0.25 * k / syll + rng.normal(0, 0.05)
            v1, v2 = rng.choice(list(VOWELS), 2)
            w = np.linspace(1, 0, m)
            s = voice(np.full(m, base * fall) * ramp(m, [(0, 1.03), (1, 0.97)]),
                      [(v1, w), (v2, 1 - w)], size, 0.25 + 0.4 * lively, 0.25)
            s *= np.sin(np.linspace(0, np.pi, m)) ** 0.7 * rng.uniform(0.5, 1.0)
            if rng.random() < 0.25:   # an s or a t
                k2 = secs(0.06)
                s[:min(k2, m)] += bandpass(rng.normal(0, 0.12, min(k2, m)), 3000, 7000) * np.hanning(min(k2, m))
            idx = (secs(at) + np.arange(m)) % n
            out[idx] += s
            at += d * rng.uniform(0.85, 1.1)
        t = at + rng.exponential(1.0 / max(talk, 0.05))
    return out


def shout(kind):
    """One person yelling something wordless."""
    f, size = person()
    if kind == "woo":
        d = rng.uniform(0.6, 1.5)
        n = secs(d)
        c = ramp(n, [(0, 1.6), (0.25, 2.9), (0.8, 2.7), (1, 1.8)]) * f * rng.uniform(0.85, 1.1)
        path = [("u", np.ones(n))]
    elif kind == "yeah":
        d = rng.uniform(0.5, 1.1)
        n = secs(d)
        c = ramp(n, [(0, 1.7), (0.2, 2.4), (1, 1.5)]) * f
        w = ramp(n, [(0, 1), (0.35, 0), (1, 0)])
        path = [("e", w), ("a", 1 - w)]
    else:
        raise ValueError(kind)
    c = np.minimum(c, 850)
    s = voice(c, path, size, 0.9, 0.2)
    return s / np.sqrt((s ** 2).mean()) * ramp(n, [(0, 0), (0.08, 1), (0.6, 0.9), (1, 0)])


def whistle():
    """Two fingers in the mouth."""
    d = rng.uniform(0.35, 0.8)
    n = secs(d)
    f = rng.uniform(2000, 2700)
    c = f * ramp(n, [(0, 0.8), (0.25, 1.1), (0.55, 0.92), (1, 1.2)])
    s = np.sin(2 * np.pi * np.cumsum(c * (1 + 0.004 * slow_noise(n, 40))) / SR)
    s += bandpass(rng.normal(0, 0.5, n), f * 0.8, f * 1.25)
    return s * ramp(n, [(0, 0), (0.1, 1), (0.8, 0.8), (1, 0)])


def groan(kind, dur, people, spread):
    """Everybody making the same noise at once: 'ooh' or 'aww'."""
    mix = np.zeros((2, secs(dur)))
    for _ in range(people):
        f, size = person()
        f *= rng.uniform(1.1, 1.5)
        if kind == "ooh":
            n = secs(rng.uniform(0.9, 1.7))
            c = f * ramp(n, [(0, 0.95), (0.3, 1.3), (0.6, 1.2), (1, 0.8)])
            w = ramp(n, [(0, 0.2), (0.4, 0.8), (1, 1)])
            path = [("o", 1 - w), ("u", w)]
        else:
            n = secs(rng.uniform(1.0, 2.0))
            c = f * ramp(n, [(0, 1.15), (0.15, 1.22), (0.5, 1.0), (1, 0.68)])
            w = ramp(n, [(0, 1), (0.6, 0.6), (1, 0)])
            path = [("aw", w), ("o", 1 - w)]
        s = voice(c, path, size, rng.uniform(0.6, 1.0), 0.35)
        s = s / np.sqrt((s ** 2).mean()) * ramp(n, [(0, 0), (0.12, 1), (0.5, 0.8), (1, 0)]) ** 1.3
        place(mix, s, 0.05 + abs(rng.normal(0, spread)), rng.uniform(-0.95, 0.95), rng.lognormal(0, 0.45))
    return mix


# ------------------------------------------------------------------ the sounds

# (clip, from, to). These skip the loud single whoops: repeated, one voice sticks out.
CHEERING = [("cheer_1", 0.3, 2.4), ("cheer_2", 0.0, 1.8), ("cheer_2", 0.8, 2.6)]
CLAPPING = [("applause_1", 0.0, 1.15), ("applause_1", 2.25, 4.0), ("applause_1", 3.0, 4.9), ("applause_2", 1.8, 3.1)]
SETTLING = [("cheer_1", 3.0, 4.4), ("cheer_2", 2.9, 4.7), ("applause_2", 2.6, 4.9)]


def swell(x, points):
    return x * ramp(x.shape[1], points)


def murmur(dur=24.0, people=46, lively=0.0):
    voices = np.zeros((2, secs(dur)))
    for _ in range(people):
        b = babble(dur, 0.5 + 0.8 * lively, lively)
        p = (rng.uniform(-0.95, 0.95) + 1) * np.pi / 4
        g = rng.lognormal(0, 0.5)
        voices += np.stack([b * np.cos(p), b * np.sin(p)]) * g
    voices = outdoors(voices, 0.75, wrap=True)
    voices /= np.sqrt((voices ** 2).mean())
    crowd = bed(dur, SETTLING, 0.3, wrap=True)
    crowd /= np.sqrt((crowd ** 2).mean())
    mix = voices + crowd * (0.55 + 0.5 * lively)
    return mix, True


def cheer(dur, attack, hold, shouts, whistles, claps=0.5):
    """The recordings swelling up and dying away, with people whooping over the top."""
    mix = bed(dur, CHEERING, 0.22) * 0.6
    mix = swell(mix, [(0, 0), (attack * 0.4 / dur, 0.35), (attack / dur, 1), (hold / dur, 0.85), ((hold + dur) / 2 / dur, 0.33), (1, 0)])
    c = bed(dur, CLAPPING, 0.4) * claps
    mix += swell(c, [(0, 0), (attack * 1.6 / dur, 0.8), (min(0.9, (hold + 0.8) / dur), 0.9), (1, 0)])
    level = np.sqrt((mix[:, secs(attack):secs(hold)] ** 2).mean())
    extra = np.zeros_like(mix)
    for _ in range(shouts):
        place(extra, shout("woo" if rng.random() < 0.55 else "yeah"), rng.uniform(0.05, hold), rng.uniform(-0.9, 0.9), rng.uniform(0.12, 0.45))
    for _ in range(whistles):
        place(extra, whistle(), rng.uniform(attack, hold + 0.5), rng.uniform(-0.9, 0.9), rng.uniform(0.08, 0.2))
    return mix + outdoors(extra, 0.6) * level, False


def applause(dur, hold):
    mix = bed(dur, CLAPPING, 0.3)
    mix += bed(dur, SETTLING, 0.4) * 0.3
    return swell(mix, [(0, 0), (0.35 / dur, 0.7), (0.8 / dur, 1), (hold / dur, 0.8), (1, 0)]), False


def with_stir(x, amount=0.22):
    """The rest of the crowd stirring underneath, from the recordings, so the voices don't hang in silence."""
    dur = x.shape[1] / SR
    stir = swell(bed(dur + 0.01, SETTLING, 0.3)[:, :x.shape[1]], [(0, 0), (0.15, 1), (0.5, 0.8), (1, 0)])
    return x + stir / np.sqrt((stir ** 2).mean()) * np.sqrt((x ** 2).mean()) * amount * 2


def ooh(people=60):
    return with_stir(outdoors(groan("ooh", 2.8, people, 0.09), 0.5)), False


def aww(people=60):
    return with_stir(outdoors(groan("aww", 3.4, people, 0.16), 0.5)), False


def gasp():
    """A sharp breath in, then 'oh!'."""
    mix = np.zeros((2, secs(2.0)))
    for _ in range(45):
        n = secs(rng.uniform(0.22, 0.4))
        s = mouth(rng.normal(0, 1, n), "uh", person()[1])
        s = s / np.sqrt((s ** 2).mean()) * ramp(n, [(0, 0), (0.75, 1), (1, 0)])
        place(mix, s, abs(rng.normal(0, 0.05)), rng.uniform(-0.9, 0.9), 0.55)
    for _ in range(45):
        f, size = person()
        n = secs(rng.uniform(0.35, 0.7))
        w = np.ones(n)
        s = voice(f * 1.4 * ramp(n, [(0, 1.25), (0.2, 1.3), (1, 0.8)]), [("o", w)], size, 0.6, 0.25)
        s = s / np.sqrt((s ** 2).mean()) * ramp(n, [(0, 0), (0.1, 1), (0.4, 0.8), (1, 0)])
        place(mix, s, 0.33 + abs(rng.normal(0, 0.07)), rng.uniform(-0.9, 0.9), rng.lognormal(0, 0.4))
    return with_stir(outdoors(mix, 0.5)), False


SOUNDS = {
    "murmur": lambda: murmur(),
    "murmur_excited": lambda: murmur(20.0, 60, 1.0),
    "applause_1": lambda: applause(3.6, 1.8),
    "applause_2": lambda: applause(4.2, 2.3),
    "cheer_1": lambda: cheer(3.4, 0.35, 1.5, 7, 1),
    "cheer_2": lambda: cheer(3.6, 0.3, 1.6, 9, 2),
    "cheer_3": lambda: cheer(3.2, 0.4, 1.4, 6, 0),
    "cheer_big_1": lambda: cheer(5.5, 0.45, 3.0, 20, 4),
    "cheer_big_2": lambda: cheer(5.8, 0.4, 3.2, 22, 3),
    "roar_1": lambda: cheer(9.0, 0.6, 5.8, 55, 9, 0.35),
    "roar_2": lambda: cheer(9.5, 0.7, 6.2, 60, 8, 0.35),
    "ooh_1": lambda: ooh(), "ooh_2": lambda: ooh(50),
    "aww_1": lambda: aww(), "aww_2": lambda: aww(50),
    "gasp": lambda: gasp(),
}


# ------------------------------------------------------------------ out

def loudness(x):
    """Integrated loudness (LUFS), measured by ffmpeg."""
    r = subprocess.run(["ffmpeg", "-hide_banner", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-i", "-", "-af", "ebur128", "-f", "null", "-"],
                       input=x.T.astype(np.float32).tobytes(), capture_output=True)
    return float(r.stderr.decode().rsplit("I:", 1)[1].split("LUFS")[0])


def limit(x, top=0.89):
    """Rides the volume down around peaks, so nothing clips or crunches."""
    peak = np.abs(x).max(axis=0)
    w = secs(0.012)
    need = np.minimum(1, top / np.maximum(1e-9, np.max(np.lib.stride_tricks.sliding_window_view(np.pad(peak, (w, w)), 2 * w + 1), axis=1)))
    k = np.hanning(w * 2 + 1)
    return x * np.convolve(np.pad(need, w, mode="edge"), k / k.sum(), "valid")


def save(name, x, loop):
    x = highpass(x, 110)
    if not loop:
        n = secs(0.02)
        x[:, -n:] *= np.linspace(1, 0, n)
    for _ in range(2):
        x = x * 10 ** ((LOUDNESS - loudness(x)) / 20)
        x = limit(x)
    path = OUT / (name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-i", "-", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "4", str(path)],
                   input=x.T.astype(np.float32).tobytes(), check=True)
    print("%-16s %5.1fs  %6.1f LUFS  peak %.2f  %4d KB" % (name, x.shape[1] / SR, loudness(x), np.abs(x).max(), path.stat().st_size // 1024))


def main():
    global rng
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or SOUNDS:
        rng = np.random.default_rng(zlib.crc32(name.encode()))   # the same file however many are built
        save(name, *SOUNDS[name]())


if __name__ == "__main__":
    main()
