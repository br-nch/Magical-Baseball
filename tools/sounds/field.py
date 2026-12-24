"""The sounds of the ball, gloves, feet and fences: assets/sounds/field/*.wav.
Everything but bat on ball. Run from the repo root:
python tools/sounds/field.py [name ...]"""
import sys

import numpy as np

from synth import RATE, band, late, mix, noise, ring, save, smoothstep, times


def fade(seconds, by60):
    """Dies away by 60 dB in `by60` seconds."""
    return 10.0 ** (-3.0 * times(seconds) / by60)


def burst(rng, low, high, by60, attack=0.0008):
    """A knock of noise."""
    n = band(noise(by60 * 1.1, rng), low, high)
    n *= fade(by60 * 1.1, by60) * np.clip(times(by60 * 1.1) / attack, 0, 1)
    return n / np.abs(n).max()


def thud(seconds, f0, f1, drop, by60):
    """The weight under a knock: a low tone that sags as it dies. Kept well
    below the noise on top, which is what small speakers can play."""
    t = times(seconds)
    f = f1 + (f0 - f1) * np.exp(-t / drop)
    x = np.tanh(2.0 * np.sin(2 * np.pi * np.cumsum(f) / RATE))   # overtones carry it
    return 0.5 * x * fade(seconds, by60) * np.clip(t / 0.0015, 0, 1)


def grains(rng, seconds, count, low, high, size, when):
    """Loose dirt or grass: many tiny ticks. `when` draws their start times."""
    out = np.zeros(int(RATE * seconds))
    for _ in range(count):
        n = int(RATE * size * rng.uniform(0.5, 1.6))
        a = int(np.clip(when(), 0, seconds - 0.03) * RATE)
        n = min(n, len(out) - a)
        g = rng.uniform(-1, 1, n) * np.exp(-np.linspace(0, 6, n))
        out[a:a + n] += g * rng.uniform(0.2, 1.0) ** 2
    out = band(out, low, high)
    return out / np.abs(out).max()


def air(x, rng, wet=0.12, seconds=0.22, high=3500.0):
    """A little of the park around a dry sound: open air, so short and dull."""
    n = int(RATE * seconds)
    tail = band(noise(seconds, rng), 200, high) * np.exp(-np.linspace(0, 7, n)) * smoothstep(0.004, 0.02, times(seconds))
    tail /= np.sqrt(np.sum(tail ** 2))
    size = len(x) + n
    rev = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)
    return mix(x, wet * rev * np.abs(x).max() / max(np.abs(rev).max(), 1e-9) * 2.0, np.zeros(size))


def whoosh(rng, seconds, peak_at, f_low, f_high, width, sharp, flutter=0.0):
    """Air torn by something fast: noise through a band that sweeps up and back
    down as it goes by."""
    t = times(seconds)
    u = np.where(t < peak_at, (t - peak_at) / peak_at, (t - peak_at) / (seconds - peak_at))
    env = np.exp(-(np.abs(u) * sharp) ** 1.6)
    env *= smoothstep(0, 0.01, t) * (1 - smoothstep(seconds - 0.03, seconds, t))
    centre = f_low * (f_high / f_low) ** env
    x = noise(seconds, rng)
    # a crossfade between fixed bands stands in for a moving filter
    edges = np.geomspace(f_low * 0.6, f_high * 1.6, 14)
    out = np.zeros_like(t)
    for c in edges:
        b = band(x, c / 1.25, c * 1.25, 0.4)
        out += b / np.sqrt(np.mean(b ** 2)) * np.exp(-(np.log2(centre / c) / width) ** 2)
    if flutter:
        out *= 1 + flutter * np.sin(2 * np.pi * 70 * t + rng.uniform(0, 6))
    return out * env


# ---------------------------------------------------------------- pitch and glove

