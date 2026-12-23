import json
import re
import subprocess
import sys

data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))


def natural(name):
    return tuple((0, int(p)) if p.isdigit() else (1, p) for p in re.split(r"(\d+)", name))


runtimes = []
for runtime, devices in data["devices"].items():
    phones = [d for d in devices if d.get("isAvailable") and "iPhone" in d["name"]]
    if "SimRuntime.iOS-" in runtime and phones:
        runtimes.append((tuple(int(x) for x in re.findall(r"\d+", runtime)), phones))
if not runtimes:
    sys.exit("no iPhone simulator")
phones = max(runtimes, key=lambda r: r[0])[1]
large = [d for d in phones if "Pro Max" in d["name"]] or phones
print(max(large, key=lambda d: natural(d["name"]))["udid"])
