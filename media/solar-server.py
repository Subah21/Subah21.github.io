"""
server.py — Solar Car Ground Station Flask Server
Reads telemetry packets from the RFD900X radio modem via serial port,
parses them, streams live data to the browser dashboard via SSE, and
logs every packet to a CSV file for post-race analysis.

Run with:
    python server.py

Then open your browser to:
    http://localhost:5000

NOTE ON UNITS:
  The ESP32/VCU sends speed in km/h over the wire. This server converts
  it to MPH for display. The conversion happens in one place (KMH_TO_MPH)
  so if your CAN data is already in MPH, just set KMH_TO_MPH = 1.0 below.
"""

import threading
import struct
import time
import json
import csv
import os
import logging
from datetime import datetime
from collections import deque
from flask import Flask, render_template, Response, jsonify

try:
    import serial
    import serial.tools.list_ports
    SERIAL_AVAILABLE = True
except ImportError:
    SERIAL_AVAILABLE = False
    print("[WARN] pyserial not installed. Running in DEMO mode with fake data.")



# Your RFD900X serial port.
# Windows:   'COM6'  (check Device Manager)
# Mac:       '/dev/tty.usbserial-XXXXXX'
# Linux:     '/dev/ttyUSB0'
RFD_PORT = 'COM6'
RFD_BAUD = 57600

# Unit conversion. The car sends km/h; we display MPH.
# If your CAN data is ALREADY in mph, set this to 1.0
KMH_TO_MPH = 0.621371

# Log every packet to CSV for post-race analysis. Set False to disable.
ENABLE_LOGGING = True
LOG_DIR = 'logs'

# Packet format — MUST match the ESP32 and the Pi relay.py.
# >  big-endian
# H  magic number   (2 bytes)  — 0xA55A
# I  sequence       (4 bytes)  — packet counter
# f  battery_v      (4 bytes)  — volts
# f  battery_a      (4 bytes)  — amps
# f  rpm            (4 bytes)  — motor RPM
# f  temperature    (4 bytes)  — celsius
# f  speed          (4 bytes)  — km/h (converted to mph for display)
# H  fault_code     (2 bytes)  — 0 = no fault
# H  checksum       (2 bytes)
PACKET_FORMAT = '>HIfffffHH'
PACKET_SIZE   = struct.calcsize(PACKET_FORMAT)
MAGIC         = 0xA55A

# Alert thresholds — in DISPLAY units (speed is in MPH here).
# Edit these to match your car's real safe operating ranges.
THRESHOLDS = {
    'battery_v':   {'min': 30.0,  'max': 90.0,  'unit': 'V'},
    'battery_a':   {'min': -10.0, 'max': 60.0,  'unit': 'A'},
    'rpm':         {'min': 0.0,   'max': 5000.0,'unit': 'RPM'},
    'temperature': {'min': -10.0, 'max': 60.0,  'unit': '\u00b0C'},
    'speed':       {'min': 0.0,   'max': 80.0,  'unit': 'mph'},
}

# Fault code lookup — add your VCU's actual fault codes here
FAULT_CODES = {
    0x0000: 'OK',
    0x0001: 'Battery overvoltage',
    0x0002: 'Battery undervoltage',
    0x0004: 'Motor overtemp',
    0x0008: 'Battery overtemp',
    0x0010: 'Motor overcurrent',
    0x0020: 'Communication loss',
    0x0040: 'BMS fault',
}


latest = {
    'battery_v':   0.0,
    'battery_a':   0.0,
    'rpm':         0.0,
    'temperature': 0.0,
    'speed':       0.0,      # stored in MPH for display
    'power_kw':    0.0,
    'fault_code':  0,
    'fault_text':  'OK',
    'seq':         0,
    'packets_received': 0,
    'packets_lost':     0,
    'link_quality':     100.0,
    'last_packet_time': None,
    'max_speed':   0.0,      # session peak (mph)
    'max_temp':    0.0,      # session peak (C)
    'alerts':      [],
    'connected':   False,
}

history = {
    'battery_v':   deque(maxlen=60),
    'battery_a':   deque(maxlen=60),
    'rpm':         deque(maxlen=60),
    'temperature': deque(maxlen=60),
    'speed':       deque(maxlen=60),
}

data_lock = threading.Lock()
subscribers = []
subscribers_lock = threading.Lock()

# CSV logging handle
_csv_file = None
_csv_writer = None


