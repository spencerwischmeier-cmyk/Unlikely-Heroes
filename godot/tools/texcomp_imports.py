#!/usr/bin/env python3
"""texcomp: switch every texture .import to VRAM compressed (BC7 on PC, high quality). Normal maps (name has 'normal') get
compress/normal_map=1. `--hero-mips` also turns mipmaps on for the hero_dome maps (separate third variant). Run from godot/."""
import re, sys, pathlib
hero = "--hero-mips" in sys.argv
n = 0
for p in pathlib.Path(".").rglob("*.import"):
    if ".godot" in p.parts: continue
    s = p.read_text()
    if 'importer="texture"' not in s: continue
    name = p.name.lower()
    if "--hero-mips" in sys.argv:
        if name.startswith("hero_dome_"):
            s = s.replace("mipmaps/generate=false", "mipmaps/generate=true"); p.write_text(s); n += 1
        continue
    s = s.replace("compress/mode=0", "compress/mode=2").replace("compress/high_quality=false", "compress/high_quality=true")
    if "normal" in name: s = s.replace("compress/normal_map=0", "compress/normal_map=1")
    p.write_text(s); n += 1
print("edited", n)
