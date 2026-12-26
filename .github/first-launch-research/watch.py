"""Research only (README.md): what each of the Mac's processes took of its
processors, every five seconds, one line of JSON each time, until stopped.

    python3 watch.py OUT.jsonl
"""

import json
import os
import subprocess
import sys
import time

last = {}
with open(sys.argv[1], "w", encoding="utf-8") as out:
    while True:
        began = time.time()
        listed = subprocess.run(["ps", "-Axo", "pid=,ppid=,time=,rss=,comm="], capture_output=True, text=True,
                                errors="replace").stdout
        now, seen, took = time.time(), {}, []
        for line in listed.splitlines():
            fields = line.split(None, 4)
            if len(fields) < 5:
                continue
            seconds = 0.0
            for part in fields[2].split(":"):
                seconds = seconds * 60 + float(part)
            seen[fields[0]] = seconds
            more = seconds - last.get(fields[0], 0)
            if more >= 0.05:
                took.append([int(fields[0]), int(fields[1]), round(more, 2), int(fields[3]) // 1024, fields[4][-110:]])
        last = seen
        free = subprocess.run(["sysctl", "-n", "kern.memorystatus_level"], capture_output=True, text=True).stdout.strip()
        out.write(json.dumps({"t": round(now, 1), "load": round(os.getloadavg()[0], 1), "free": free,
                              "processes": len(seen), "took": took}) + "\n")
        out.flush()
        time.sleep(max(0.5, 5 - (time.time() - began)))
