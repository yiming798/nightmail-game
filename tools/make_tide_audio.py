"""Synthesize the coastal ambience and the station's three-note signature offline."""
from array import array
from pathlib import Path
import math
import random
import wave

ROOT = Path(__file__).resolve().parents[1] / 'godot' / 'sound'
RATE = 22050
TAU = math.tau

def write(name, samples):
    with wave.open(str(ROOT / (name + '.wav')), 'wb') as wavefile:
        wavefile.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        wavefile.writeframes(array('h', (int(max(-1, min(1, s)) * 32760) for s in samples)).tobytes())

def ocean(seconds=24):
    rng = random.Random(3071)
    low = mid = 0
    for j in range(int(seconds * RATE)):
        t = j / RATE
        n = rng.uniform(-1, 1)
        low += .008 * (n - low)
        mid += .13 * (n - mid)
        swell = (.5 + .5 * math.cos(TAU * t / 8)) ** 2
        edge = min(1, t * 3, (seconds - t) * 3)
        yield edge * ((1.3 + swell * 1.7) * low + (.07 + swell * .3) * mid)

def melody(name, notes, duration, decay=2.8):
    def render():
        for j in range(int(duration * RATE)):
            t = j / RATE
            sample = 0
            for start, pitch, strength in notes:
                age = t - start
                if age < 0 or age > 4: continue
                phase = TAU * 440 * 2 ** ((pitch - 69) / 12) * age
                tone = math.sin(phase) + .27 * math.sin(phase * 2.003) * math.exp(-age * 4) + .09 * math.sin(phase * 3.99)
                sample += tone * strength * min(1, age * 80) * math.exp(-decay * age)
            yield sample * min(1, (duration-t)*4)
    write(name, render())

write('tideline', ocean())
melody('station', [(0,62,.3),(.23,69,.24),(.62,66,.27)],2.7)
melody('stamp', [(0,67,.22),(.1,74,.18)],1.15,5)
melody('letter', [(0,62,.28),(.34,69,.24),(.63,71,.18),(1.1,74,.22)],3.3)
melody('wood', [(0,40,.4),(.105,43,.25)],.55,17)
melody('water', [(0,76,.15),(.15,78,.18),(.28,74,.13)],1.25,6)
melody('step', [(0,35,.26)],.095,38)
