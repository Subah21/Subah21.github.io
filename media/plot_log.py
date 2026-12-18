import csv
from datetime import datetime
import math
import matplotlib.pyplot as plt

LOG = "logs/telemetry_20261105_181504.csv"

rows = list(csv.DictReader(open(LOG)))
print(len(rows), "packets")
print(rows[0])

t0 = datetime.fromisoformat(rows[0]["timestamp"])
minutes = [(datetime.fromisoformat(r["timestamp"]) - t0).total_seconds() / 60 for r in rows]
print(minutes[0], minutes[-1])

speed = [float(r["speed_mph"]) for r in rows]
print(max(speed))

voltage = [float(r["battery_v"]) for r in rows]

print(min(voltage), max(voltage))

speed = [s if s < 200 else math.nan for s in speed]

fig, (top, bottom) = plt.subplots(2, 1, figsize=(10, 6), sharex=True)

top.plot(minutes, speed)
top.set_ylabel("Speed (mph)")
top.set_title("Telemetry received at ground station (bench test, Nov 5)")
top.grid(True)

bottom.plot(minutes, voltage, color="C1")
bottom.set_ylabel("Battery voltage (V)")
bottom.set_xlabel("Time (min)")
bottom.grid(True)

fig.tight_layout()
fig.savefig("solar-telemetry-log.png", dpi=130)
plt.show()