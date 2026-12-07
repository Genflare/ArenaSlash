"""Build the original Arena Slash combat cues with Python's standard library."""

from array import array
from math import exp, pi, sin, tanh
from pathlib import Path
from random import Random
import sys
import wave


RATE = 24000
OUT = Path(__file__).resolve().parent


class Cue:
    def __init__(self, name, seconds, seed):
        self.name = name
        self.samples = [0.0] * round(seconds * RATE)
        self.noise_source = Random(seed)

    def layer(self, start, duration, amplitude, oscillator, attack=0.006, decay=3.0):
        offset = round(start * RATE)
        count = min(round(duration * RATE), len(self.samples) - offset)
        for index in range(count):
            t = index / RATE
            progress = index / count
            release = min(1.0, (count - index) / (RATE * 0.015))
            envelope = min(1.0, t / attack) * exp(-decay * progress) * release
            self.samples[offset + index] += oscillator(progress) * envelope * amplitude

    def tone(self, start, duration, frequency, end, amplitude, color=0.0,
             attack=0.006, decay=3.0):
        phase = 0.0

        def oscillator(progress):
            nonlocal phase
            phase += 2 * pi * frequency * (end / frequency) ** progress / RATE
            return sin(phase) + color * (0.55 * sin(phase * 3) + 0.25 * sin(phase * 5))

        self.layer(start, duration, amplitude, oscillator, attack, decay)
        return self

    def noise(self, start, duration, amplitude, low, high, attack=0.006, decay=3.0):
        low_value = 0.0
        high_value = 0.0
        low_step = 1 - exp(-2 * pi * low / RATE)
        high_step = 1 - exp(-2 * pi * high / RATE)

        def oscillator(_progress):
            nonlocal low_value, high_value
            fresh = self.noise_source.uniform(-1, 1)
            low_value += (fresh - low_value) * low_step
            high_value += (fresh - high_value) * high_step
            return high_value - low_value

        self.layer(start, duration, amplitude, oscillator, attack, decay)
        return self

    def write(self):
        pcm = array("h", (round(tanh(x) * 32767) for x in self.samples))
        if sys.byteorder != "little":
            pcm.byteswap()
        with wave.open(str(OUT / f"{self.name}.wav"), "wb") as output:
            output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            output.writeframes(pcm.tobytes())


Cue("light_swing", 0.16, 1).noise(0, 0.16, 0.51, 280, 4900, 0.022).tone(
    0.025, 0.10, 1180, 320, 0.10, 0.22).write()
Cue("heavy_windup", 0.20, 2).noise(0, 0.20, 0.36, 100, 1500, 0.065, 1.8).tone(
    0, 0.20, 102, 224, 0.24, 0.32, 0.044, 1.5).write()
Cue("heavy_swing", 0.26, 3).noise(0, 0.23, 0.64, 180, 5100, 0.031).tone(
    0.025, 0.22, 220, 66, 0.35, 0.29).tone(0.04, 0.16, 816, 164, 0.15, 0.23).write()
Cue("spell_burst", 0.28, 4).noise(0, 0.22, 0.48, 200, 4200).tone(
    0, 0.23, 192, 85, 0.36, 0.5).tone(0.016, 0.25, 520, 800, 0.14, 0.23).tone(
    0.024, 0.24, 660, 1016, 0.10, 0.13).write()
Cue("spell_blocked", 0.18, 5).noise(0.005, 0.16, 0.36, 800, 6800).tone(
    0, 0.15, 610, 186, 0.22, 0.38).write()
Cue("blink", 0.19, 6).noise(0, 0.18, 0.39, 330, 5100, 0.018).tone(
    0, 0.11, 330, 820, 0.24, 0.21).tone(0.064, 0.12, 1180, 275, 0.15, 0.35).write()
Cue("spotter", 0.19, 7).tone(0, 0.076, 787, 812, 0.20, 0.32).tone(
    0.078, 0.11, 1024, 960, 0.22, 0.32).write()
Cue("melee_windup", 0.24, 8).noise(0.01, 0.19, 0.41, 380, 2800, 0.052, 2.2).tone(
    0, 0.22, 148, 280, 0.24, 0.42, 0.029, 1.8).write()
Cue("melee_swing", 0.16, 9).noise(0, 0.16, 0.44, 150, 3300, 0.018).tone(
    0.018, 0.128, 270, 103, 0.18, 0.42).write()
Cue("marksman_windup", 0.30, 10).tone(0, 0.12, 680, 825, 0.17, 0.38).tone(
    0.109, 0.18, 980, 1480, 0.20, 0.35, 0.013, 1.8).write()
Cue("marksman_shot", 0.21, 11).noise(0, 0.095, 0.41, 230, 4500, 0.002).tone(
    0, 0.19, 840, 120, 0.33, 0.52).write()
Cue("bomber_fuse", 0.14, 12).tone(0, 0.078, 490, 492, 0.26, 0.42).tone(
    0.074, 0.064, 630, 640, 0.30, 0.42).write()
Cue("bomber_warning", 0.13, 13).tone(0, 0.050, 720, 720, 0.32, 0.5).tone(
    0.056, 0.073, 920, 810, 0.30, 0.45).write()
Cue("bomber_blast", 0.43, 14).noise(0, 0.42, 0.66, 65, 4100, 0.003, 4.2).tone(
    0, 0.33, 156, 38, 0.43, 0.40, 0.005, 4.1).tone(0.06, 0.31, 189, 49, 0.14).write()
Cue("enemy_hit", 0.16, 15).noise(0, 0.12, 0.51, 180, 2500, 0.002).tone(
    0, 0.15, 187, 62, 0.32, 0.56).write()
Cue("deflect", 0.19, 16).noise(0, 0.09, 0.39, 1500, 9000, 0.002).tone(
    0, 0.17, 1560, 961, 0.27, 0.28, 0.002, 4.3).tone(0.02, 0.16, 1992, 1194, 0.14).write()
Cue("shield_pickup", 0.32, 17).tone(0, 0.19, 523, 524, 0.18, 0.16).tone(
    0.055, 0.20, 659, 658, 0.20, 0.11).tone(0.11, 0.20, 784, 788, 0.22).write()
Cue("shield_absorb", 0.23, 18).noise(0, 0.12, 0.35, 480, 6000).tone(
    0, 0.22, 380, 255, 0.29, 0.14, 0.004, 3.8).tone(0.005, 0.18, 995, 662, 0.13).write()
Cue("shield_break", 0.30, 19).noise(0, 0.28, 0.69, 710, 9000, 0.002, 4.0).tone(
    0, 0.24, 830, 318, 0.26, 0.27).tone(0.07, 0.20, 1440, 680, 0.13, 0.22).write()
Cue("player_death", 0.44, 20).noise(0, 0.14, 0.62, 130, 3200, 0.002).tone(
    0, 0.37, 174, 58, 0.47, 0.37).tone(0.085, 0.32, 129, 79, 0.28, 0.27).write()
Cue("wave_clear", 0.49, 21).tone(0, 0.28, 392, 393, 0.19, 0.16).tone(
    0.075, 0.30, 494, 496, 0.18, 0.12).tone(0.18, 0.30, 587, 589, 0.20).write()
