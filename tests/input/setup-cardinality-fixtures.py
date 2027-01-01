#!/usr/bin/env python3
"""Generate 60 deterministic synthetic SVGs for isolated cardinality testing."""
from pathlib import Path
import sys
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for n in range(60):
    color = f'#{(0x1f1234 + n * 0xefb77) % 0xffffff:06x}'
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="640" height="360">'
           f'<rect width="640" height="360" fill="{color}"/>'
           '<circle cx="320" cy="180" r="100" fill="#000000" opacity="0.35"/>'
           f'<text x="320" y="203" font-size="72" text-anchor="middle" fill="#ffffff">{n}</text></svg>')
    (out / f'{n}.svg').write_text(svg)