def init_logging():
    global _csv_file, _csv_writer
    if not ENABLE_LOGGING:
        return
    try:
        os.makedirs(LOG_DIR, exist_ok=True)
        stamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        path = os.path.join(LOG_DIR, f'telemetry_{stamp}.csv')
        _csv_file = open(path, 'w', newline='')
        _csv_writer = csv.writer(_csv_file)
        _csv_writer.writerow([
            'timestamp', 'seq', 'battery_v', 'battery_a', 'rpm',
            'temperature_c', 'speed_mph', 'power_kw', 'fault_code'
        ])
        _csv_file.flush()
        print(f"[LOG] Logging telemetry to {path}")
    except Exception as e:
        print(f"[LOG] Could not start logging: {e}")


def log_row(seq, bv, ba, rpm, temp, speed_mph, power_kw, fault):
    if _csv_writer is None:
        return
    try:
        _csv_writer.writerow([
            datetime.now().isoformat(timespec='milliseconds'),
            seq, f'{bv:.2f}', f'{ba:.2f}', f'{rpm:.0f}',
            f'{temp:.1f}', f'{speed_mph:.1f}', f'{power_kw:.3f}', fault
        ])
        _csv_file.flush()
    except Exception:
        pass


def check_alerts(data):
    """Return a list of alert strings for any values outside safe range."""
    alerts = []
    for field, limits in THRESHOLDS.items():
        val = data.get(field, 0)
        if val < limits['min']:
            alerts.append(f"{field.replace('_',' ').title()} LOW: {val:.1f}{limits['unit']}")
        elif val > limits['max']:
            alerts.append(f"{field.replace('_',' ').title()} HIGH: {val:.1f}{limits['unit']}")
    return alerts


def decode_fault(code):
    """Return a human-readable fault string."""
    if code == 0:
        return 'OK'
    messages = []
    for bit, text in FAULT_CODES.items():
        if bit != 0 and (code & bit):
            messages.append(text)
    return ' | '.join(messages) if messages else f'Unknown fault: 0x{code:04X}'


def verify_checksum(raw_bytes):
    """Simple sum checksum — must match how the ESP32 builds the packet."""
    calculated = sum(raw_bytes[:-2]) & 0xFFFF
    received   = struct.unpack('>H', raw_bytes[-2:])[0]
    return calculated == received


def broadcast(data_dict):
    """Push a JSON update to every connected browser."""
    message = f"data: {json.dumps(data_dict)}\n\n"
    with subscribers_lock:
        dead = []
        for q in subscribers:
            try:
                q.append(message)
            except Exception:
                dead.append(q)
        for q in dead:
            subscribers.remove(q)


def snapshot_with_history():
    snap = dict(latest)
    snap['history'] = {k: list(v) for k, v in history.items()}
    return snap


def serial_reader():
    global latest

    if not SERIAL_AVAILABLE:
        _demo_mode()
        return

    while True:
        try:
            print(f"[SERIAL] Connecting to {RFD_PORT} at {RFD_BAUD} baud...")
            ser = serial.Serial(RFD_PORT, baudrate=RFD_BAUD, timeout=1)
            print("[SERIAL] Connected.")

            with data_lock:
                latest['connected'] = True

            buffer = b''
            last_seq = None

            while True:
                waiting = ser.in_waiting
                if waiting > 0:
                    buffer += ser.read(waiting)

                while len(buffer) >= PACKET_SIZE:
                    magic = struct.unpack('>H', buffer[:2])[0]
                    if magic != MAGIC:
                        buffer = buffer[1:]
                        continue

                    raw = buffer[:PACKET_SIZE]
                    buffer = buffer[PACKET_SIZE:]

                    if not verify_checksum(raw):
                        print("[WARN] Checksum failed — packet discarded")
                        continue

                    try:
                        _, seq, batt_v, batt_a, rpm, temp, speed_kmh, fault, _ = \
                            struct.unpack(PACKET_FORMAT, raw)
                    except struct.error as e:
                        print(f"[ERROR] Unpack failed: {e}")
                        continue

                    # Convert speed to MPH for display
                    speed_mph = speed_kmh * KMH_TO_MPH
                    power_kw  = (batt_v * batt_a) / 1000.0

                    lost = 0
                    if last_seq is not None and seq > last_seq + 1:
                        lost = seq - (last_seq + 1)
                    last_seq = seq

                    with data_lock:
                        latest['battery_v']        = round(batt_v, 2)
                        latest['battery_a']        = round(batt_a, 2)
                        latest['rpm']              = round(rpm, 0)
                        latest['temperature']      = round(temp, 1)
                        latest['speed']            = round(speed_mph, 1)
                        latest['power_kw']         = round(power_kw, 2)
                        latest['fault_code']       = fault
                        latest['fault_text']       = decode_fault(fault)
                        latest['seq']              = seq
                        latest['packets_received'] += 1
                        latest['packets_lost']     += lost
                        total = latest['packets_received'] + latest['packets_lost']
                        latest['link_quality']     = round(
                            (latest['packets_received'] / total) * 100, 1
                        ) if total > 0 else 100.0
                        latest['last_packet_time'] = time.time()
                        latest['max_speed']        = round(max(latest['max_speed'], speed_mph), 1)
                        latest['max_temp']         = round(max(latest['max_temp'], temp), 1)
                        latest['alerts']           = check_alerts(latest)
                        latest['connected']        = True

                        history['battery_v'].append(round(batt_v, 2))
                        history['battery_a'].append(round(batt_a, 2))
                        history['rpm'].append(round(rpm, 0))
                        history['temperature'].append(round(temp, 1))
                        history['speed'].append(round(speed_mph, 1))

                        snapshot = snapshot_with_history()

                    log_row(seq, batt_v, batt_a, rpm, temp, speed_mph, power_kw, fault)
                    broadcast(snapshot)

                time.sleep(0.01)

        except Exception as e:
            print(f"[SERIAL] Error: {e} — retrying in 3 seconds...")
            with data_lock:
                latest['connected'] = False
            broadcast({'connected': False, 'alerts': ['Radio link disconnected']})
            time.sleep(3)


