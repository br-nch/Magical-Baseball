"""Makes the umpire's calls: assets/sounds/umpire/*.wav

    pip install numpy scipy pyworld sherpa-onnx
    python tools/sounds/umpire.py MODEL_DIR [OUT_DIR]

MODEL_DIR is the unpacked Kokoro voice model (Apache 2.0):
https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_0.tar.bz2

A speaking voice doesn't sound like an umpire, so each line is spoken by the
model and then turned into a shout: the pitch goes up and arches, the vowel he
leans on is drawn out, the voice gets brighter the way a raised one does, and
it is squashed flat and given a little of the park's echo.
"""
import os
import sys

import numpy as np
import pyworld as pw
import sherpa_onnx
from scipy.io import wavfile
from scipy.signal import butter, resample_poly, sosfilt

OUT_RATE = 44100
FRAME = 5.0          # ms per WORLD frame

ECHO = 12            # one voice for every call: it's one umpire

# file: (words, talking speed, pitch, how long the held part is stretched,
# how hard he yells: a ball is only said loudly)
CALLS = {
    "strike_1": ("Strike!", 1.0, 1.50, 1.5, 1.0),
    "strike_2": ("Strike!", 1.0, 1.62, 1.35, 1.0),
    "strike_3": ("Strike!", 1.1, 1.42, 1.8, 1.0),
    "strikeout_1": ("Strike three! You're out!", 1.05, 1.52, 1.35, 1.0),
    "strikeout_2": ("Strike three! You're out of here!", 1.1, 1.60, 1.25, 1.0),
    "ball_one": ("Ball one!", 0.9, 1.22, 1.0, 0.4),
    "ball_two": ("Ball two!", 0.9, 1.25, 1.0, 0.4),
    "ball_three": ("Ball three!", 0.9, 1.30, 1.0, 0.5),
    "walk_1": ("Ball four! Take your base!", 1.1, 1.30, 1.1, 0.4),
    "out_1": ("You're out!", 1.0, 1.55, 1.4, 1.0),
    "out_2": ("He's out!", 1.0, 1.60, 1.4, 1.0),
    "out_3": ("You're out!", 0.85, 1.45, 1.5, 1.0),
    "safe_1": ("Safe!", 0.95, 1.55, 1.4, 1.0),
    "safe_2": ("Safe! Safe!", 1.15, 1.50, 1.2, 1.0),
    "foul_1": ("Foul ball!", 0.9, 1.35, 1.1, 0.5),
    "foul_2": ("Foul!", 1.0, 1.30, 1.1, 0.5),
    "play_ball_1": ("Play ball!", 0.85, 1.45, 1.4, 1.0),
}


def load_voice(d):
    return sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(
        model=sherpa_onnx.OfflineTtsModelConfig(
            kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(
                model=f"{d}/model.onnx", voices=f"{d}/voices.bin",
                tokens=f"{d}/tokens.txt", data_dir=f"{d}/espeak-ng-data",
                lexicon=f"{d}/lexicon-us-en.txt"),
            num_threads=2)))


