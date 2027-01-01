#!/usr/bin/python3
import json
import os
import sys
from pathlib import Path

for line in sys.stdin:
    request = json.loads(line)
    with Path(os.environ["OWN_CLIENT_LOG"]).open("a") as file:
        file.write(request["op"] + "\n")
