"""Makes the menu sounds and the character power sounds from scratch.
The menus are a ballpark organ and knocks on a wooden bat; each power has its
own. Run from the repo root:
    python tools/sounds/menu_powers.py            (all of them)
    python tools/sounds/menu_powers.py gulp sob   (just these)
Writes assets/sounds/ui/<name>.wav and assets/sounds/powers/<name>.wav."""
import sys

import numpy as np

from synth import RATE, band, save, times
from tones import (bell, env, glide, hz, level, modes, organ, osc, place, room,
                   swept_noise, wood)

rng = np.random.default_rng

# ---------------------------------------------------------------- menus


def move():
    return wood(880, 0.06, 0.25)


def change():
    """Scoreboard flaps turning over."""
    return place((0, wood(1250, 0.05, 0.8, 2) * 0.6), (0.035, wood(1050, 0.05, 0.8, 3) * 0.8), (0.075, wood(760, 0.07, 0.6, 4)))


def select():
    return room(place((0, wood(520, 0.1, 0.5) * 0.9), (0.012, organ('G4', 0.08, 0.5)), (0.075, organ('C5', 0.17, 0.6)), (0.075, organ('E5', 0.17, 0.4))))


def back():
    return room(place((0, wood(430, 0.09, 0.3) * 0.7), (0.01, organ('E5', 0.075, 0.4)), (0.07, organ('G4', 0.14, 0.5))))


def deny():
    thud = lambda: organ('C3', 0.09, 0.6) + organ('C#3', 0.09, 0.6)
    return place((0, thud()), (0.115, thud()))


def page():
    d = 0.13
    paper = swept_noise(d, glide(d, [(0, 1400), (d, 4200)]), 1800, 5) * np.sin(np.pi * times(d) / d) ** 2
    return place((0, paper * 0.5), (0.1, wood(1500, 0.04, 0.5) * 0.5))


def pick():
    """The ball into a mitt, and a quick chord on the organ."""
    d = 0.12
    pop = np.sin(osc(glide(d, [(0, 260), (0.03, 120), (d, 90)]))) * env(d, 0.001, 0.05, 0.03)
    slap = band(rng(6).standard_normal(int(RATE * d)), 600, 4500) * env(d, 0.0005, 0.05, 0.012)
    notes = [(0.03 + 0.045 * i, organ(n, 0.30 - 0.045 * i, 0.33)) for i, n in enumerate(['C5', 'E5', 'G5', 'C6'])]
    return room(place((0, pop * 1.2 + slap * 0.35), *notes))


def unpick():
    notes = [(0.05 * i, organ(n, 0.09, 0.35)) for i, n in enumerate(['G5', 'E5', 'C5'])]
    return room(place(*notes, (0.13, wood(400, 0.08, 0.3) * 0.5)))


def lift():
    d = 0.11
    return place((0, wood(700, 0.05, 0.3) * 0.6), (0.01, np.sin(osc(glide(d, [(0, 420), (d, 840)]))) * env(d, 0.005, 0.07) * 0.5))


def drop():
    d = 0.08
    return place((0, np.sin(osc(glide(d, [(0, 700), (d, 380)]))) * env(d, 0.005, 0.03) * 0.4), (0.06, wood(360, 0.12, 0.6)))


def shuffle():
    """A riffled deck of cards."""
    parts, t = [], 0.0
    r = rng(8)
    for i in range(20):
        parts.append((t, wood(r.uniform(1500, 2300), 0.03, 1.4, 20 + i) * (0.35 + 0.02 * i)))
        t += 0.026 - 0.0008 * i + r.uniform(-0.003, 0.003)
    return place(*parts, (t + 0.05, wood(480, 0.1, 0.9)))


def ready():
    chord = lambda ns, d: sum(organ(n, d, 0.3) for n in ns)
    return room(place((0, chord(['F4', 'A4', 'C5'], 0.11)), (0.12, chord(['G4', 'B4', 'D5'], 0.11)), (0.24, chord(['C5', 'E5', 'G5'], 0.32))), 0.25)


