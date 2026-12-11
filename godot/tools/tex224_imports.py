"""tex224: mipmaps for the yard posters/banner and story30 notices (run from godot/: python3 tools/tex224_imports.py [--revert]).
crisp139 left these out as "signs"; they are plain textured quads (no Label3D) and shimmered when seen at an angle.
The phone/web build ignores *.import (web/build.sh sets its own), so its texture sizes are unchanged."""
import glob, re, sys
revert = "--revert" in sys.argv
n = 0
for p in glob.glob("textures/yard/*.png.import") + glob.glob("textures/story30/*.png.import"):
    s = open(p).read()
    t = re.sub(r"^mipmaps/generate=\w+", "mipmaps/generate=" + ("false" if revert else "true"), s, flags=re.M)
    if t != s: open(p, "w").write(t); n += 1
print("[tex224] %d imports changed" % n)
