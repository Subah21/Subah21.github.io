# Step 2 of the FIR project where it turns the filter weights into whole numbers for the
# FPGA, and create a test signal plus the exact answers the hardware should give.
import numpy as np
from scipy import signal

fs = 1_000_000          # sample rate = 1 million samples per second
num_taps = 63           # number of weights (taps)
band = [100_000, 200_000]

# First, we design the weights, exactly like design_fir.py
weights = signal.firwin(num_taps, band, pass_zero=False, fs=fs)

# Second, we convert to Q1.15 whole numbers and then multiply by 2^15 = 32768 and round
SCALE = 2 ** 15
coefs = np.round(weights * SCALE).astype(np.int64)

def write_mem(filename, values):
    """Write 16-bit signed numbers as 4-digit hex, one per line, for $readmemh."""
    with open(filename, "w") as f:
        for v in values:
            f.write(f"{int(v) & 0xFFFF:04x}\n")

write_mem("fir_coefs.mem", coefs)

# Third, we test the signal: 150 kHz (inside the band) plus 400 kHz (outside it)
num_samples = 1000
t = np.arange(num_samples) / fs
x = 0.4 * np.sin(2 * np.pi * 150_000 * t) + 0.4 * np.sin(2 * np.pi * 400_000 * t)
x_int = np.round(x * SCALE).astype(np.int64)
write_mem("input.mem", x_int)

# This is the "Answer key" to confirm my verilog is correct. (do the exact integer math the Verilog will do)
y_int = []
for n in range(num_samples):
    acc = 0
    for k in range(num_taps):
        if n - k >= 0:
            acc += x_int[n - k] * coefs[k]
    y = (acc + 2 ** 14) >> 15                 # round, then scale back down
    y = max(-32768, min(32767, y))            # saturate to 16 bits
    y_int.append(y)
write_mem("expected.mem", y_int)

print("Wrote fir_coefs.mem, input.mem and expected.mem")
print("Largest coefficient:", coefs.max(), " smallest:", coefs.min())
