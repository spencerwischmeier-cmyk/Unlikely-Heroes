"""crisp139: PC texture import settings (run from godot/: python3 tools/crisp139_imports.py [--revert]).

Every 3D texture was imported lossless with NO mipmaps (Godot only flips that after the editor sees the texture used in 3D, which
a headless import never does), so everything textured shimmered and crawled with distance. This turns mipmaps on for the 3D
textures: models/ (except Vesk), textures/*.png (the tileable sets mats.gd uses) and ground decals. The phone/web build is not
affected: web/build.sh copies the project without *.import and sets its own (VRAM-compressed, mipmapped) settings.
Left alone: textures/signs, sign_*.png, story30 notices, yard banners/posters (signs), ground albedo/normal layers (ground.gd
builds its own mipmapped array), Vesk.
"""
import os, re, sys
revert = "--revert" in sys.argv
n = 0
for root in ("models", "textures"):
    for d, _, fs in os.walk(root):
        for f in fs:
            if not f.endswith(".png.import") and not f.endswith(".jpg.import"):
                continue
            p = os.path.join(d, f).replace("\\", "/")
            if "vesk" in p.lower() or "/signs/" in p or "story30" in p or "textures/yard/" in p or f.startswith("sign_"):
                continue
            if p.startswith("textures/ground/") and "/decals/" not in p:
                continue
            s = open(p).read()
            if 'importer="texture"' not in s:
                continue
            t = re.sub(r"^mipmaps/generate=\w+", "mipmaps/generate=" + ("false" if revert else "true"), s, flags=re.M)
            if t != s:
                open(p, "w").write(t); n += 1
print("[crisp139] %d texture imports changed" % n)
