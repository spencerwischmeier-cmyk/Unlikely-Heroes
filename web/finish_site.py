"""Final touches on the exported site (see build.sh):

- splits index.pck into gzipped parts under 45 MB raw (GitHub refuses files over 100 MB, and the site is served
  from the repo). Part names carry a content hash, so a phone can never mix old and new parts.
  The loading page (shell.html) downloads the parts listed in pack.json and joins them.
- lets the service worker cache the parts, and makes a new version take over on the next launch.
- lets the engine's file system keep the downloaded game data instead of copying it (one 140 MB copy
  less in the page's memory while the game starts; phones are tight).
- lets sound effects play their Web Audio buffer instead of a fresh copy each time.
- writes build.json (when, which commit, file sizes).
"""
import gzip, hashlib, json, os, re, subprocess, sys, time

out = sys.argv[1]
PART = 45 * 1024 * 1024
def split(pck, prefix):
    data = open(pck, "rb").read()
    digest = hashlib.sha256(data).hexdigest()[:10]
    parts = []
    for i in range(0, len(data), PART):
        name = f"{prefix}.{digest}.{i // PART:02d}.part"
        raw = data[i:i + PART]
        # each part is gzipped on its own (static hosts don't compress unknown file types; textures and
        # meshes shrink ~20%). The page unpacks it with DecompressionStream (pako for old browsers).
        z = gzip.compress(raw, 9, mtime=0)
        open(os.path.join(out, name), "wb").write(z)
        parts.append({"file": name, "size": len(z), "raw": len(raw)})
    os.remove(pck)
    return {"version": digest, "size": len(data), "gzip": True, "download": sum(p["size"] for p in parts), "parts": parts}

# phones (ETC2/ASTC textures) and computers (S3TC textures) each get their own copy of the game data
variants = {"mobile": split(os.path.join(out, "index.pck"), "game")}
if os.path.exists(os.path.join(out, "index.desktop.pck")):
    variants["desktop"] = split(os.path.join(out, "index.desktop.pck"), "game-pc")
json.dump({"variants": variants}, open(os.path.join(out, "pack.json"), "w"))
parts = [p for v in variants.values() for p in v["parts"]]
digest = "+".join(v["version"] for v in variants.values())

sw = os.path.join(out, "index.service.worker.js")
s = open(sw).read()
cacheable = ["index.wasm", "pack.json"] + [p["file"] for p in parts]
s = re.sub(r"const CACHEABLE_FILES = \[.*?\];", "const CACHEABLE_FILES = " + json.dumps(cacheable) + ";", s)
# a new version takes over as soon as it has installed (the page reloads into it on the next launch)
s = s.replace("event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)));",
              "event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)).then(() => self.skipWaiting()));")
s = s.replace("return ('navigationPreload' in self.registration)", "self.clients.claim();\n\t\treturn ('navigationPreload' in self.registration)")
open(sw, "w").write(s)

# Godot's copy_to_fs writes the preloaded pack with FS.writeFile(path, data), and MEMFS then keeps a
# *copy* (buffer.slice), so the page briefly held the pack twice (~280 MB). With canOwn MEMFS keeps the
# downloaded array itself; nothing else holds it afterwards (the loader drops it once handed over).
js = os.path.join(out, "index.js")
s = open(js).read()
OLD = "FS.writeFile(path,new Uint8Array(buffer))"
if OLD in s:
    open(js, "w").write(s.replace(OLD, "FS.writeFile(path,new Uint8Array(buffer),{canOwn:true})"))
else:
    print("[site] WARNING: index.js copy_to_fs changed, the pack is copied into the file system twice")

# Web Audio samples: every play of a sound copied its whole AudioBuffer first (Sample._duplicateAudioBuffer,
# ~8 MB a second of garbage in the page while effects play). A source node may share its buffer with
# others (the Web Audio spec copies on write), which is what later Godot versions do; play the sample's own.
s = open(js).read()
OLD = "getAudioBuffer(){return this._duplicateAudioBuffer()}"
if OLD in s:
    open(js, "w").write(s.replace(OLD, "getAudioBuffer(){return this._audioBuffer}"))
else:
    print("[site] WARNING: index.js audio samples changed, each play still copies its buffer")

# The engine's memory grows by a fifth each time it runs out: 300 -> 360 -> 432 MB. A long fight that needs
# 361 MB then reserves 432, and a browser that has to move the memory to grow it (older iPhones) holds both
# at once. Up to 360 MB the steps stay as they are; past it they are at most 24 MB more than was asked for.
s = open(js).read()
OLD = "Math.min(overGrownHeapSize,requestedSize+100663296)"
if s.count(OLD) == 1:
    open(js, "w").write(s.replace(OLD, "Math.min(overGrownHeapSize,requestedSize+(oldSize>335544320?25165824:100663296))"))
else:
    print("[site] WARNING: index.js heap growth changed, the memory grows by a fifth each time")

# Every unpacked sound was kept as two channels of 32-bit samples, although most of the game's sounds are mono: left and
# right were the same data twice. Keep one channel when they are equal, and spread it to both sides where it is played
# (the channel splitter behind it would otherwise send a mono sound to the left only).
s = open(js).read()
MONO = [
    ("const audioBuffer=GodotAudio.ctx.createBuffer(numberOfChannels,framesTotal,sampleRate);audioBuffer.copyToChannel(new Float32Array(subLeft),0,0);audioBuffer.copyToChannel(new Float32Array(subRight),1,0);",
     "let same=true;for(let i=0;i<framesTotal;i++){if(subLeft[i]!==subRight[i]){same=false;break}}"
     "const audioBuffer=GodotAudio.ctx.createBuffer(same?1:numberOfChannels,framesTotal,sampleRate);audioBuffer.copyToChannel(subLeft,0,0);if(!same){audioBuffer.copyToChannel(subRight,1,0)}"),
    ("this._channelSplitter=GodotAudio.ctx.createChannelSplitter(NUMBER_OF_WEB_CHANNELS);",
     "this._channelSplitter=GodotAudio.ctx.createChannelSplitter(NUMBER_OF_WEB_CHANNELS);this._upmix=GodotAudio.ctx.createGain();"
     "this._upmix.channelCount=2;this._upmix.channelCountMode=\"explicit\";this._upmix.channelInterpretation=\"speakers\";this._upmix.connect(this._channelSplitter);"),
    ("getInputNode(){return this._channelSplitter}", "getInputNode(){return this._upmix}"),
    ("clear(){this._bus=null;this._channelSplitter.disconnect();", "clear(){this._bus=null;this._upmix.disconnect();this._upmix=null;this._channelSplitter.disconnect();"),
]
if all(s.count(a) == 1 for a, b in MONO):
    for a, b in MONO:
        s = s.replace(a, b)
    open(js, "w").write(s)
else:
    print("[site] WARNING: index.js audio samples changed, mono sounds are kept as two channels")

sha = subprocess.run(["git", "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
json.dump({"built": time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime()), "commit": sha, "pack": digest,
           "files": {f: os.path.getsize(os.path.join(out, f)) for f in sorted(os.listdir(out))}},
          open(os.path.join(out, "build.json"), "w"), indent=1)
print(f"[site] {len(parts)} parts, " + ", ".join(f"{k} {v['size'] / 1e6:.1f} MB raw, {v['download'] / 1e6:.1f} MB download" for k, v in variants.items()) + f", build {sha}")
