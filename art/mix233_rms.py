# mix233: per-file loudness table for scripts/level/mix233/mix233_log.gd. Usage (from godot/): python3 ../art/mix233_rms.py audio scripts/level/mix233/rms.json
# Each entry: [active RMS dB (frames above -60 dB), peak frame dB, length s].
import subprocess, numpy as np, json, os, sys
root=sys.argv[1]; out={}
for dp,_,fs in os.walk(root):
    for f in fs:
        if not f.endswith(('.ogg','.mp3','.wav')): continue
        p=os.path.join(dp,f)
        try:
            raw=subprocess.run(['ffmpeg','-v','quiet','-i',p,'-ac','1','-ar','22050','-f','f32le','-'],capture_output=True,timeout=60).stdout
        except Exception: continue
        x=np.frombuffer(raw,dtype=np.float32)
        if x.size<100: continue
        n=1102; k=x.size//n
        fr=x[:k*n].reshape(k,n) if k>0 else x.reshape(1,-1)
        r=np.sqrt((fr**2).mean(axis=1)+1e-12)
        act=r[r>1e-3] if (r>1e-3).any() else r
        out[os.path.splitext(f)[0]]=[round(float(20*np.log10(np.sqrt((act**2).mean()))),1), round(float(20*np.log10(r.max())),1), round(x.size/22050,2)]
json.dump(out,open(sys.argv[2],'w'),separators=(',',':'),sort_keys=True)
print(len(out))
