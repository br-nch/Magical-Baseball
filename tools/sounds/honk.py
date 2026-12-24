"""Goose's honk. "Ha-ronk": a short low note that cracks up into a long brassy
one. Built from the overtones of a buzzing reed, loudest around a goose's nasal
bands. Run from the repo root: python tools/sounds/honk.py"""
import numpy as np

from synth import RATE, band, noise, save, smoothstep, times

rng = np.random.default_rng(1)
t = times(0.62)
f = np.where(t < 0.12, 290.0, 470.0 - 150.0 * smoothstep(0.2, 0.6, t))
f = f * (1.0 + 0.012 * np.sin(2 * np.pi * 31.0 * t))   # the rattle in it
phase = np.cumsum(f) / RATE
v = np.zeros_like(t)
for h in range(1, 15):
    hz = f * h
    amp = 0.25 / h + np.exp(-((hz - 1150.0) / 380.0) ** 2) + 0.55 * np.exp(-((hz - 2600.0) / 600.0) ** 2)
    v += amp * np.sin(2 * np.pi * phase * h)
v += band(noise(0.62, rng), high=3500.0) * 0.5
env = smoothstep(0.0, 0.015, t) * (1.0 - 0.75 * np.exp(-((t - 0.125) / 0.014) ** 2)) * (1.0 - smoothstep(0.42, 0.61, t))
save('powers/honk', v * env * np.where(t < 0.12, 0.7, 1.0), peak=0.915)
