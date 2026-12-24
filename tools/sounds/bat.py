"""Bat on ball: assets/sounds/bat/. Which one plays is decided in
scripts/audio/bat_sounds.gd. Run from the repo root: python tools/sounds/bat.py

A hit is a very short shove (harder hits are shorter, so brighter) that sets
the bat ringing. On the sweet spot the bat hardly shakes: all snap, with some
weight under it. Toward the end it rings hollow. Near the hands it's a dull,
buzzing thud. Over or under the ball the bat only skims it."""
import zlib

import numpy as np

from synth import RATE, band, late, mix, noise, ring, save, smoothstep, times

TAKES = 3
# how a wooden bat bends: Hz of each way it shakes
BEND = [172.0, 565.0, 1130.0, 1820.0, 2650.0]


def shove(x, seconds):
    """What a push this long does to a sound: longer is softer and duller."""
    n = max(3, int(RATE * seconds))
    w = np.sin(np.pi * (np.arange(n) + 0.5) / n)
    return np.convolve(x, w / w.sum())[:len(x)]


def snap(rng, low, high, fade, length=0.12):
    """The crack itself: a burst of noise gone in `fade` seconds."""
    t = times(length)
    return band(noise(length, rng) * np.exp(-t / fade) * smoothstep(0, 0.0004, t), low, high)


def level(x):
    return x / np.abs(x).max()


def bend(rng, amps, fades, tune=1.0, length=0.45):
    return ring(length, [(hz * tune * rng.uniform(0.985, 1.015), a, f) for hz, a, f in zip(BEND, amps, fades)], rng)


def park(x, rng, amount, seconds=0.7):
    """The crack coming back off the fence and the houses."""
    t = times(seconds)
    tail = np.convolve(x, noise(seconds, rng) * np.exp(-t / (seconds * 0.22)) * smoothstep(0.0, 0.03, t))
    tail = level(band(tail, 250, 2600)) * amount
    slap = band(x, 300, 2200) * amount
    return mix(x, late(tail, 0.02), late(slap, 0.115 + rng.uniform(-0.01, 0.01)), late(slap * 0.5, 0.21))


def sweet(rng, hard, tune):
    """hard 0..1, and a bit over for a crushed one."""
    crack = level(snap(rng, 900 + 300 * hard, 4500 + 5500 * hard, 0.007 + 0.005 * hard))
    wood = level(shove(ring(0.2, [(1240 * tune, 1.0, 0.055), (2080 * tune, 0.8, 0.04), (3150 * tune, 0.55 * hard, 0.03)], rng), 0.0011 - 0.0006 * hard))
    body = level(ring(0.25, [(205 * tune, 1.0, 0.11), (118 * tune, 0.9 * hard, 0.16)], rng))
    x = mix(crack * (0.45 + 0.55 * hard), wood * 0.75, body * (0.2 + 0.3 * hard))
    # pushed hard, so the snap is dense rather than spiky
    x = np.tanh(x * (1.0 + 1.6 * hard))
    return park(x, rng, 0.03 + 0.1 * hard)


def end(rng, hard, tune):
    wood = level(shove(bend(rng, [0.18, 0.9, 1.0, 0.7, 0.3], [0.20, 0.17, 0.11, 0.06, 0.04], 1.12 * tune), 0.0014 - 0.0005 * hard))
    crack = level(snap(rng, 1200, 4000 + 3000 * hard, 0.004))
    return park(np.tanh(mix(wood, crack * (0.25 + 0.4 * hard)) * (1.0 + 0.6 * hard)), rng, 0.02 + 0.05 * hard)


def handle(rng, hard, tune):
    wood = level(shove(bend(rng, [0.42, 1.0, 0.7, 0.15, 0.0], [0.24, 0.13, 0.06, 0.03, 0.02], 0.88 * tune), 0.0022 - 0.0007 * hard))
    # the sting in the hands: the bat shivers
    t = times(0.45)
    buzz = level(band(noise(0.45, rng), 300, 1500) * np.maximum(0, np.sin(2 * np.pi * 86 * tune * t)) ** 3 * np.exp(-t / 0.055))
    crack = level(snap(rng, 500, 2400, 0.004))
    x = band(mix(wood, buzz * (0.2 + 0.22 * hard), crack * (0.25 + 0.25 * hard)), low=170)
    return park(x, rng, 0.015 + 0.03 * hard)


