#!/usr/bin/env python3
"""g1035: the paint pictures of the rust-orange night shift (enemy_hornet.gd / enemy_roller.gd apply_variant), for the faint glow that
keeps their colour in shade (scripts/level/g1035/g1035.gd). The material's own tint does not reach the glow slot, so it is baked in.
  python3 art/enemies/g1035.py      (needs pillow, numpy; under a second a picture)"""
import os
import numpy as np
from PIL import Image
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/models")
TINT = np.array([1.05, 0.74, 0.6])      # apply_variant's colour


def lin(c): return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def enc(c): return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)


for k in ("hornet", "roller"):
    a = np.asarray(Image.open(f"{G}/{k}_0_Image_0.png").convert("RGB").resize((512, 512), Image.LANCZOS), dtype=np.float32) / 255
    out = enc(np.clip(lin(a) * lin(TINT), 0, 1))
    Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(f"{G}/citizens/looks/g1035_{k}.webp", quality=92, method=6)