def start():
    """The organist sees everybody take the field."""
    tune = [('C5', 0.0, 0.10), ('C5', 0.13, 0.07), ('D5', 0.22, 0.10), ('E5', 0.35, 0.10), ('C5', 0.48, 0.10), ('A5', 0.61, 0.20), ('G5', 0.87, 0.62)]
    bass = [(['C4', 'E4'], 0.0, 0.2), (['F4', 'A4'], 0.35, 0.2), (['F4', 'B4', 'D5'], 0.61, 0.2), (['C4', 'E4', 'G4', 'C5'], 0.87, 0.62)]
    parts = [(at, organ(n, d, 0.6)) for n, at, d in tune]
    parts += [(at, sum(organ(n, d, 0.22) for n in ns)) for ns, at, d in bass]
    return room(place(*parts), 0.3, 0.8)


def pause():
    """The organ running out of air."""
    d = 0.34
    f = glide(d, [(0, hz('G4')), (0.08, hz('G4')), (d, hz('G3') * 0.8)])
    x = sum(a * np.sin(k * osc(f)) for k, a in [(1, 1), (1.5, 0.3), (2, 0.5), (3, 0.25), (4, 0.15)])
    return place((0, wood(450, 0.08, 0.4) * 1.1), (0.01, x * env(d, 0.006, 0.12) * 0.4))


def resume():
    d = 0.22
    f = glide(d, [(0, hz('G3')), (0.13, hz('G4')), (d, hz('G4'))])
    x = sum(a * np.sin(k * osc(f)) for k, a in [(1, 1), (1.5, 0.3), (2, 0.5), (3, 0.25), (4, 0.15)])
    return place((0, x * env(d, 0.02, 0.06) * 0.4), (0.13, wood(620, 0.08, 0.4) * 0.9))


def _coin(f, d):
    return modes(f, [(1, 1, d * 0.4), (1.004, 0.6, d * 0.35), (1.73, 0.5, d * 0.25), (2.61, 0.45, d * 0.15), (3.9, 0.2, d * 0.07)], d)


def coin_toss():
    """A thumb flicks the coin up: it rings, fluttering as it turns."""
    d = 1.3
    t = times(d)
    flutter = 0.55 + 0.45 * np.cos(2 * np.pi * 8.2 * t)
    return room(place((0, wood(1500, 0.03, 1.0) * 0.5), (0.004, _coin(2350, d) * flutter)), 0.15)


def coin_land():
    """Down it comes, bounces once (CoinFlip.BOUNCE), and somebody picks first."""
    hit = lambda f, s: _coin(f, 0.35) * 0.6 + wood(520, 0.35, 0.8, s)
    rattle = [(0.35 + 0.045 * i - 0.002 * i * i, _coin(2100 + 40 * i, 0.12) * (0.4 - 0.06 * i)) for i in range(6)]
    call = [(0.15, organ('G4', 0.10, 0.5)), (0.27, sum(organ(n, 0.38, 0.35) for n in ('C5', 'E5', 'G5')))]
    return room(place((0, hit(2050, 90)), (0.35, hit(2200, 91) * 0.5), *rattle, *call), 0.2)


# ---------------------------------------------------------------- stars


def star_ready():
    notes = [(0.055 * i, bell(hz(n), 0.6, 0.5)) for i, n in enumerate(['E6', 'G6', 'B6', 'E7'])]
    return room(place(*notes), 0.3)


def star_off():
    notes = [(0.06 * i, bell(hz(n), 0.25, 0.5)) for i, n in enumerate(['B6', 'E6'])]
    return room(place(*notes), 0.2)


# ---------------------------------------------------------------- powers


def zoom():
    """Sonnet: feet spinning on the spot, then gone."""
    parts, t = [], 0.0
    for i in range(8):
        f = 230 + 38 * i
        d = 0.05
        parts.append((t, np.sin(osc(glide(d, [(0, f * 1.35), (d, f)]))) * env(d, 0.001, 0.02, 0.018) * (0.5 + 0.05 * i)))
        t += 0.034 - 0.0018 * i
    d = 0.55
    whoosh = swept_noise(d, glide(d, [(0, 700), (0.10, 3600), (d, 500)]), 900, 11) * glide(d, [(0, 0), (0.07, 1), (0.2, 0.5), (d, 0)])
    ping = np.sin(osc(glide(d, [(0, 900), (0.06, 2300), (d, 500)]))) * glide(d, [(0, 0), (0.05, 0.28), (0.25, 0.1), (d, 0)])
    return room(place(*parts, (t - 0.02, whoosh * 0.9 + ping)), 0.12)