def skim(rng, hard, tune):
    """Off the top or the bottom of the barrel: a thin slap and a scrape."""
    crack = level(snap(rng, 1900, 6500 + 3000 * hard, 0.004 + 0.002 * hard))
    wood = level(shove(ring(0.15, [(1630 * tune, 1.0, 0.045), (2900 * tune, 0.7, 0.03), (640 * tune, 0.5, 0.06)], rng), 0.0008))
    t = times(0.09)
    scrape = level(band(noise(0.09, rng), 2600, 7500) * smoothstep(0, 0.008, t) * np.exp(-t / 0.018))
    return park(mix(crack * 0.7, wood * 0.7, late(scrape, 0.002) * 0.3), rng, 0.02 + 0.05 * hard)


def tip(rng, tune):
    """Barely a nick."""
    tick = level(snap(rng, 2800, 9000, 0.0022))
    wood = level(ring(0.08, [(2350 * tune, 1.0, 0.025), (1500 * tune, 0.5, 0.03)], rng))
    t = times(0.07)
    hiss = level(band(noise(0.07, rng), 3500, 9000) * np.exp(-t / 0.016))
    return mix(tick * 0.7, wood * 0.5, hiss * 0.25)


def bunt(rng, tune):
    """The bat gives: a dead knock."""
    wood = level(shove(bend(rng, [0.2, 1.0, 1.1, 0.5, 0.0], [0.09, 0.07, 0.05, 0.03, 0.02], tune), 0.0022))
    return band(mix(wood, level(snap(rng, 600, 2600, 0.003)) * 0.3), low=350)


def jelly(rng, hard, tune):
    """Blobber's arm: a wet smack, then the wobble."""
    t = times(0.55)
    f = (150 + 260 * np.exp(-t / 0.035)) * tune * (1 + 0.16 * np.sin(2 * np.pi * 13 * t) * np.exp(-t / 0.2))
    blob = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / 0.11) * (1 + 0.5 * np.sin(2 * np.pi * 13 * t))
    smack = level(snap(rng, 350, 1800 + 2600 * hard, 0.016))
    drops = np.zeros(1)
    for _ in range(5):
        # little bubbles: each slides up as it pops
        d = times(0.035)
        hz = rng.uniform(500, 1100)
        drops = mix(drops, late(np.sin(2 * np.pi * hz * (d + 9 * d * d)) * np.sin(np.pi * d / 0.035) ** 2, rng.uniform(0.04, 0.3)) * rng.uniform(0.08, 0.2))
    return mix(level(blob), smack * (0.6 + 0.4 * hard), drops)


def chime(rng, tune):
    """Goes on top of the hit off Tratchuar's wand: a spray of bells, rising."""
    x = np.zeros(1)
    for i, step in enumerate([0, 4, 7, 11, 14, 19]):
        hz = 1318.5 * tune * 2 ** (step / 12)
        bell = ring(0.7, [(hz, 1.0, 0.55), (hz * 2.76, 0.35, 0.22), (hz * 5.4, 0.12, 0.09)], rng)
        x = mix(x, late(bell * smoothstep(0, 0.002, times(0.7)) * (0.85 ** i), i * 0.032 + rng.uniform(0, 0.006)))
    return x


SOUNDS = {
    'sweet_soft': (lambda r, k: sweet(r, 0.1, k), 0.7),
    'sweet_firm': (lambda r, k: sweet(r, 0.5, k), 0.75),
    'sweet_hard': (lambda r, k: sweet(r, 1.0, k), 0.95),
    'sweet_crush': (lambda r, k: sweet(r, 1.4, 0.93 * k), 1.0),
    'end_soft': (lambda r, k: end(r, 0.1, k), 0.5),
    'end_hard': (lambda r, k: end(r, 0.9, k), 0.75),
    'handle_soft': (lambda r, k: handle(r, 0.1, k), 0.55),
    'handle_hard': (lambda r, k: handle(r, 0.9, k), 0.8),
    'skim_soft': (lambda r, k: skim(r, 0.1, k), 0.45),
    'skim_hard': (lambda r, k: skim(r, 0.9, k), 0.7),
    'tip': (tip, 0.4),
    'bunt': (bunt, 0.5),
    'jelly_soft': (lambda r, k: jelly(r, 0.1, k), 0.6),
    'jelly_hard': (lambda r, k: jelly(r, 1.0, k), 0.85),
    'chime': (chime, 0.4),
}

if __name__ == '__main__':
    for name, (make, peak) in SOUNDS.items():
        for take in range(TAKES):
            rng = np.random.default_rng(zlib.crc32(name.encode()) + take)
            x = make(rng, [1.0, 1.035, 0.965][take])
            # drop the silence at the end
            loud = np.nonzero(np.abs(x) > np.abs(x).max() * 0.002)[0]
            save('bat/%s_%d' % (name, take + 1), x[:loud[-1] + 1], peak)
