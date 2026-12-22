"""After the first import: make every 3D texture VRAM-compressed (ETC2/ASTC on phones).

Godot only switches a texture to VRAM compression after the editor sees it used in 3D, which never
happens in a headless build, so they would stay lossless and use 4 bytes per pixel of GPU memory.
Phones can't spare that. Normal maps get the normal-map flag so they compress correctly.
"""
import os, re, sys
root = sys.argv[1]
# floor510: the floor shader takes the slope from the ground normal maps' blue channel and the height from their alpha, and
# the normal-map format keeps only red and green: on phones the floors' normals point down, so the sun never lights them.
# FLOOR510=1 ships those ten maps with all four channels (same size). Off until the look is approved.
FLOOR510 = os.environ.get("FLOOR510") == "1"
n = 0
for d, _, fs in os.walk(root):
    if "/.godot" in d:
        continue
    for f in fs:
        if not f.endswith(".import"):
            continue
        p = os.path.join(d, f)
        s = open(p).read()
        if 'importer="texture"' not in s or ("/textures/" not in p and "/models/" not in p):
            continue
        t = re.sub(r"^compress/mode=\d+", "compress/mode=2", s, flags=re.M)
        if "normal" in f.lower() and not ("/textures/ground/" in p and FLOOR510):
            t = re.sub(r"^compress/normal_map=\d+", "compress/normal_map=1", t, flags=re.M)
        elif "normal" in f.lower():
            t = re.sub(r"^compress/normal_map=\d+", "compress/normal_map=2", t, flags=re.M)
        t = re.sub(r"^mipmaps/generate=\w+", "mipmaps/generate=true", t, flags=re.M)
        if t != s:
            open(p, "w").write(t); n += 1
print(f"[imports] {n} textures set to VRAM compression")

# mem104: the phone build needs no mesh LODs (extra index buffers) and no shadow meshes (a second, position-only copy of every
# mesh, used only by the shadow pass: phones draw no shadows); both stay in the heap for the life of every imported model
m = 0
for d, _, fs in os.walk(root):
    if "/.godot" in d:
        continue
    for f in fs:
        if not f.endswith(".glb.import") and not f.endswith(".gltf.import"):
            continue
        p = os.path.join(d, f)
        s = open(p).read()
        t = re.sub(r"^meshes/generate_lods=\w+", "meshes/generate_lods=false", s, flags=re.M)
        t = re.sub(r"^meshes/create_shadow_meshes=\w+", "meshes/create_shadow_meshes=false", t, flags=re.M)
        if t != s:
            open(p, "w").write(t); m += 1
print(f"[imports] {m} models without LODs / shadow meshes")
