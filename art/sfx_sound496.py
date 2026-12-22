"""Sounds for the sound496 pass (the behaviour that landed on 12-21: things that swing when Vesk touches them, the Crane Bot's
double slam, roller feints, crew pincers, job splits). Same pipeline and options as
art/sfx_sound495.py. `--no-sound496` drops every file listed in scripts/level/sound496/sound496.gd FILES.
   python3 art/sfx_sound496.py [names...]      (ElevenLabs; cached)"""
import concurrent.futures as cf, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_sound495 as s495
base = s495.base
base.TMP = '/tmp/el_sound496'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
HP = 'highpass=f=120'
FX = {
 's496_cloth': ("Three separate short flaps of a heavy canvas awning pushed by hand, soft fabric thump and flutter, each different, one second of silence between them, close, dry", 5.0, -22.0, {'split': 3, 'af': HP}),
 's496_goods': ("Three separate short rattles of dried chillies and garlic bunches swinging on a string in a market, light dry husks and wicker, silence between them, close, dry", 5.0, -24.0, {'split': 3, 'af': HP}),
 'leaf_a': ("Three separate quick brushes through leafy bushes, someone running past a hedge, short, each different, one second of silence between them, close, dry", 5.0, -27.0, {'split': 3, 'af': HP}),
 's496_pair_tell': ("Two quick identical low industrial buzzer blips, beep beep, crane warning signal, short, dry", 0.8, -17.0, {'af': HP}),
 's496_hoist': ("Heavy electric crane hoist yanking a steel load up fast, motor whine rising with chain rattle, one second, hard stop", 1.2, -18.0, {'af': 'highpass=f=60'}),
 'rivet_b': ("Pneumatic nail gun magazine being racked: three separate heavy metal clacks, clack clack clack, low and mechanical, dry", 1.0, -18.0, {'as': 's496_rivet_load', 'af': 'highpass=f=80,lowpass=f=8000'}),
 's496_cough': ("Two separate attempts of a big old diesel engine trying to start: a choked cough and splutter that dies, one second of silence, then a stronger cough that nearly catches", 4.5, -18.0, {'split': 2, 'af': 'highpass=f=45'}),
 's496_skid': ("Three separate very short tyre skid chirps of a small robot braking hard on concrete, each different, silence between them, dry", 4.0, -20.0, {'split': 2, 'af': HP}),
 's496_crew_rev': ("Two separate short bursts of a small toy forklift motor speeding up and rolling off, clattering wheels, silence between them, dry", 4.0, -21.0, {'split': 2, 'af': HP}),
 's496_split_good': ("Short bright happy arcade chime, two quick rising notes, clean game interface sound", 0.6, -20.0, {'af': HP}),
 's496_split_bad': ("Short soft arcade sound, two quick falling notes, slightly disappointed, clean game interface sound", 0.6, -21.0, {'af': HP}),
 'cam_b': ("Cute toy robot noticing something: a short low servo turn and one round curious boop, warm mellow tone, dry", 0.8, -20.0, {'as': 's496_cam_spot', 'af': 'highpass=f=150,lowpass=f=7000'}),
 'plates_b': ("Pieces of car body sheet metal dropped on concrete, loud clear clanging clatter that settles, close, dry", 2.0, -22.0, {'af': HP}),
 's496_plates': ("Three separate handfuls of thin bent sheet metal scraps landing and clattering on concrete, each different, silence between them, medium distance", 6.0, -22.0, {'split': 3, 'af': HP}),
 's496_area_done': ("Warm cheerful brass and bell flourish, four quick rising notes, small victory jingle for a video game, clean ending", 1.6, -20.0, {}),
}
base.FX = s495.FX = FX
# The generator often runs its 'separate' takes together, so the final files are cut from the long clips by hand (envelope read
# in 50 ms steps): final name -> (source file, start s, length s, LUFS)
CUTS = {
 's496_goods_1': ('s496_goods_1', 0.0, 0.55, -24), 's496_goods_2': ('s496_goods_1', 1.85, 0.5, -24), 's496_goods_3': ('s496_goods_1', 2.95, 0.55, -24),
 's496_cough_1': ('s496_cough_1', 0.0, 0.75, -18), 's496_cough_2': ('s496_cough_1', 2.75, 1.1, -17),
 's496_crew_rev_1': ('s496_crew_rev_1', 0.0, 0.8, -21), 's496_crew_rev_2': ('s496_crew_rev_1', 2.5, 0.95, -21),
 's496_skid_1': ('s496_skid_1', 0.35, 0.4, -20), 's496_skid_2': ('s496_skid_1', 1.1, 0.35, -20),
 's496_plates_1': ('s496_plates_3', 1.25, 0.7, -23), 's496_plates_2': ('s496_plates_3', 1.9, 0.75, -23), 's496_plates_3': ('plates_b', 0.0, 1.4, -23),
 's50_foliage_rustle_3': ('leaf_a_1', 1.3, 0.55, -27), 's50_foliage_rustle_4': ('leaf_a_2', 0.05, 0.55, -27), 's50_foliage_rustle_5': ('leaf_a_2', 1.0, 0.5, -27),
}

def cut():
    src = {v[0] for v in CUTS.values()}
    for f in list(CUTS) + list(src):
        if os.path.exists(f'{base.SFX}/{f}.ogg') and f not in ('s50_foliage_rustle_1', 's50_foliage_rustle_2'): os.remove(f'{base.SFX}/{f}.ogg')
    for n, (f, at, secs, lufs) in CUTS.items():
        w = f'{base.TMP}/{f}_f.wav' if os.path.exists(f'{base.TMP}/{f}_f.wav') else f'{base.TMP}/{f}.wav'
        base.ff(w, f'{base.TMP}/cut_{n}.wav', f'atrim={at}:{at + secs},asetpts=PTS-STARTPTS,afade=t=in:d=0.015,afade=t=out:st={secs - 0.12}:d=0.12')
        base.level(f'{base.TMP}/cut_{n}.wav', f'{base.SFX}/{n}.ogg', lufs)
    # the pair tell came out as one long tone: two 0.12 s blips 0.09 s apart
    base.ff(f'{base.TMP}/s496_pair_tell_f.wav', f'{base.TMP}/pair.wav', "volume='if(lt(t,0.12)+between(t,0.21,0.33),1,0)':eval=frame,atrim=0:0.4")
    base.level(f'{base.TMP}/pair.wav', f'{base.SFX}/s496_pair_tell.ogg', -17.0)

if __name__ == '__main__':
    with cf.ThreadPoolExecutor(4) as ex:
        for n, r in zip(sys.argv[1:] or FX, ex.map(s495.gen, sys.argv[1:] or list(FX))): print(n, r)
    cut()
