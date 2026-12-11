import sys, subprocess, numpy as np, json, os
# amb196 (2026-12-10): applied in place to amb_route_freight/amb_route_wind/cableway_hum/amb_gardens/gardens_ambience/crowd_walla_panic/crowd_walla_cheer/panic_crowd_near_loop/mk_wind_canvas/docks_fish_market/mast_flag_loop/panic_ship_idle_loop (originals in git history).
# usage: xfade.py in out  -> re-renders a loop with an equal-power crossfade at the seam
src, dst = sys.argv[1], sys.argv[2]
info = json.loads(subprocess.run(["ffprobe","-v","quiet","-print_format","json","-show_streams",src],capture_output=True).stdout)["streams"][0]
ch = int(info["channels"]); sr = int(info["sample_rate"])
raw = subprocess.run(["ffmpeg","-v","quiet","-i",src,"-f","f32le","-"],capture_output=True).stdout
x = np.frombuffer(raw, dtype=np.float32).reshape(-1, ch).astype(np.float64)
N = len(x)
xf = int(min(2.0*sr, N/4))
th = np.linspace(0, np.pi/2, xf)[:, None]
y = x[xf:].copy()
y[-xf:] = x[-xf:]*np.cos(th) + x[:xf]*np.sin(th)
peak = np.abs(y).max()
if peak > 0.99: y *= 0.99/peak
codec = ["-c:a","libvorbis","-q:a","6"] if dst.endswith(".ogg") else ["-c:a","libmp3lame","-b:a","192k"]
subprocess.run(["ffmpeg","-v","error","-y","-f","f64le","-ar",str(sr),"-ac",str(ch),"-i","-",*codec,dst],input=y.astype(np.float64).tobytes(),check=True)
print("%s: %.2fs -> %.2fs (xfade %.2fs, ch %d)" % (os.path.basename(src), N/sr, len(y)/sr, xf/sr, ch))
