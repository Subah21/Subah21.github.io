# Step 4: compare the filter's input and output.
# Put output.txt (written by the Vivado simulation) next to this script first.
import numpy as np
import matplotlib.pyplot as plt

fs = 1_000_000
SCALE = 2 ** 15

def read_mem(filename):
    """Read 4-digit hex lines back into signed numbers."""
    vals = [int(line, 16) for line in open(filename) if line.strip()]
    return np.array([v - 65536 if v >= 32768 else v for v in vals]) / SCALE

x = read_mem("input.mem")
y = np.loadtxt("output.txt") / SCALE

def spectrum_db(sig):
    """Frequency content of a signal, in dB, using an FFT."""
    win = np.hanning(len(sig))
    mag = np.abs(np.fft.rfft(sig * win)) / (np.sum(win) / 2)
    return np.fft.rfftfreq(len(sig), 1 / fs), 20 * np.log10(mag + 1e-12)

f, X = spectrum_db(x)
_, Y = spectrum_db(y)

fig, (top, bottom) = plt.subplots(2, 1, figsize=(10, 7))
n = np.arange(200)
top.plot(n, x[:200], label="input: 150 kHz + 400 kHz")
top.plot(n, y[:200], label="FPGA filter output")
top.set_xlabel("Sample number")
top.set_ylabel("Amplitude")
top.set_title("Time domain: the fast 400 kHz wiggle is removed")
top.legend(loc="upper right")
top.grid(True)

bottom.plot(f / 1000, X, label="input")
bottom.plot(f / 1000, Y, label="FPGA filter output")
bottom.axvspan(100, 200, alpha=0.15)
bottom.set_xlabel("Frequency (kHz)")
bottom.set_ylabel("Level (dB)")
bottom.set_ylim(-120, 5)
bottom.set_title("Frequency domain: 150 kHz kept, 400 kHz removed")
bottom.legend(loc="upper right")
bottom.grid(True)

plt.tight_layout()
plt.savefig("fir_sim_result.png", dpi=150)
plt.show()
