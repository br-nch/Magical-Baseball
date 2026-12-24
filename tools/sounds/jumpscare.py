"""The Entity's jumpscare: the hiss of a dead TV channel, and the scream when he
appears: two cracked voices grinding against each other over a low growl, short
and falling away as the static comes back (JumpscareCut.SNOW_AT). Run from the repo root:
python tools/sounds/jumpscare.py"""
import numpy as np

from synth import RATE, band, noise, save, seamless, smoothstep, times

rng = np.random.default_rng(66)


def wander(seconds, rate, depth):
    """A random wobble, changing about `rate` times a second."""
    n = int(seconds * rate) + 3
    return depth * np.interp(times(seconds) * rate, np.arange(n), rng.uniform(-1.0, 1.0, n))


def voice(seconds, pitch, throat):
    """One screaming voice: overtones of a torn, unsteady pitch, loudest
    around the bands in `throat` (Hz, width, loudness)."""
    f = pitch * (1.0 + wander(seconds, 45.0, 0.05) + wander(seconds, 9.0, 0.06))
    phase = np.cumsum(f) / RATE
    out = np.zeros(len(f))
    for h in range(1, 22):
        hz = f * h
        amp = 0.12 / h
        for mid, width, loud in throat:
            amp = amp + loud * np.exp(-((hz - mid) / width) ** 2)
        out += amp * np.sin(2 * np.pi * phase * h) * (hz < 15000.0)
    # vocal cords flapping out of time: this is what makes it a scream, not a note
    flap = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(82.0 + wander(seconds, 30.0, 30.0)) / RATE)
    return out * (0.45 + 0.55 * flap)


LONG = 0.70   # s: a little past the picture
t = times(LONG)
rise = smoothstep(0.0, 0.09, t)
sag = 1.0 - 0.14 * smoothstep(0.25, LONG, t)
THROAT = [(1350.0, 420.0, 0.8), (2900.0, 600.0, 1.0), (4300.0, 800.0, 0.5)]
high = voice(LONG, (500.0 + 380.0 * rise) * sag, THROAT)
clash = voice(LONG, (530.0 + 440.0 * rise) * sag, THROAT)          # nearly the same note, grinding against it
low = voice(LONG, (210.0 + 120.0 * rise) * sag, [(900.0, 350.0, 0.9), (2300.0, 500.0, 0.5)])
air = band(noise(LONG, rng), 1800.0, 9000.0) * (0.7 + wander(LONG, 60.0, 0.5))
f = 62.0 + wander(LONG, 20.0, 12.0)
roar = np.tanh(4.0 * np.sin(2 * np.pi * np.cumsum(f) / RATE) + 2.0 * band(noise(LONG, rng), 60.0, 500.0) * 3.0)
scream = high / np.std(high) + 0.8 * clash / np.std(clash) + 0.8 * low / np.std(low) + 0.4 * air / np.std(air)
scream = np.tanh(0.7 * scream) + 0.25 * roar
scream *= smoothstep(0.0, 0.012, t) * (1.0 - 0.8 * smoothstep(0.30, LONG, t))
save('powers/scream', band(scream, 45.0, 11000.0), peak=0.95, fade_out=0.09)

hiss = band(noise(1.6, rng), 500.0, 9000.0)
crackle = band((rng.uniform(0, 1, len(hiss)) > 0.9992) * rng.uniform(-1, 1, len(hiss)) * 14.0, 300.0, 6000.0)
hum = 0.25 * np.sign(np.sin(2 * np.pi * 60.0 * times(1.6))) * 0.6
save('powers/static', seamless(hiss + crackle + band(hum, 0.0, 900.0), 0.1), peak=0.8, fade_out=0)