def skid():
    """Sonnet's shoes when he tries to turn round."""
    d = 0.42
    t = times(d)
    jitter = band(rng(12).standard_normal(len(t)), 5, 70)
    f = glide(d, [(0, 1050), (0.08, 1320), (d, 900)]) * (1 + 0.035 * jitter / jitter.std())
    x = sum(a * np.sin(k * osc(f)) for k, a in [(1, 1), (2, 0.6), (3, 0.35), (4, 0.15)])
    rub = band(rng(13).standard_normal(len(t)), 700, 3500)
    stutter = 0.65 + 0.35 * np.sign(np.sin(2 * np.pi * 47 * t))
    return (x * 0.5 * band(stutter, 0.5, 600) + rub * 0.4) * env(d, 0.015, 0.16)


def platter():
    """Sterling: the ball rings on the silver, and he's away."""
    ring = modes(1870, [(1, 1, 0.42), (1.006, 0.6, 0.38), (2.32, 0.6, 0.25), (3.87, 0.4, 0.14), (5.63, 0.25, 0.07), (7.1, 0.15, 0.04)], 1.3)
    d = 0.5
    air = swept_noise(d, glide(d, [(0, 500), (0.16, 1900), (d, 700)]), 600, 14) * np.sin(np.pi * times(d) / d) ** 2
    return room(place((0, ring * 0.7), (0.05, air * 0.55)), 0.15)


def lick():
    """Blobber: slurp, he's going to eat this one."""
    d = 0.42
    t = times(d)
    f = glide(d, [(0, 500), (0.3, 1500), (d, 2300)])
    wet = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(glide(d, [(0, 18), (d, 42)])) / RATE)
    x = swept_noise(d, f, 420, 15) * wet + 0.22 * np.sin(osc(f * 0.5)) * wet
    smack = np.sin(osc(glide(0.05, [(0, 1100), (0.05, 420)]))) * env(0.05, 0.001, 0.02, 0.015)
    return place((0, x * glide(d, [(0, 0), (0.08, 0.7), (0.33, 1), (d, 0)])), (d + 0.03, smack * 0.9))


def not_hungry():
    """Blobber: a small burp instead."""
    d = 0.3
    t = times(d)
    f = glide(d, [(0, 95), (0.1, 118), (d, 70)]) * (1 + 0.06 * np.sin(2 * np.pi * 29 * t))
    ph = osc(f)
    x = sum(np.sin(k * ph) * (np.exp(-((k * 95 - 480) / 200) ** 2) + 0.5 * np.exp(-((k * 95 - 1050) / 250) ** 2) + 0.12) for k in range(1, 18))
    return x * env(d, 0.012, 0.1)


def _glug(f0, f1, d):
    return np.sin(osc(glide(d, [(0, f0), (d * 0.55, f1), (d, f1 * 1.5)]))) * env(d, 0.004, d * 0.35)


def gulp():
    """Blobber: a whole baseball goes down, and he swells up like a balloon."""
    d = 0.09
    pop = band(rng(16).standard_normal(int(RATE * d)), 300, 1800) * env(d, 0.001, 0.03, 0.012)
    s = 0.55
    t = times(s)
    f = glide(s, [(0, 170), (s, 520)]) * (1 + 0.05 * np.sin(2 * np.pi * 17 * t))
    ph = osc(f)
    rubber = sum(np.sin(k * ph) / k for k in range(1, 9)) * (0.7 + 0.3 * np.sin(2 * np.pi * 34 * t)) * glide(s, [(0, 0), (0.1, 0.8), (0.42, 1), (s, 0)])
    return room(place((0, pop * 0.7), (0.01, _glug(520, 150, 0.17)), (0.20, _glug(300, 85, 0.20) * 1.1), (0.42, band(rubber, 200, 2600) * 0.33)), 0.08)


