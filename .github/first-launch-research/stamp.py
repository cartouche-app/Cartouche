"""Research only (README.md): what comes in goes out, and in the file named,
each line after the time it came.

    COMMAND | python3 -u stamp.py FILE
"""

import sys
import time

with open(sys.argv[1], "a", encoding="utf-8", errors="replace") as kept:
    for line in sys.stdin.buffer:
        text = line.decode("utf-8", "replace")
        kept.write(f"{time.time():.1f} {text}")
        kept.flush()
        sys.stdout.write(text)
        sys.stdout.flush()
