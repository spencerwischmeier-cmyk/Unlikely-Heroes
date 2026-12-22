"""Sounds for the sound497 pass (Vesk's footsteps and body foley): second and third takes of his single-file moves, a glove
grab for ledge catches, an unhook and a rail exit. Same pipeline and options as art/sfx_sound495.py. `--no-sound497` drops every
file listed in scripts/level/sound497/sound497.gd FILES.
   python3 art/sfx_sound497.py [names...]      (ElevenLabs; cached, then cut by CUTS)"""
import concurrent.futures as cf, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_sound495 as s495
base = s495.base
base.TMP = '/tmp/el_sound497'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
FX = {
 'land_src': ("Three separate landings of a stocky man in heavy padded boots jumping down onto solid ground, one dull thud each, one second of silence between them, close, dry", 4.0, -18.0, {}),
 'heavy_b': ("Armoured robot suit landing hard with both feet on a concrete floor from high up, metal crunch, thud and a little grit scattering, short, close, dry", 1.0, -14.0, {}),
 'heavy_c': ("Heavy crash landing of a big metal boot on stone pavement, solid slam with cracking stone, short, close, dry", 1.0, -14.0, {}),
 'whoosh_c': ("Fast bright airy whoosh of someone dashing past, windy swish, short, dry", 0.7, -14.0, {}),
 'whoosh_d': ("Quick swoosh of rushing air, sharp fly-by, short, dry", 0.6, -14.0, {}),
 'hook_c': ("Grappling hook gun fired once, solid mechanical thunk and a rope zipping out, short, dry", 0.7, -17.0, {}),
 'hook_d': ("Spring loaded launcher firing a hook on a rope, chunky pop and quick whizz, short, dry", 0.7, -17.0, {}),
 'dash_a': ("One very short jet thruster dash, a sharp burst of compressed air rushing past, dry", 0.6, -17.0, {}),
 'dash_b': ("One quick rocket boot burst, short airy pop and hiss that cuts off, dry", 0.6, -17.0, {}),
 'latch_src': ("Three separate metal carabiner hooks snapping shut on a steel ring, bright clear clack, silence between them, close, dry", 3.0, -20.0, {}),
 'grind_src': ("Three separate metal boots slamming onto a steel rail and starting to grind, clang then a sharp scrape with sparks, each half a second, silence between them, dry", 4.0, -17.0, {}),
 'grind_b': ("One metal boot hitting a steel rail and scraping along it, a hard clank and a bright short screech, dry", 0.7, -17.0, {}),
 'jump2_a': ("Small jetpack double jump: quick upward puff of two boot jets, soft pop and rising airy whoosh, short, dry", 0.6, -16.0, {}),
 'jump2_b': ("Short boost jump of jet boots, punchy little burst of air going up, dry", 0.6, -16.0, {}),
 'ignite_a': ("Tiny jet engine lighting for an instant, a fiery fwoosh that cuts off, short, dry", 0.6, -16.0, {}),
 'ignite_b': ("Quick gas burner ignition burst, whoomp and hiss, very short, dry", 0.6, -16.0, {}),
 'rope_a': ("A thick rope creaking and swooshing as someone swings on it once, short, dry", 0.9, -18.0, {}),
 'rope_b': ("Single swing on a taut rope, whoosh of air and a fibre creak, short, dry", 0.9, -18.0, {}),
 'grass_src': ("Four separate footsteps running on short dry grass, soft crisp swish and thud, each different, half a second of silence between them, close, dry", 4.0, -24.0, {}),
 'grab_src': ("Three separate quick grabs of a stone ledge with heavy leather gloves: a slap of the hands, cloth rustle and boots scuffing up, each short, silence between them, close, dry", 4.0, -20.0, {}),
 'unhook_src': ("Three separate metal hooks unclipping from a steel ring under load, a click and a small springy ring, short, silence between them, close, dry", 3.0, -21.0, {}),
 'railoff_b': ("One short hollow ping of a steel pipe rail springing back after a kick, dry", 0.7, -20.0, {}),
 'railoff_src': ("Three separate metal boots kicking off a steel pipe rail, a short hollow metallic ping that rings briefly, silence between them, dry", 3.0, -20.0, {}),
}
base.FX = s495.FX = FX
# The generator runs its 'separate' takes together, so the finals are cut from the long clips by hand:
# final name -> (source, start s, length s, LUFS, filter). start is rough: the cut begins 4 ms before the sound does.
HP = 'highpass=f=60'
CUTS = {
 'land_1': ('land_src', 0.08, 0.30, -18, HP), 'land_2': ('land_src', 0.83, 0.32, -18, HP), 'land_3': ('land_src', 1.88, 0.32, -18, HP),
 'land_heavy_1': ('heavy_b', 0.0, 0.9, -14, 'highpass=f=30'), 'land_heavy_2': ('heavy_c', 0.0, 0.9, -14, 'highpass=f=75'),
 'dash_1': ('dash_a', 0.0, 0.35, -17, HP), 'dash_2': ('dash_b', 0.0, 0.42, -17, HP),
 'dash_whoosh_1': ('whoosh_c', 0.0, 0.6, -14, HP), 'dash_whoosh_2': ('whoosh_d', 0.0, 0.5, -14, 'highpass=f=150'),
 'hook_fire_1': ('hook_c', 0.0, 0.6, -17, HP), 'hook_fire_2': ('hook_d', 0.0, 0.6, -17, HP),
 'hook_latch_1': ('latch_src', 0.23, 0.25, -20, HP), 'hook_latch_2': ('latch_src', 0.73, 0.30, -20, HP),
 'grind_start_1': ('grind_src', 0.0, 0.50, -17, HP), 'grind_start_2': ('grind_b', 0.0, 0.30, -17, HP),
 'step_grass_4': ('grass_src', 0.83, 0.17, -24, HP), 'step_grass_5': ('grass_src', 1.68, 0.17, -24, HP), 'step_grass_6': ('grass_src', 2.08, 0.17, -24, HP),
 'double_jump_1': ('jump2_a', 0.0, 0.5, -16, HP), 'double_jump_2': ('jump2_b', 0.0, 0.5, -16, HP),
 'jet_ignite_1': ('ignite_a', 0.0, 0.5, -16, 'highpass=f=160'), 'jet_ignite_2': ('ignite_b', 0.0, 0.5, -16, HP),
 'rope_swing_1': ('rope_a', 0.0, 0.85, -18, HP), 'rope_swing_2': ('rope_b', 0.0, 0.85, -18, HP),
 's497_grab_1': ('grab_src', 0.12, 0.33, -20, HP), 's497_grab_2': ('grab_src', 1.33, 0.40, -20, HP), 's497_grab_3': ('grab_src', 2.38, 0.42, -20, HP),
 's497_unhook_1': ('unhook_src', 0.33, 0.24, -21, HP), 's497_unhook_2': ('unhook_src', 0.93, 0.26, -21, HP), 's497_unhook_3': ('unhook_src', 1.53, 0.32, -21, HP),
 's497_railoff_1': ('railoff_src', 0.0, 0.60, -20, HP), 's497_railoff_2': ('railoff_b', 0.0, 0.30, -20, HP),
}

