# live_plot.py: shows the FPGA filter's input and output live on your PC.
# 1. pip install pyserial numpy matplotlib
# 2. Set PORT below to your board's COM port (Device Manager > Ports)
# 3. python live_plot.py     (close the window to stop)
import numpy as np
import serial
import matplotlib.pyplot as plt

PORT = "COM4"          # <-- change this to your port
BAUD = 115200          # must match CLKS_PER_BIT in fpga_top.v (868 = 115200)
N = 1024               # samples per frame (CAPTURE_LEN in fpga_top.v)
FS = 1_000_000         # sample rate
HEADER = b"\xA5\x5A"   # every frame starts with these two bytes


def find_header(stream):
    """Read bytes until the A5 5A frame header has just gone past."""
    prev = b""
    while True:
        b = stream.read(1)
        if not b:
            return False             # nothing arriving
        if prev + b == HEADER:
            return True
        prev = b


def frames(stream):
    """Yield (input, output) arrays, one per frame, as numbers between -1 and 1.
    A frame is only accepted if the NEXT frame's header follows it exactly,
    which guarantees we didn't start reading in the middle of a frame."""
    if not find_header(stream):
        return
    while True:
        payload = stream.read(4 * N)
        nxt = stream.read(2)
        if len(payload) == 4 * N and nxt == HEADER:
            pairs = np.frombuffer(payload, dtype=">i2").reshape(N, 2)   # big-endian 16-bit signed
            yield pairs[:, 0] / 32768, pairs[:, 1] / 32768
        elif not find_header(stream):
            return


def spectrum_db(sig):
    win = np.hanning(len(sig))
    mag = np.abs(np.fft.rfft(sig * win)) / (np.sum(win) / 2)
    return np.fft.rfftfreq(len(sig), 1 / FS) / 1000, 20 * np.log10(mag + 1e-9)


def main():
    ser = serial.Serial(PORT, BAUD, timeout=3)
    ser.reset_input_buffer()

    plt.ion()
    fig, (top, bottom) = plt.subplots(2, 1, figsize=(10, 7))
    n = np.arange(200)
    x_line, = top.plot(n, np.zeros(200), label="input from the tone generators")
    y_line, = top.plot(n, np.zeros(200), label="FIR output (from the FPGA)")
    top.set_ylim(-1, 1); top.set_xlabel("Sample"); top.set_ylabel("Amplitude")
    top.set_title("Live from the Nexys A7"); top.legend(loc="upper right"); top.grid(True)

    f, _ = spectrum_db(np.zeros(N))
    X_line, = bottom.plot(f, np.full(len(f), -120.0), label="input")
    Y_line, = bottom.plot(f, np.full(len(f), -120.0), label="FIR output")
    bottom.axvspan(100, 200, alpha=0.15)
    bottom.set_ylim(-120, 5); bottom.set_xlabel("Frequency (kHz)"); bottom.set_ylabel("Level (dB)")
    bottom.legend(loc="upper right"); bottom.grid(True)
    fig.tight_layout()

    for x, y in frames(ser):
        if not plt.fignum_exists(fig.number):
            break
        x_line.set_ydata(x[:200]); y_line.set_ydata(y[:200])
        X_line.set_ydata(spectrum_db(x)[1]); Y_line.set_ydata(spectrum_db(y)[1])
        fig.canvas.draw_idle()
        plt.pause(0.001)
    else:
        print("No data arriving. Check the COM port, that the board is programmed, and the baud rate.")
    ser.close()


if __name__ == "__main__":
    main()