def _demo_mode():
    """Generate fake data for testing the dashboard without hardware."""
    import math
    print("[DEMO] Running with simulated data. No hardware required.")
    t = 0
    seq = 0
    while True:
        t += 0.1
        seq += 1
        speed_kmh = 60.0 + 20 * math.sin(t * 0.4)
        speed_mph = speed_kmh * KMH_TO_MPH
        bv = 48.0 + 5 * math.sin(t * 0.3)
        ba = 20.0 + 10 * math.sin(t * 0.7)
        rpm = 2500 + 800 * math.sin(t * 0.5)
        temp = 35.0 + 5 * math.sin(t * 0.2)
        power_kw = (bv * ba) / 1000.0

        with data_lock:
            latest['battery_v']        = round(bv, 2)
            latest['battery_a']        = round(ba, 2)
            latest['rpm']              = round(rpm, 0)
            latest['temperature']      = round(temp, 1)
            latest['speed']            = round(speed_mph, 1)
            latest['power_kw']         = round(power_kw, 2)
            latest['fault_code']       = 0
            latest['fault_text']       = 'OK'
            latest['seq']              = seq
            latest['packets_received'] += 1
            latest['link_quality']     = 98.5
            latest['last_packet_time'] = time.time()
            latest['max_speed']        = round(max(latest['max_speed'], speed_mph), 1)
            latest['max_temp']         = round(max(latest['max_temp'], temp), 1)
            latest['alerts']           = check_alerts(latest)
            latest['connected']        = True

            history['battery_v'].append(round(bv, 2))
            history['battery_a'].append(round(ba, 2))
            history['rpm'].append(round(rpm, 0))
            history['temperature'].append(round(temp, 1))
            history['speed'].append(round(speed_mph, 1))

            snapshot = snapshot_with_history()

        log_row(seq, bv, ba, rpm, temp, speed_mph, power_kw, 0)
        broadcast(snapshot)
        time.sleep(0.5)

# FLASK APP

app = Flask(__name__)
log = logging.getLogger('werkzeug')
log.setLevel(logging.ERROR)


@app.route('/')
def index():
    return render_template('dashboard.html')


@app.route('/stream')
def stream():
    q = deque(maxlen=10)
    with subscribers_lock:
        subscribers.append(q)

    def event_stream():
        with data_lock:
            snapshot = snapshot_with_history()
        yield f"data: {json.dumps(snapshot)}\n\n"
        while True:
            if q:
                yield q.popleft()
            else:
                yield ": heartbeat\n\n"
                time.sleep(0.1)

    return Response(event_stream(), mimetype='text/event-stream')


@app.route('/api/data')
def api_data():
    with data_lock:
        return jsonify(snapshot_with_history())



# ENTRY POINT

if __name__ == '__main__':
    init_logging()
    t = threading.Thread(target=serial_reader, daemon=True)
    t.start()

    print("=" * 50)
    print("  Solar Car Ground Station")
    print("  Open your browser to: http://localhost:5000")
    print("=" * 50)

    app.run(host='0.0.0.0', port=5000, debug=False, threaded=True)