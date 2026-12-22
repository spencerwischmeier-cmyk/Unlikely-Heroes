#!/usr/bin/env python3
"""pack515: leave files the game never loads out of the website's download (run on the COPY of godot/, see build.sh).

  python3 drop_unused.py <copy of godot/>

- OLD     models and pictures of earlier versions, kept in the repo for art/ and tools/ (the hero before the dome suit,
          Dodger's first shell, the first signs and test models). The names in LOADED_BY are the only scripts that may
          name them; if any other script does, that file stays in and a warning is printed, so putting one of them back
          in the game needs no change here.
- voice   Vesk's lines that the dome-suit hero has his own recording of: Snd.vpath always takes audio/voice_pilot first.
          The text (script.json), envelopes and lip sync are not touched.
The desktop game is not built with this: `--hero-vesk` still works there (scripts/hero_pick.gd falls back without the files).
"""
import os
import re
import sys

OLD = {
    "models/vesk": ["models/vesk.glb", "models/vesk_Image_0.jpg", "models/vesk_Image_1.png", "models/vesk_normal.png"],
    "models/vesk_cs_anims": ["models/vesk_cs_anims.glb"],
    "models/vesk_moves": ["models/vesk_moves.res"],
    "models/vesk_old": ["models/vesk_old.glb"],
    "dodger_body_old": ["models/chars/dodger_body_old.glb", "models/chars/dodger_body_old_0_Image_0.png",
                        "models/chars/dodger_body_old_1_Image_1.png", "models/chars/dodger_body_old_2_normal.png"],
    "models/hero": ["models/hero.glb"],
    "models/drone": ["models/drone.glb"],
    "junkyard/hull": ["models/junkyard/hull.glb", "models/junkyard/hull_tex_hull_0.png",
                      "models/junkyard/hull_tex_hull_1.png", "models/junkyard/hull_tex_hull_2.png"],
    "sign_dock": ["textures/sign_dock.png"],
    "sign_junk": ["textures/sign_junk.png"],
    "sign_gizmart": ["textures/sign_gizmart.png"],
    "sign_vault": ["textures/sign_vault.png"],
    "sign_crane": ["textures/sign_crane.png"],
}
LOADED_BY = {"hero_pick.gd"}


def code(root):
    """every script, scene and data file's text without comments: [(name, text)]"""
    out = []
    for d in ("scripts", "scenes", "shaders"):
        for at, _, names in os.walk(os.path.join(root, d)):
            for n in names:
                if n.endswith((".gd", ".tscn", ".tres", ".json", ".gdshader")):
                    t = open(os.path.join(at, n), encoding="utf-8", errors="ignore").read()
                    if n.endswith(".gd"):
                        t = "\n".join(re.sub(r"(^|\s)#.*", "", line) for line in t.split("\n"))
                    out.append((n, t))
    return out


def main(root):
    texts = code(root)
    gone, size = 0, 0

    def drop(rel):
        nonlocal gone, size
        p = os.path.join(root, rel)
        if os.path.exists(p):
            size += os.path.getsize(p)
            gone += 1
            os.remove(p)

    for name, files in OLD.items():
        used = re.compile(re.escape(name) + r"(?![A-Za-z0-9_])")
        by = sorted({n for n, t in texts if n not in LOADED_BY and used.search(t)})
        if by:
            print(f"[pack515] KEPT {name}: named in {', '.join(by)}")
            continue
        for rel in files:
            drop(rel)
    # a line is only replaced if nothing asks for the old recording by its full path
    # ("audio/voice/chief_%s_%d.ogg" keeps every chief_ line)
    everything = "\n".join(t for _, t in texts)
    direct = set(re.findall(r"audio/voice/([a-z0-9_]+)\.ogg", everything, re.I))
    built = tuple(set(re.findall(r"audio/voice/([a-z0-9_]+)%[sd]", everything, re.I)))
    pilot = os.path.join(root, "audio/voice_pilot")
    for n in sorted(os.listdir(pilot)):
        if n.endswith(".ogg") and n[:-4] not in direct and not n.startswith(built):
            drop(f"audio/voice/{n}")
    print(f"[pack515] left out {gone} files the game never loads, {size / 1e6:.1f} MB before compression")


if __name__ == "__main__":
    main(sys.argv[1])