def mitt(k, rng):
    """A pitch into the catcher's mitt: the big leather pop."""
    tune = [1.0, 0.93, 1.07, 0.98][k]
    pop = ring(0.22, [(410 * tune, 1.0, 0.11), (655 * tune, 0.75, 0.08), (980 * tune, 0.5, 0.055),
                      (1540 * tune, 0.35, 0.035)], rng)
    x = mix(burst(rng, 1400, 9000, 0.034, 0.0003) * 1.5,
            burst(rng, 350, 2600, 0.168) * 1.2,
            pop * np.clip(times(0.22) / 0.0008, 0, 1) * 0.75,
            thud(0.2, 210 * tune, 105 * tune, 0.02, 0.15) * 0.9,
            late(burst(rng, 500, 3000, 0.144) * 0.18, 0.018 + 0.004 * k))   # the pocket folding
    return air(np.tanh(1.3 * x), rng, 0.2, 0.3)


def glove(k, rng):
    """A fielder's catch: softer and duller than the mitt."""
    tune = [1.0, 1.1, 0.92, 1.04][k]
    x = mix(burst(rng, 900, 5500, 0.031, 0.0006) * 0.75,
            burst(rng, 260, 1700, 0.144) * 1.1,
            ring(0.12, [(300 * tune, 0.6, 0.075), (520 * tune, 0.4, 0.05), (870 * tune, 0.2, 0.035)], rng),
            thud(0.14, 170 * tune, 95 * tune, 0.02, 0.11) * 0.7,
            late(burst(rng, 400, 2200, 0.12) * 0.16, 0.024))
    return air(np.tanh(1.1 * x), rng, 0.12)


def bobble(k, rng):
    """Off the heel of the glove: a flat slap, then a fumble."""
    x = mix(burst(rng, 700, 4200, 0.072) * 1.0,
            thud(0.09, 240, 150, 0.012, 0.06) * 0.6,
            late(burst(rng, 400, 2400, 0.096) * 0.5, 0.075 + 0.02 * k),
            late(burst(rng, 350, 1800, 0.12) * 0.3, 0.15 + 0.015 * k))
    return air(x, rng, 0.12)


def tag(k, rng):
    """Leather on a jersey."""
    return air(mix(burst(rng, 250, 1500, 0.144, 0.002),
                   burst(rng, 1500, 5000, 0.048) * 0.35,
                   thud(0.12, 150, 85, 0.02, 0.09) * 0.8), rng, 0.1)


# ---------------------------------------------------------------- through the air

def pitch(k, rng):
    """The ball leaving the pitcher's hand. The game plays it the same for every
    pitch, so it never tells the batter what's coming."""
    x = whoosh(rng, 0.30, 0.09, 500, 2600 + 250 * k, 0.8, 2.0)
    snap = late(burst(rng, 1800, 7000, 0.036) * 1.1, 0.055)   # fingers off the seams
    return mix(x, snap)


def throw(k, rng):
    """A fielder's throw: a shorter flick."""
    return whoosh(rng, 0.24, 0.07, 420, 1900 + 200 * k, 0.8, 2.1)


def swing(k, rng):
    """The bat through the air, fastest where it meets the ball (SWING_LAG)."""
    return whoosh(rng, 0.29, 0.08, 260, 1300 + 140 * k, 0.75, 2.2, 0.15)


def swing_big(k, rng):
    """A power swing: lower, longer and heavier."""
    x = whoosh(rng, 0.42, 0.08, 170, 950 + 110 * k, 0.8, 2.1, 0.3)
    return mix(x, whoosh(rng, 0.42, 0.09, 70, 260, 0.7, 2.0) * 0.8)


# ---------------------------------------------------------------- ball on things

def bounce_dirt(k, rng):
    """A hop on the infield."""
    tune = [1.0, 1.12, 0.9][k]
    x = mix(thud(0.15, 190 * tune, 88 * tune, 0.016, 0.1),
            burst(rng, 500, 3200, 0.072) * 0.6,
            grains(rng, 0.16, 45, 1800, 9000, 0.003, lambda: 0.006 + rng.exponential(0.03)) * 0.4)
    return air(x, rng, 0.08)