def cut(match=None):
    import subprocess, numpy as np
    for n, (f, at, secs, lufs, af) in CUTS.items():
        src, raw, w = f'{base.TMP}/{f}.wav', f'{base.TMP}/pre_{n}.wav', f'{base.TMP}/cut_{n}.wav'
        base.ff(src, raw, f'atrim={at}:{at + secs + 0.05},asetpts=PTS-STARTPTS,{af}')
        x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', raw, '-f', 'f32le', '-ac', '1', '-ar', '44100', '-'], capture_output=True).stdout, np.float32)
        on = int(np.argmax(np.abs(x) > 0.2 * np.abs(x).max())) / 44100.0
        s = max(0.0, on - 0.004)
        base.ff(raw, w, f'atrim={s}:{s + secs},asetpts=PTS-STARTPTS,afade=t=in:d=0.002,afade=t=out:st={max(0.02, secs * 0.6)}:d={secs * 0.4}')
        base.level(w, f'{base.SFX}/{n}.ogg', (match or {}).get(n, lufs))

# The same recordings with the soft lead-in cut off (they reached a quarter of their peak 22-90 ms after the foot was down), and the
# cobble steps (nearly all under 200 Hz: about 8 dB quieter to the ear than the other floors) with a boot-sole click on top.
LATE = ['step_gravel_3', 'step_wood_2', 'step_grass_1', 'step_grass_2', 'step_grass_3', 'jump_1', 'grind_start']

def recut():
    import subprocess, numpy as np
    read = lambda f: np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{base.SFX}/{f}.ogg', '-f', 'f32le', '-ac', '1', '-ar', '44100', '-'], capture_output=True).stdout, np.float32).copy()
    def save(f, x):
        x = x / max(1e-6, np.abs(x).max()) * 0.9
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ac', '1', '-ar', '44100', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', f'{base.SFX}/s497_{f}.ogg'], input=x.astype(np.float32).tobytes(), check=True)
    on = lambda x: int(np.argmax(np.abs(x) > 0.25 * np.abs(x).max()))
    for f in LATE:
        x = read(f); x = x[max(0, on(x) - 220):]; x[:88] *= np.linspace(0, 1, 88)
        save(f, x)
    for i in range(1, 9):
        x, c = read(f'step_stone_{i}'), read(f'step_tile_{(i - 1) % 5 + 1}')
        x, c = x[max(0, on(x) - 220):], c[max(0, on(c) - 220):]
        X = np.fft.rfft(c, len(c) * 2); fr = np.fft.rfftfreq(len(c) * 2, 1 / 44100)
        c = np.fft.irfft(X * (fr / (fr + 350.0)), len(c) * 2)[:len(c)]      # the click only: the thump is the cobble's own
        n = max(len(x), len(c)); y = np.zeros(n); y[:len(x)] += x * 0.5; y[:len(c)] += c * (3.4 if i <= 5 else 2.8)
        y[:88] *= np.linspace(0, 1, 88)
        save(f'step_stone_{i}', y)

if __name__ == '__main__':
    with cf.ThreadPoolExecutor(4) as ex:
        for n, r in zip(sys.argv[1:] or FX, ex.map(base.gen_fx, sys.argv[1:] or list(FX))): print(n, r)
    for n in FX:
        if os.path.exists(f'{base.SFX}/{n}.ogg'): os.remove(f'{base.SFX}/{n}.ogg')
    cut(); recut()
