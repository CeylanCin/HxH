#!/usr/bin/env python3
"""Writes the uploaded asset ids of the configured creator (animation_config.json) into Config.Combat.Animations.Slots.

Each slot line `Name = { AnimationId = "", ...` gets (or keeps updated) an inline
`AnimationIds = { ["0.90"] = "rbxassetid://...", ... },` right after `AnimationId = "",`. The bucket key is the
rig scale formatted "%.2f", the same key CombatAnimations.luau builds at runtime. Nothing else in Config
changes. Re-run it after every upload; running it twice changes nothing.

    python tools/animation/write_ids_to_config.py            # write
    python tools/animation/write_ids_to_config.py --check    # report only, change nothing
"""

import argparse
import json
import re
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import export_rbxmx as exporter  # noqa: E402

HERE = Path(__file__).resolve().parent
CONFIG = HERE.parents[1] / "src" / "shared" / "Nen" / "Config.luau"

SLOT_LINE = re.compile(r'^(\t\t)(\w+) = \{ AnimationId = "[^"]*",( AnimationIds = \{[^\n]*?\},)?', re.M)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()

    manifest = exporter.manifest_path(exporter.load_tool_config())
    print(f"ids from {manifest.name}")
    entries = json.loads(manifest.read_text(encoding="utf-8"))["entries"]
    by_slot = {}
    for e in entries:
        by_slot.setdefault(e["slot"], {})[e["bucket"]] = e["assetId"]
    text = CONFIG.read_text(encoding="utf-8")
    slots_in_config = set()

    def replace(m):
        slots_in_config.add(m.group(2))
        ids = by_slot.get(m.group(2))
        if not ids:
            return m.group(1) + m.group(2) + ' = { AnimationId = "",'
        body = ", ".join(f'["{b}"] = "rbxassetid://{ids[b]}"' for b in sorted(ids, key=float))
        return f'{m.group(1)}{m.group(2)} = {{ AnimationId = "", AnimationIds = {{ {body} }},'

    new = SLOT_LINE.sub(replace, text)
    missing = sorted(set(by_slot) - slots_in_config)
    if missing:
        sys.exit(f"manifest slots not found in Config: {missing}")
    print(f"{len(slots_in_config)} slots in Config, {len(by_slot)} have ids "
          f"({sum(len(v) for v in by_slot.values())} ids)")
    if new == text:
        print("Config.luau already up to date")
    elif args.check:
        print("Config.luau would change (--check: not written)")
    else:
        CONFIG.write_text(new, encoding="utf-8", newline="")
        print("Config.luau updated")
    data = CONFIG.read_bytes()
    print(f"Config.luau length {len(data)} adler32 {zlib.adler32(data)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