def bounce_grass(k, rng):
    """A hop in the outfield: softer, with a swish."""
    tune = [1.0, 1.1, 0.92][k]
    t = times(0.2)
    swish = band(noise(0.2, rng), 1500, 6500) * smoothstep(0, 0.012, t) * fade(0.2, 0.15)
    return air(mix(thud(0.15, 145 * tune, 72 * tune, 0.02, 0.1),
                   burst(rng, 250, 1300, 0.072) * 0.4,
                   swish / np.abs(swish).max() * 0.3), rng, 0.06)


def fence_tin(k, rng):
    """The sandlot's tall wall in left is old corrugated tin: a clang that rattles."""
    base = [173.0, 196.0, 158.0][k]
    ratio = [1, 1.51, 2.13, 2.74, 3.46, 4.31, 5.23, 6.71, 8.4, 10.3, 12.9]
    modes = [(base * r * rng.uniform(0.98, 1.02), (1.0 if i else 0.7) / (1 + 0.28 * i), 0.95 / (1 + 0.24 * i))
             for i, r in enumerate(ratio)]
    # each sheet mode is really a close pair, which makes it shimmer
    modes += [(hz * 1.011, a * 0.6, f * 0.9) for hz, a, f in modes]
    x = ring(1.0, modes, rng)
    x *= np.clip(times(1.0) / 0.0008, 0, 1)
    hit = burst(rng, 600, 7000, 0.084)
    rattle = np.zeros(int(RATE * 0.6))
    at, gap = 0.045, 0.040
    while at < 0.5:   # the sheet slapping its posts, faster and fainter
        tick = burst(rng, 900, 5000, 0.048) * 0.5 * np.exp(-at * 7)
        a = int(at * RATE)
        rattle[a:a + len(tick)] += tick[:len(rattle) - a]
        at += gap * rng.uniform(0.8, 1.2)
        gap *= 0.93
    return air(np.tanh(mix(x * 0.33, hit * 0.9, rattle, thud(0.25, 130, 70, 0.03, 0.2) * 0.8)), rng, 0.15, 0.4)


def hit_metal(k, rng):
    """A parked car, a pole, chain link."""
    base = [410.0, 530.0][k]
    x = ring(0.8, [(base * r, 1.0 / (1 + 0.5 * i), 0.75 / (1 + 0.35 * i))
                   for i, r in enumerate([1, 1.59, 2.41, 3.18, 4.77, 6.9])], rng)
    return air(np.tanh(mix(x * 0.5 * np.clip(times(0.8) / 0.0006, 0, 1), burst(rng, 800, 8000, 0.06),
                           thud(0.16, 190, 95, 0.02, 0.12) * 0.7)), rng, 0.15, 0.35)


def hit_wood(k, rng):
    """Planks, houses, stands."""
    tune = [1.0, 0.86][k]
    x = ring(0.3, [(235 * tune, 1.0, 0.16), (452 * tune, 0.7, 0.11), (790 * tune, 0.45, 0.07),
                   (1260 * tune, 0.25, 0.045)], rng)
    return air(mix(x * np.clip(times(0.3) / 0.0008, 0, 1), burst(rng, 600, 5000, 0.053) * 0.9,
                   thud(0.2, 140, 80, 0.02, 0.15) * 0.6), rng, 0.15, 0.3)


def hit_leaves(k, rng):
    """Into a hedge or a tree."""
    t = times(0.5)
    rustle = grains(rng, 0.5, 260, 1500, 9000, 0.006, lambda: rng.gamma(2.0, 0.055))
    return mix(rustle, band(noise(0.5, rng), 1800, 7000) * smoothstep(0, 0.02, t) * fade(0.5, 0.35) * 0.35)


