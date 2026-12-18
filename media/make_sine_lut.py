# Makes sine_lut.mem: one full sine wave, 1024 points, for the tone generators.
# Amplitude 0.4 (in Q1.15) so two tones added together still fit in 16 bits.
import numpy as np

LUT_SIZE = 1024
AMPLITUDE = 0.4
SCALE = 2 ** 15

n = np.arange(LUT_SIZE)
lut = np.round(AMPLITUDE * SCALE * np.sin(2 * np.pi * n / LUT_SIZE)).astype(int)

with open("sine_lut.mem", "w") as f:
    for v in lut:
        f.write(f"{int(v) & 0xFFFF:04x}\n")

# Phase steps for the tone generators: frequency / sample_rate * 2^32
fs = 1_000_000
for freq in (150_000, 400_000):
    print(f"{freq // 1000} kHz phase step = {round(freq / fs * 2**32)}")
