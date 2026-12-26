"""Rebuild three original dry mono serpent calls at the game's 48 kHz rate.

These are non-musical, procedural foley: asymmetric air pressure through a
constricted airway, broadband turbulent noise, no oscillators or recordings.
Requires NumPy and SciPy. Run from any directory; output defaults to the
production cue bank (hiss0.wav through hiss2.wav).
"""
from pathlib import Path
import argparse
import wave

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 48000
TAKES = (
    (71037, .82, .033, .16, 1.00, .110),
    (98691, .72, .021, .13, 1.13, .116),
    (38453, .92, .048, .19, .90, .107),
)


def filtered_noise(rng, size, low, high, order=3):
    white = rng.normal(0.0, 1.0, size + 2048)
    noise = sosfilt(butter(order, (low, high), fs=RATE, btype="bandpass", output="sos"), white)[2048:]
    return noise / np.std(noise)


def smooth_ramp(frac):
    t = np.clip(frac, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def hiss(seed, duration, attack, release, size, target_rms):
    rng = np.random.default_rng(seed)
    n = round(duration * RATE)
    t = np.arange(n) / RATE
    # A shallow broad lower resonance, a continuous sibilant jet and its
    # finer eddies. All bands are independent noise, not pitched snarls.
    body = filtered_noise(rng, n, 850 * size, 2450 * size)
    jet = filtered_noise(rng, n, 2300 * size, 7500 * size)
    fizz = filtered_noise(rng, n, 5900 * size, 11600 * size, order=2)

    # Real variable air pressure: smooth asymmetric breath, with nonzero
    # sustain and small stochastic eddies instead of periodic tremolo or
    # conspicuous repeated growl pulses. Starts/stops without clicks.
    knot_t = np.linspace(0, duration, 13)
    pressure = np.interp(t, knot_t, rng.uniform(.78, 1.0, len(knot_t)))
    rough = filtered_noise(rng, n, 17, 91)
    pressure *= np.clip(1 + .057 * rough, .8, 1.2)
    envelope = smooth_ramp(t / attack) * smooth_ramp((duration - t - 1/RATE) / release)
    envelope *= (1.0 - .18 * (t / duration)) * pressure
    stream = envelope * (.25 * body + .83 * jet + .50 * fizz)

    # Match the previous bank's working loudness; leave transient headroom
    # for proximity attenuation, pitch variation and the real room effect.
    stream = np.tanh(stream * .45)
    stream *= target_rms / np.sqrt(np.mean(stream ** 2))
    peak = np.max(np.abs(stream))
    if peak > .82:
        stream *= .82 / peak
    stream[0] = stream[-1] = 0.0
    return np.round(stream * 32767).astype("<i2")


def bake(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for index, parameters in enumerate(TAKES):
        samples = hiss(*parameters)
        with wave.open(str(folder / f"hiss{index}.wav"), "wb") as stream:
            stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            stream.writeframes(samples.tobytes())


if __name__ == "__main__":
    default = Path(__file__).resolve().parents[2] / "abbey4" / "audio"
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=default)
    bake(parser.parse_args().out)