def _fiddle(dur, freq, loud):
    """A bowed string: saw overtones through a violin's body."""
    ph = osc(freq)
    f0 = freq.mean()
    body = lambda f: 0.5 * np.exp(-((f - 460) / 220) ** 2) + np.exp(-((f - 1100) / 500) ** 2) + 0.7 * np.exp(-((f - 2700) / 900) ** 2) + 0.12
    x = sum(np.sin(k * ph) / k ** 0.7 * body(k * f0) for k in range(1, 16))
    bow = band(rng(17).standard_normal(len(ph)), 1500, 6000) * 0.05
    return (x + bow) * loud


def sob():
    """Pierrot gave up a hit: the world's smallest violin."""
    d = 1.35
    t = times(d)
    vib = 1 + 0.013 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.1) / 0.25, 0, 1)
    e5, d5, c5, b4 = hz('E5'), hz('D5'), hz('C5'), hz('G#4')
    f = glide(d, [(0, e5 * 0.97), (0.05, e5), (0.32, e5), (0.40, d5), (0.52, d5), (0.60, c5), (0.72, c5), (0.86, b4), (d, b4 * 0.985)]) * vib
    loud = glide(d, [(0, 0), (0.07, 0.8), (0.3, 1), (0.36, 0.7), (0.5, 0.9), (0.56, 0.65), (0.8, 0.9), (1.0, 0.7), (d, 0)])
    return room(_fiddle(d, f, loud), 0.35, 0.8)


def cheer_up():
    """Pierrot struck him out: all better."""
    d = 0.75
    t = times(d)
    vib = 1 + 0.012 * np.sin(2 * np.pi * 6.5 * t) * np.clip((t - 0.35) / 0.1, 0, 1)
    f = glide(d, [(0, hz('G4')), (0.09, hz('G4')), (0.30, hz('C6')), (d, hz('C6'))]) * vib
    x = _fiddle(d, f, glide(d, [(0, 0), (0.03, 0.8), (0.3, 1), (0.5, 0.8), (d, 0)]))
    chimes = [(0.28 + 0.06 * i, bell(hz(n), 0.5, 2.2)) for i, n in enumerate(['C6', 'E6', 'G6', 'C7'])]
    return room(place((0, x), *chimes), 0.3)


def _bite(seed, big):
    """Teeth through sugar and dough, then a chew."""
    r = rng(seed)
    parts = []
    for i in range(int(26 * big)):
        d = r.uniform(0.004, 0.012)
        f = r.uniform(700, 3600)
        grain = band(r.standard_normal(int(RATE * 0.03)), f * 0.7, f * 1.4) * env(0.03, 0.0005, 0.01, d)
        parts.append((r.beta(1.3, 3) * 0.11 * big, grain * r.uniform(0.7, 2.2)))
    d = 0.12
    om = np.sin(osc(glide(d, [(0, 210), (d, 105)]))) * env(d, 0.005, 0.06) * 0.45
    chew = band(r.standard_normal(int(RATE * 0.09)), 350, 1500) * env(0.09, 0.02, 0.05) * 0.8
    return place(*parts, (0, om), (0.19, chew))


def bite_1():
    return _bite(31, 0.9)


def bite_2():
    return _bite(32, 1.0)


def last_bite():
    return _bite(33, 1.35)


def swallow():
    """Home Run: the donut's gone, and he feels great."""
    ding = place((0, bell(hz('G6'), 0.4, 0.35)), (0.08, bell(hz('C7'), 0.7, 0.45)))
    return room(place((0, _glug(420, 140, 0.16)), (0.2, ding)), 0.15)


def stroll():
    """Home Run whistling his way to first."""
    tune = [('G5', 0.0, 0.17), ('E5', 0.19, 0.10), ('G5', 0.31, 0.10), ('A5', 0.43, 0.24), ('G5', 0.71, 0.18), ('E5', 0.93, 0.12), ('F5', 1.07, 0.12), ('D5', 1.21, 0.12), ('C5', 1.36, 0.42)]
    parts = []
    for i, (n, at, d) in enumerate(tune):
        f = hz(n) * 2
        t = times(d)
        c = glide(d, [(0, f * 0.94), (0.03, f), (d, f * 0.995)]) * (1 + 0.012 * np.sin(2 * np.pi * 6 * t) * np.clip((t - 0.1) / 0.1, 0, 1))
        e = env(d, 0.018, 0.045)
        parts.append((at, (np.sin(osc(c)) + 0.05 * np.sin(2 * osc(c)) + 0.14 * swept_noise(d, c, 300, 40 + i)) * e))
    return room(place(*parts), 0.22)


