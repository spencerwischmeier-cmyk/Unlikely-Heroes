"""citlook495: bakes the citizens' extra outfits (godot/models/citizens/looks/cit_<species>_<n>.webp).

Each citizen has one 512 px color texture whose skin, coat, shirt and so on are clearly different colors. Every pixel
is assigned to the nearest region color, and the region is moved to the outfit's color in Lab, keeping the painted
folds, stitching and wear. Eyes, boots, straps and metal belong to regions that never change.

    python3 art/citizens/citlook495.py            (from the repo root; needs numpy and Pillow)

Outfit 0 is the original texture. After adding a file, run godot/tools/texcomp_imports.py for its import settings.
"""
import os
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
CIT = os.path.join(HERE, "..", "..", "godot", "models", "citizens")
M = np.array([[.4124, .3576, .1805], [.2126, .7152, .0722], [.0193, .1192, .9505]])
WHITE = np.array([.9505, 1, 1.089])


def to_lab(rgb):
    c = rgb / 255.0
    c = np.where(c > .04045, ((c + .055) / 1.055) ** 2.4, c / 12.92)
    x = c @ M.T / WHITE
    f = np.where(x > .008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def to_rgb(lab):
    fy = (lab[..., 0] + 16) / 116
    f = np.stack([fy + lab[..., 1] / 500, fy, fy - lab[..., 2] / 200], -1)
    x = np.where(f > .2069, f ** 3, (f - 16 / 116) / 7.787) * WHITE
    c = np.clip(x @ np.linalg.inv(M).T, 0, 1)
    return np.clip(np.where(c > .0031308, 1.055 * c ** (1 / 2.4) - .055, 12.92 * c) * 255, 0, 255)


# region -> [reference Lab, other Lab shades that also belong to it]; "keep*" regions are never recolored
REGIONS = {
    "frog": {
        "skin": [(50, -8, 28), (67, -7, 29), (41, -2, 22), (78, -8, 28)],
        "overalls": [(41, -2, -19), (31, 0, -18), (52, -3, -20), (42, 0, -9)],
        "cap": [(33, 45, 28), (25, 36, 22), (42, 46, 30)],
        "shirt": [(59, 28, 41), (54, 30, 42), (64, 25, 39), (72, 20, 34)],
        "keep": [(11, 10, 6), (25, 15, 18), (33, 14, 18), (92, 0, 8), (3, 0, 0), (42, 1, 1)],
    },
    "bird": {
        "skin": [(68, 14, -18), (72, 13, -15), (58, 10, -13), (80, 9, -11)],
        "coat": [(38, -13, -6), (32, -9, -3), (42, -14, -4), (53, -8, -5), (22, -7, -3)],
        "scarf": [(66, 12, 48), (72, 9, 46), (55, 12, 40)],
        "legs": [(46, 17, 13), (41, 15, 7), (36, 14, 9)],
        "keep": [(62, 32, 50), (44, -4, 17), (68, 6, 8), (31, -1, 2), (5, 0, 0), (88, 0, 3), (52, 8, 12)],
    },
    "mole": {
        "skin": [(31, 9, 14), (34, 11, 16), (27, 10, 14), (22, 8, 11)],
        "shirt": [(75, 4, 17), (65, 5, 19), (84, 3, 14)],
        "apron": [(53, 12, 48), (52, 10, 36), (62, 12, 52), (42, 11, 38)],
        "keep": [(50, 21, 20), (41, 16, 18), (61, 37, 26), (9, 1, 2), (18, 1, 2), (37, 2, 4), (49, 9, 17), (95, 0, 0)],
    },
    "goat": {
        "skin": [(79, 3, 9), (72, 5, 11), (86, 2, 7)],
        "leaf": [(50, -19, 5), (57, -15, 8), (44, -23, 2), (36, -20, 2), (64, -12, 9)],
        "flower": [(64, 42, 26), (58, 44, 28), (70, 34, 24)],
        "shorts": [(49, 2, 21), (40, 2, 19), (57, 2, 21)],
        "keep": [(46, 3, 10), (27, 11, 14), (67, 24, 21), (9, 0, 1), (60, 2, 12), (71, 13, 16), (56, 0, 3),
                 (30, 2, 6), (93, 0, 0), (75, 5, 60), (25, 35, 20)],
    },
}

# outfit -> region -> (target Lab, contrast): the region's own shading is kept, times the contrast
LOOKS = {
    "frog": [
        {"skin": (52, -20, 8), "overalls": (56, 10, 46), "cap": (27, 4, -26), "shirt": (76, 2, 16)},
        {"skin": (60, 4, 44), "overalls": (29, 0, -3), "cap": (48, -24, -8), "shirt": (45, 44, 28)},
        {"skin": (43, 11, 24), "overalls": (38, -20, 14), "cap": (60, 34, 52), "shirt": (68, -6, -16)},
        {"skin": (55, -26, 34), "overalls": (30, 30, 10), "cap": (80, 1, 15), "shirt": (40, 2, -26)},
        {"skin": (50, -6, -12), "overalls": (58, 4, 24), "cap": (40, -26, 18), "shirt": (64, 30, 10)},
    ],
    "bird": [
        {"skin": (80, 0, 5), "coat": (30, 32, 12), "scarf": (66, -8, -20), "legs": (55, 8, 34)},
        {"skin": (55, 30, 38), "coat": (27, 3, -24), "scarf": (82, 1, 14), "legs": (42, 8, 14)},
        {"skin": (66, -10, -24), "coat": (56, 11, 30), "scarf": (42, 46, 28), "legs": (50, 12, 20)},
        {"skin": (30, 2, -6), "coat": (47, -7, 28), "scarf": (62, 36, 50), "legs": (48, 14, 26)},
        {"skin": (73, 24, 6), "coat": (34, 18, -20), "scarf": (62, -24, 2), "legs": (52, 20, 14)},
    ],
    "mole": [
        {"skin": (45, 0, -3), "shirt": (68, -7, -20), "apron": (40, 42, 26)},
        {"skin": (20, 3, 4), "shirt": (76, -17, 11), "apron": (38, -1, -22)},
        {"skin": (52, 9, 26), "shirt": (47, 24, -8), "apron": (42, -20, 18)},
        {"skin": (62, 5, 22), "shirt": (36, 1, -20), "apron": (56, 34, 46)},
        {"skin": (36, 17, 22), "shirt": (68, 27, 18), "apron": (34, 1, -2)},
    ],
    "goat": [
        {"skin": (52, 3, 8), "leaf": (31, 2, -25), "flower": (76, 6, 50), "shorts": (36, 0, -14)},
        {"skin": (32, 2, 4), "leaf": (40, 44, 26), "flower": (84, 2, 14), "shorts": (68, 5, 20)},
        {"skin": (66, 9, 27), "leaf": (38, 20, -24), "flower": (78, 4, 44), "shorts": (30, 2, 4)},
        {"skin": (84, 1, 5), "leaf": (72, 8, 48), "flower": (42, 0, -32), "shorts": (44, -3, -20)},
        {"skin": (43, 12, 20), "leaf": (64, -10, -20), "flower": (90, 0, 5), "shorts": (42, -10, 18)},
    ],
}
# the original paint is a little worn and dusty; the outfit colors are pulled in to match it
CHROMA = .84
# lightness counts a little less than hue when a pixel looks for its region
SCALE = np.array([.75, 1.0, 1.0])


def blur(a, r):
    return np.asarray(Image.fromarray(np.uint8(np.clip(a, 0, 1) * 255)).filter(ImageFilter.GaussianBlur(r)), float) / 255


def masks(sp, lab):
    names, protos = [], []
    for reg, ps in REGIONS[sp].items():
        for p in ps:
            names.append(reg); protos.append(p)
    d = np.stack([(((lab - np.array(p)) * SCALE) ** 2).sum(-1) for p in protos], -1)
    out, regs = {}, [r for r in REGIONS[sp]]
    # soft membership, so a painted edge between two regions blends instead of leaving a fringe of the old color
    best = np.stack([np.min(d[..., [i for i, n in enumerate(names) if n == r]], -1) for r in regs], -1)
    w = np.exp(-(best - best.min(-1, keepdims=True)) / 90.0)
    w /= w.sum(-1, keepdims=True)
    for i, r in enumerate(regs):
        out[r] = w[..., i]
    if sp == "goat":
        # the flowers are the coral of the goat's own ears and cheeks: only coral with leaf green round it is shirt
        near = blur(out["leaf"], 7)
        out["flower"] = out["flower"] * np.clip((near - .10) / .10, 0, 1)
    return out


def bake(sp):
    im = Image.open(os.path.join(CIT, "cit_%s_0_Image_0.png" % sp)).convert("RGB")
    lab = to_lab(np.asarray(im, float))
    ms = masks(sp, lab)
    os.makedirs(os.path.join(CIT, "looks"), exist_ok=True)
    for i, look in enumerate(LOOKS[sp]):
        out = lab.copy()
        for reg, tgt in look.items():
            ref = np.array(REGIONS[sp][reg][0], float)
            tgt = np.array(tgt, float) * [1, CHROMA, CHROMA]
            k = np.array([np.clip(tgt[0] / ref[0], .6, 1.15), .6, .6])   # dark cloth gets softer folds, light a little more
            out += ms[reg][..., None] * (tgt + (lab - ref) * k - lab)
        out[..., 0] = np.clip(out[..., 0], 2, 96)
        Image.fromarray(np.uint8(np.round(to_rgb(out)))).save(
            os.path.join(CIT, "looks", "cit_%s_%d.webp" % (sp, i + 1)), quality=93, method=6)


if __name__ == "__main__":
    for s in REGIONS:
        bake(s)
