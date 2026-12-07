"""Bundle NexusStella/src/*.lua (sorted by numeric prefix) into one self-contained
loadstring file. All modules share ONE chunk so cross-module upvalues behave
identically to a monolith while source stays modular and maintainable.
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "src"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent / "NexusStella.v4.lua"

HEADER = """--[[
    NEXUS STELLA v4.0 — Clean Core Rebuild
    ======================================
    Engine: JodLHarDxD/blox-fast-farm (build 2026-12-03.1, researched from
    decompiled Blox Fruits client v4623 + live probes), modularized and bound to
    Redz UI V5 (14 tabs) for Nexus Stella. All key/pack gates removed locally.

    Generated from NexusStella/src/*.lua by NexusStella/bundle_v4.py.
    Edit src/*.lua, not this generated file.
]]
"""

parts = [HEADER]
files = sorted(p for p in SRC.glob("*.lua") if not p.name.startswith("_"))
for f in files:
    parts.append(f"\n-- #################### MODULE: {f.name} ####################\n")
    parts.append(f.read_text().rstrip() + "\n")

OUT.write_text("".join(parts))
print(f"Bundled {len(files)} modules -> {OUT} ({OUT.stat().st_size:,} bytes)")