def bonus():
    """Home Run was right: the extra run drops in like a coin."""
    ching = lambda f: modes(f, [(1, 1, 0.3), (1.5, 0.5, 0.2), (2.76, 0.5, 0.12), (4.1, 0.25, 0.06)], 0.8)
    drawer = band(rng(18).standard_normal(int(RATE * 0.06)), 900, 6000) * env(0.06, 0.001, 0.03, 0.015)
    return room(place((0, drawer * 0.5), (0.05, ching(1980) * 0.6), (0.14, ching(2640) * 0.8)), 0.2)


def wand_pull():
    """Tratchuar's wand draws the ball in."""
    d = 0.5
    t = times(d)
    f = glide(d, [(0, 420), (d, 1250)]) * (1 + 0.02 * np.sin(2 * np.pi * 11 * t))
    hum = (np.sin(osc(f)) + 0.5 * np.sin(osc(f * 1.5)) + 0.25 * np.sin(osc(f * 2.01))) * glide(d, [(0, 0), (0.12, 0.7), (0.4, 1), (d, 0)])
    dust = [(0.05 * i, bell(hz(n), 0.35, 0.35)) for i, n in enumerate(['A5', 'C#6', 'E6', 'G#6', 'A6', 'C#7', 'E7'])]
    return room(place((0, hum * 0.5), *dust), 0.25)


TIMBER_LANDS = 0.4   # s, TimberMove.fall


def timber():
    """Stilts tips over like a tree: a creak that quickens, then the crash."""
    d = TIMBER_LANDS
    r = rng(21)
    parts, t, i = [], 0.0, 0
    while t < d - 0.02:
        parts.append((t, wood(r.uniform(330, 380) * (1 + 0.9 * t), 0.05, 0.5, 60 + i) * (0.25 + 0.5 * t)))
        t += 0.034 - 0.055 * t
        i += 1
    boom = np.sin(osc(glide(0.3, [(0, 150), (0.06, 70), (0.3, 50)]))) * env(0.3, 0.001, 0.1, 0.09)
    dirt = band(r.standard_normal(int(RATE * 0.3)), 200, 1600) * env(0.3, 0.001, 0.1, 0.06)
    parts += [(d, boom * 1.3 + dirt * 0.4), (d, wood(290, 0.16, 0.8, 80) * 1.2), (d + 0.07, wood(410, 0.12, 0.6, 81) * 0.8), (d + 0.17, wood(350, 0.1, 0.4, 82) * 0.4)]
    return room(place(*parts), 0.15)


def between():
    """The ball rattles through between his stilts, and he's left standing."""
    d = 0.4
    slide = np.sin(osc(glide(d, [(0, 1250), (d, 480)]))) * env(d, 0.02, 0.12) * 0.35
    return room(place((0, wood(640, 0.1, 0.6)), (0.075, wood(500, 0.12, 0.6)), (0.17, slide)), 0.12)


def _slurp(d, f0, f1, seed):
    """Something wet pulled in, wobbling faster and faster."""
    f = glide(d, [(0, f0), (d, f1)])
    wet = 0.6 + 0.4 * np.sin(osc(glide(d, [(0, 22), (d, 48)])))
    x = swept_noise(d, f, 380, seed) + 0.35 * np.sin(osc(f * 0.6))
    return x * wet * glide(d, [(0, 0), (d * 0.2, 0.8), (d * 0.8, 1), (d, 0)])