def hit_donut(k, rng):
    """The giant donut over the wall: soft dough with a wobble in it."""
    t = times(0.5)
    f = 165 * (1 + 0.35 * np.exp(-t / 0.05)) * (1 + 0.16 * np.sin(2 * np.pi * 11 * t) * np.exp(-t / 0.18))
    wob = np.sin(2 * np.pi * np.cumsum(f) / RATE)
    wob = (np.tanh(1.8 * wob)) * fade(0.5, 0.42) * smoothstep(0, 0.006, t)
    return air(mix(wob, burst(rng, 200, 1100, 0.144, 0.003) * 0.7), rng, 0.1)


# ---------------------------------------------------------------- bodies

def step(k, rng):
    """One footfall, cleats on the field."""
    tune = rng.uniform(0.88, 1.14)
    x = mix(thud(0.08, 120 * tune, 70 * tune, 0.012, 0.055),
            burst(rng, 300, 1800, 0.072, 0.002) * 0.45,
            grains(rng, 0.09, 22, 1500, 7000, 0.003, lambda: 0.008 + rng.exponential(0.018)) * 0.5)
    return x


def land(k, rng):
    """Back down after a jump."""
    x = mix(step(k, rng), late(step(k, rng) * 0.8, 0.028), thud(0.16, 110, 55, 0.02, 0.13) * 0.9)
    return air(x, rng, 0.06)


def _scrape(rng, seconds, low, high, rise, hold):
    t = times(seconds)
    env = smoothstep(0, rise, t) * (1 - smoothstep(hold, seconds, t)) ** 1.4
    n = band(noise(seconds, rng), low, high)
    n /= np.sqrt(np.mean(n ** 2)) * 3
    wander = band(noise(seconds, rng), 5, 28)
    n *= 1 + 0.55 * wander / np.abs(wander).max()
    g = grains(rng, seconds, int(520 * seconds), 1600, 9000, 0.004, lambda: rng.uniform(0, seconds))
    return (n + 0.5 * g) * env


def dive(k, rng):
    """Laid out: the body hits, then slides on its belly."""
    hit = mix(thud(0.24, 125, 52, 0.03, 0.2) * 1.2, burst(rng, 180, 1100, 0.168, 0.003) * 0.7)
    return air(mix(hit, late(_scrape(rng, 0.42, 380, 3600, 0.02, 0.05) * 0.75, 0.02)), rng, 0.06)


def slide(k, rng):
    """Feet first into a base."""
    x = _scrape(rng, 0.62, 500, 5200, 0.05, 0.16)
    return air(mix(x, thud(0.15, 105, 58, 0.03, 0.12) * 0.5), rng, 0.05)


def base(k, rng):
    """A foot on the bag."""
    return mix(thud(0.12, 165, 92, 0.015, 0.08), burst(rng, 300, 1600, 0.084, 0.0015) * 0.7)


# name: (how many takes, how)
SOUNDS = {
    'mitt': (4, mitt), 'glove': (4, glove), 'bobble': (2, bobble), 'tag': (2, tag),
    'pitch': (3, pitch), 'throw': (3, throw), 'swing': (3, swing), 'swing_big': (3, swing_big),
    'bounce_dirt': (3, bounce_dirt), 'bounce_grass': (3, bounce_grass),
    'fence_tin': (3, fence_tin), 'hit_metal': (2, hit_metal), 'hit_wood': (2, hit_wood),
    'hit_leaves': (2, hit_leaves), 'hit_donut': (1, hit_donut),
    'step': (6, step), 'land': (2, land), 'dive': (2, dive), 'slide': (2, slide), 'base': (2, base),
}

if __name__ == '__main__':
    for i, (name, (takes, make)) in enumerate(SOUNDS.items()):
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        for k in range(takes):
            save('field/%s_%d' % (name, k + 1), make(k, np.random.default_rng(100 * i + k)))
