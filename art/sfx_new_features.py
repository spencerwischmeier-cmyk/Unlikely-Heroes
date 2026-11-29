"""Sounds for the 2026-11-29 features (fight hazards, Patch Drone, side jobs). ElevenLabs sound-generation ->
trimmed, loudness-levelled mono ogg in godot/audio/sfx (vorbis q5; web/optimize_assets.py shrinks them for the web).
Re-runs are cached in TMP. Names starting hz_ / patch_ / job_ are muted by `--no-new-sfx` (snd.gd NEW_SFX).
Variants are separate takes named <name>_1, _2 ... (Snd picks one at random).
   python3 art/sfx_new_features.py          (prints Character-Cost per call)"""
import json, os, subprocess, sys, urllib.request
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'sfx')
TMP = '/tmp/claude-0/el/new_features'
os.makedirs(TMP, exist_ok=True)
# name: (prompt, seconds, target LUFS, options)
FX = {
 # ---- fight hazards (systems/hazards.gd, level/hazards/kinds.gd)
 'hz_volt_fuse': ("Cartoon fizzing electric fuse burning fast on a barrel, crackling sparks and a rising buzzing whine", 1.0, -14.0, {}),
 'hz_volt_blast': ("Cartoon electric barrel explosion: a big crackling zap thunderclap boom with sizzling electric tail", 1.6, -14.0, {}),
 'hz_vent_hiss': ("Continuous loud steam hiss swelling louder and louder under a rattling metal floor grate, pressure building, no fade", 1.2, -19.0, {}),
 'hz_vent_blast': ("Powerful steam geyser blasting straight up out of a vent, loud whooshing hiss burst", 1.0, -15.0, {}),
 'hz_geyser_blast': ("Water geyser bursting up out of a garden grate, big splashy gushing whoosh", 1.0, -15.0, {}),
 'hz_cargo_latch': ("A heavy metal latch springs open with a loud clack, then a steel cable twangs and creaks", 0.8, -17.0, {}),
 'hz_cargo_crash': ("Heavy wooden cargo crate dropping and slamming onto a metal deck, big crunchy thud with wood rattle", 1.0, -13.5, {}),
 'hz_cargo_winch': ("Small electric winch reeling a cable up, ratcheting clicks and motor whine", 1.4, -20.0, {}),
 'hz_magnet_charge': ("Huge electromagnet powering up, deep rising electric hum with crackles", 0.9, -16.0, {}),
 'hz_magnet_yank': ("Magnetic pull whoosh, metal objects zipping through the air toward a magnet, cartoon zoom", 0.5, -16.0, {}),
 'hz_magnet_clang': ("Several metal robots slamming together into one heap under a magnet, big clanging crash, cartoon", 1.0, -14.0, {}),
 'hz_magnet_ready': ("Industrial power relay clunk followed by a soft ready ding", 0.6, -21.0, {}),
 'hz_cover_chip_1': ("One short impact chipping a wooden barricade, small splintery debris crack", 0.5, -15.0, {}),
 'hz_cover_chip_2': ("One short bullet impact on a dented metal barrier plate, small clank with grit", 0.5, -20.0, {}),
 'hz_cover_break': ("Wooden and metal barricade collapsing, planks and sheet metal crashing down", 1.1, -14.5, {}),
 'hz_sprinkler_prime': ("Garden valve wheel squeaking open, then pipe gurgling with water pressure", 0.7, -19.0, {}),
 'hz_sprinkler_spray': ("Rotating garden lawn sprinkler spraying water, steady tick tick tick and spray hiss, loop", 3.0, -21.0, {'loop': True}),
 'hz_short_zap': ("Robot shorting out in water: wet electric fizzle zap crackle", 0.5, -17.0, {}),
 # ---- Patch Drone (enemy_patch.gd)
 'patch_chirp_1': ("One cute tiny robot chirp, a little helper drone going bee-boop", 0.5, -19.0, {}),
 'patch_chirp_2': ("One cute tiny robot chirp rising like a question, small helper drone", 0.5, -19.0, {}),
 'patch_chirp_3': ("Cute tiny robot double chirp, cheerful little drone beeping hello", 0.6, -19.0, {}),
 'patch_tape_shoot': ("Sticky tape shooting out of a reel, quick zippy unspooling zip", 0.6, -19.0, {}),
 'patch_hum': ("Soft gentle electronic repair hum with tiny sparkly twinkles, calm loop", 2.5, -22.0, {'loop': True}),
 'patch_bubble_pop': ("Big soap bubble popping, wet cartoon pop", 0.4, -17.0, {}),
 'patch_snap': ("Stretched tape snapping, a quick twangy rip", 0.4, -18.0, {}),
 'patch_panic': ("Panicky little robot warbling worried beeps, cartoon", 1.2, -19.0, {}),
 'patch_scrap': ("Tiny robot drone breaking apart, sad descending boop and a springy sputter", 0.9, -16.0, {}),
 # ---- side jobs (systems/side_jobs.gd)
 'job_beep': ("Single short race countdown beep, clean electronic tone", 0.3, -20.0, {}),
 'job_go': ("Race start GO signal, one long higher electronic beep with a bright whoosh", 0.8, -17.0, {}),
 'job_ring': ("Flying through a hoop: bright magical chime with a quick whoosh, arcade", 0.5, -16.0, {}),
 'job_finish': ("Short cheerful arcade success jingle, xylophone and brass, cartoon", 1.6, -16.0, {}),
 'job_gold': ("Triumphant short brass fanfare with sparkly chimes, golden victory, cartoon", 2.2, -15.5, {}),
 'job_fail': ("Cartoon sad trombone wah wah, short", 1.4, -18.0, {}),
 'job_cam_smash': ("Small security camera smashed: glass lens crunch and an electronic fizzle die down", 0.8, -14.0, {}),
 'job_popup': ("Cardboard target flipping up on a spring hinge, quick thwap and creak", 0.4, -19.0, {}),
 'job_card_hit': ("Whacking a cardboard cutout, hollow papery thwack and flop", 0.4, -16.5, {}),
 'job_stamp': ("Heavy industrial press stamp slamming down, big ka-chunk with a ding", 0.8, -15.0, {}),
 'job_courier_loop': ("Small delivery drone flying, buzzy quadcopter rotors whir steadily, loop", 2.5, -21.0, {'loop': True}),
}
COST = f'{TMP}/cost.json'