def tongue():
    """Gremlin's tongue shoots out: a stretchy thwip."""
    d = 0.2
    f = glide(d, [(0, 260), (0.13, 1150), (d, 900)]) * (1 + 0.05 * np.sin(2 * np.pi * 38 * times(d)))
    band_ = sum(np.sin(k * osc(f)) / k for k in (1, 2, 3)) * env(d, 0.004, 0.08)
    air = swept_noise(d, glide(d, [(0, 900), (0.13, 4200), (d, 2500)]), 900, 51) * env(d, 0.01, 0.1)
    pop = np.sin(osc(glide(0.05, [(0, 900), (0.05, 250)]))) * env(0.05, 0.001, 0.02, 0.015)
    return place((0, pop * 0.9), (0.005, band_ * 0.4 + air * 0.6))


def tongue_catch():
    """The ball sticks to it, and in it comes."""
    d = 0.09
    splat = band(rng(52).standard_normal(int(RATE * d)), 300, 2600) * env(d, 0.0005, 0.04, 0.016)
    smack = np.sin(osc(glide(0.06, [(0, 1000), (0.06, 380)]))) * env(0.06, 0.001, 0.02, 0.018)
    return place((0, splat * 0.9), (0, np.sin(osc(glide(d, [(0, 330), (d, 120)]))) * env(d, 0.001, 0.04, 0.03)),
                 (0.07, _slurp(0.2, 700, 2100, 53) * 0.8), (0.28, smack * 0.9))


def tongue_miss():
    """Nothing on it: he reels it back in."""
    return place((0, _slurp(0.28, 1500, 600, 54)), (0.28, np.sin(osc(glide(0.07, [(0, 420), (0.07, 190)]))) * env(0.07, 0.002, 0.03, 0.03) * 0.8))


def _chip(f, d, loud=1.0):
    ph = osc(np.full(int(RATE * d), float(f)))
    return loud * sum(np.sin(k * ph) / k for k in (1, 3, 5, 7)) * env(d, 0.002, 0.012)


def ask():
    """"grok is this true?" pops up in the thread."""
    pop = lambda f: np.sin(osc(glide(0.09, [(0, f * 0.7), (0.025, f), (0.09, f)]))) * env(0.09, 0.002, 0.05, 0.05)
    return room(place((0, pop(880)), (0.085, pop(1318))), 0.12)


def think():
    """Grok working it out: a second of blips."""
    r = rng(19)
    scale = [hz(n) for n in ('C5', 'E5', 'G5', 'A5', 'C6', 'D6', 'E6')]
    return place(*[(0.08 * i, _chip(r.choice(scale), 0.05, 0.4 + 0.03 * i)) for i in range(12)])


def verdict():
    """Grok: no."""
    d = 0.42
    note = lambda f, d: band(_chip(f, d) + 0.7 * _chip(f * 1.007, d) + 0.6 * _chip(f / 2, d), 90, 3200)
    return room(place((0, note(hz('E4'), 0.14)), (0.18, note(hz('Bb3'), d))), 0.15)


# ---------------------------------------------------------------- files

## name: loudness in dB (loudest 50 ms). Things heard constantly are quiet.
MENU = {
    'move': -27, 'change': -23, 'select': -18, 'back': -20, 'deny': -21, 'page': -25,
    'pick': -17, 'unpick': -20, 'lift': -22, 'drop': -20, 'shuffle': -22, 'ready': -18,
    'start': -17, 'pause': -19, 'resume': -19,
    'coin_toss': -20, 'coin_land': -17,
}
POWERS = {
    'star_ready': -20, 'star_off': -23,
    'zoom': -16, 'skid': -21, 'platter': -18, 'lick': -18, 'not_hungry': -19, 'gulp': -14,
    'sob': -18, 'cheer_up': -17, 'bite_1': -18, 'bite_2': -18, 'last_bite': -16, 'swallow': -17,
    'stroll': -21, 'bonus': -16, 'wand_pull': -19, 'tongue': -17, 'tongue_catch': -16, 'tongue_miss': -21,
    'timber': -15, 'between': -18, 'ask': -17, 'think': -22, 'verdict': -15,
}


def main():
    only = sys.argv[1:]
    for folder, sounds in (('ui', MENU), ('powers', POWERS)):
        for name, loud in sounds.items():
            if not only or name in only:
                x = level(globals()[name](), loud)
                save('%s/%s' % (folder, name), x, peak=np.abs(x).max(), fade_out=0.004)


if __name__ == '__main__':
    main()