def trim(x, rate, floor=0.02):
    env = np.convolve(np.abs(x), np.ones(rate // 100) / (rate // 100), "same")
    on = np.flatnonzero(env > floor * env.max())
    return x[max(0, on[0] - rate // 100):on[-1] + rate // 25]


def shout(x, rate, pitch, hold, effort=1.0):
    """The same words, yelled."""
    x = x.astype(np.float64)
    f0, t = pw.harvest(x, rate, f0_floor=60, f0_ceil=400, frame_period=FRAME)
    f0 = pw.stonemask(x, f0, t, rate)
    sp = pw.cheaptrick(x, f0, t, rate)
    ap = pw.d4c(x, f0, t, rate)

    # stretch the loudest stretch of each voiced run; consonants keep their length
    energy = np.sqrt(sp.sum(axis=1))
    voiced = f0 > 0
    slow = np.ones(len(f0))
    edge = np.flatnonzero(np.diff(np.r_[0, voiced.astype(int), 0]))
    runs = [(a, b) for a, b in zip(edge[::2], edge[1::2]) if b - a >= 8]
    longest = max((b - a for a, b in runs), default=1)
    for a, b in runs:
        core = energy[a:b] > 0.45 * energy[a:b].max()
        # the longest run gets the full hold, short ones less
        slow[a:b] += core * (hold - 1.0) * ((b - a) / longest)
    slow = np.convolve(np.pad(slow, 4, "edge"), np.ones(9) / 9, "valid")
    clock = np.cumsum(slow)
    n = int(clock[-1])
    src = np.interp(np.arange(n), clock, np.arange(len(f0)))
    i0 = np.clip(src.astype(int), 0, len(f0) - 2)
    w = (src - i0)[:, None]
    sp = np.exp(np.log(sp[i0]) * (1 - w) + np.log(sp[i0 + 1]) * w)
    ap = ap[i0] * (1 - w) + ap[i0 + 1] * w
    f0 = f0[np.round(src).astype(int).clip(0, len(f0) - 1)]

    # pitch: up, with an arch over each run (yelling swoops up and falls off)
    v = f0 > 0
    if v.any():
        mid = np.exp(np.log(f0[v]).mean())
        edge = np.flatnonzero(np.diff(np.r_[0, v.astype(int), 0]))
        for a, b in zip(edge[::2], edge[1::2]):
            u = np.linspace(0, 1, b - a)
            arch = 0.9 + 0.2 * np.sin(np.pi * u ** 0.7) - 0.12 * u ** 3
            f0[a:b] = mid * (f0[a:b] / mid) ** 0.6 * pitch * arch
        jitter = np.random.default_rng(7).normal(0, 1, len(f0))
        f0 *= 1 + 0.012 * np.convolve(jitter, np.ones(3) / 3, "same")   # some gravel

    # a raised voice is brighter, and its lowest formant moves up
    hz = np.linspace(0, rate / 2, sp.shape[1])
    warp = hz / (1 + 0.10 * effort * np.exp(-((hz - 700) / 500) ** 2))
    sp = np.stack([np.exp(np.interp(warp, hz, np.log(s))) for s in sp])
    gain = 9.0 * np.clip(np.log2(np.maximum(hz, 1) / 500), -1, 2.2)
    gain -= 9.0 * np.clip((hz - 5000) / 5000, 0, 1)
    gain *= effort
    sp *= 10 ** (np.where(v[:, None], gain, 0.25 * gain) / 10)
    return pw.synthesize(f0, sp, ap, rate, FRAME)


def finish(x, rate):
    x = resample_poly(x, OUT_RATE, rate)
    x = sosfilt(butter(2, 160, "high", fs=OUT_RATE, output="sos"), x)
    # squash it: a fast compressor, then a soft clip for the rasp
    env = np.sqrt(np.convolve(x * x, np.ones(900) / 900, "same")) + 1e-6
    x = x * (np.maximum(env, 0.03 * env.max()) / env.max()) ** -0.45
    x = np.tanh(2.2 * x / np.abs(x).max())
    # the park answers: a few early reflections and a faint slap off the houses
    out = np.zeros(len(x) + int(0.45 * OUT_RATE))
    out[:len(x)] = x
    dull = sosfilt(butter(1, 2200, "low", fs=OUT_RATE, output="sos"), x)
    for delay, g in ((0.019, 0.16), (0.041, 0.12), (0.067, 0.09), (0.21, 0.10), (0.33, 0.045)):
        a = int(delay * OUT_RATE)
        out[a:a + len(x)] += g * dull
    fade = int(0.08 * OUT_RATE)
    out[-fade:] *= np.linspace(1, 0, fade)
    # same loudness for every call
    loud = np.sqrt(np.mean(np.sort(out ** 2)[-len(out) // 3:]))
    out *= 0.30 / loud
    return np.tanh(out * 1.1) / 1.1 * 0.95


def main():
    model = sys.argv[1]
    here = os.path.dirname(os.path.abspath(__file__))
    dest = sys.argv[2] if len(sys.argv) > 2 else os.path.join(here, "../../assets/sounds/umpire")
    os.makedirs(dest, exist_ok=True)
    tts = load_voice(model)
    for name, (words, speed, pitch, hold, effort) in CALLS.items():
        a = tts.generate(words, sid=ECHO, speed=speed)
        x = trim(np.array(a.samples), a.sample_rate)
        y = finish(shout(x, a.sample_rate, pitch, hold, effort), a.sample_rate)
        wavfile.write(f"{dest}/{name}.wav", OUT_RATE, np.int16(y * 32767))
        print(f"{name:14s} {len(y) / OUT_RATE:.2f}s")


if __name__ == "__main__":
    main()