def post(url, body):
    r = urllib.request.Request(url, data=json.dumps(body).encode(), headers={'Content-Type': 'application/json', 'xi-api-key': 'x'})
    with urllib.request.urlopen(r, timeout=180) as resp:
        return resp.read(), int(resp.headers.get('character-cost') or 0)

def stats(wav):
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'apad=pad_dur=0.5,loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    return li, float(pk.split('max_volume: ')[1].split(' dB')[0])

def level(wav, ogg, lufs):
    li, peak = stats(wav)
    # reach the target, letting a soft limiter shave up to 6 dB of transient peak (impacts stay punchy)
    gain = min(lufs - li, -1.3 - peak + 9.0)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB,alimiter=limit=0.86:attack=1:release=40:level=disabled',
                    '-c:a', 'libvorbis', '-q:a', '5',
                    '-map_metadata', '-1', os.path.abspath(ogg)], check=True)
    return f'in={li:.1f} gain={gain:.1f}'

def ff(src, dst, af):
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', src, '-af', af, '-ac', '1', '-ar', '44100', dst], check=True)

def dur(p):
    return float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', p], capture_output=True, text=True).stdout)

def gen_fx(name):
    text, secs, lufs, opt = FX[name]
    mp3 = f'{TMP}/{name}.mp3'
    cost = 0
    if not os.path.exists(mp3):
        data, cost = post('https://api.elevenlabs.io/v1/sound-generation', {'text': text, 'duration_seconds': max(0.5, secs), 'prompt_influence': 0.6})
        open(mp3, 'wb').write(data)
    wav = f'{TMP}/{name}.wav'
    if opt.get('loop'):
        # a seamless loop: crossfade the tail into the head
        ff(mp3, f'{TMP}/{name}_raw.wav', 'anull')
        d = dur(f'{TMP}/{name}_raw.wav'); x = min(0.4, d * 0.2)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f'{TMP}/{name}_raw.wav', '-filter_complex',
                        f'[0]asplit[a][b];[a]atrim=0:{d - x:.3f},asetpts=PTS-STARTPTS[m];[b]atrim={d - x:.3f},asetpts=PTS-STARTPTS[t];'
                        f'[m]asplit[m1][m2];[m1]atrim=0:{x:.3f}[h];[m2]atrim={x:.3f},asetpts=PTS-STARTPTS[r];[t][h]acrossfade=d={x:.3f}:c1=tri:c2=tri[j];[j][r]concat=n=2:v=0:a=1',
                        '-ac', '1', '-ar', '44100', wav], check=True)
        return name, level(wav, f'{SFX}/{name}.ogg', lufs), cost
    trim = 'silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-55dB,areverse'
    if opt.get('split'):
        ff(mp3, wav, 'anull')
        st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'silencedetect=n=-42dB:d=0.08', '-f', 'null', '-'], capture_output=True, text=True).stderr
        starts = [float(l.split('silence_start: ')[1]) for l in st.split('\n') if 'silence_start' in l]
        ends = [float(l.split('silence_end: ')[1].split(' ')[0]) for l in st.split('\n') if 'silence_end' in l]
        total = dur(wav)
        # sound segments = gaps between silences
        segs = []; cur = 0.0
        for s, e in zip(starts, ends + [total] * (len(starts) - len(ends))):
            if s - cur > 0.06: segs.append((cur, s))
            cur = e
        if total - cur > 0.06: segs.append((cur, total))
        segs = sorted(segs, key=lambda g: g[1] - g[0], reverse=True)[:opt['split']]
        segs.sort()
        out = []
        for i, (a, b) in enumerate(segs):
            p = f'{TMP}/{name}_{i + 1}.wav'
            ff(wav, p, f'atrim={max(0, a - 0.01):.3f}:{b + 0.04:.3f},asetpts=PTS-STARTPTS,afade=t=out:st={max(0.02, b - a - 0.04):.3f}:d=0.08')
            out.append(level(p, f'{SFX}/{name}_{i + 1}.ogg', lufs))
        return name, f'{len(segs)} parts ' + ' | '.join(out), cost
    ff(mp3, wav, trim + ',afade=t=out:st=%.2f:d=0.1' % max(0.05, secs - 0.12))
    return name, level(wav, f'{SFX}/{name}.ogg', lufs), cost

if __name__ == '__main__':
    import concurrent.futures as cf
    names = sys.argv[1:] or list(FX)
    log = json.load(open(COST)) if os.path.exists(COST) else {}
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(gen_fx, n) for n in names]):
            try:
                n, info, c = f.result(); print(n, info, f'cost={c}', flush=True)
                if c: log[n] = log.get(n, 0) + c
            except Exception as e: print('ERR', e, flush=True)
    json.dump(log, open(COST, 'w'), indent=1)
    print('credits spent on sfx so far:', sum(log.values()))
