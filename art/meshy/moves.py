# Vesk's gameplay move clips (2026-11-29) -> godot/models/vesk_moves.res (animation only, ~75 KB).
# The original Vesk rig task (rig_B.txt) has expired, and Meshy's re-rig now gives a different 24-bone skeleton
# (Hips, Spine02, Spine01, Spine, neck, Head, ... in cm), so the clips are retargeted in Godot
# (godot/tools/retarget_vesk.gd: world-space rotation deltas from the shared A-pose rest).
# Steps:
#  1. export a static, unrigged copy of Vesk's mesh (1k albedo) -> vesk_static.glb (done from Godot with GLTFDocument;
#     any glb of the A-pose mesh works)
#  2. python3 moves.py rig vesk_static.glb        -> rig task id (5 credits), saves rigged.glb + basic walk/run glbs
#  3. python3 moves.py anim <rig id>              -> moves_raw.glb (3 credits per action)
#  4. godot --headless --path . -s res://tools/retarget_vesk.gd -- res://models/vesk_moves.res \
#       basic_walk.glb:*:walk:0:1.0667:loop  moves_raw.glb:Catching:breath:3.9:7.0  moves_raw.glb:Face_Punch:hit:0.45:1.6 \
#       moves_raw.glb:Left_Slash:slash_l:0.7:2.0:noyaw  moves_raw.glb:Right_Hand:slash_r:0.15:1.3:noyaw \
#       moves_raw.glb:Short_Breathe:look:0:-1  moves_raw.glb:Sprint_and:stop:0.75:1.75  moves_raw.glb:slide_light:slide:0.2:0.85
# Library actions used: 30 Casual Walk (unused: the rig's basic walk reads better), 531 Sprint and Sudden Stop,
# 516 Slide Light, 338 Short Breathe and Look Around, 31 Catching Breath, 219 Right-hand Sword Slash, 97 Left Slash,
# 174 Face Punch Reaction; also fetched and not used: 506 Dive Down and Land, 450 Wall Flip.
# The full library list: GET https://api.meshy.ai/openapi/v1/animations/library
import base64, json, sys, time, urllib.request
API = 'https://api.meshy.ai/openapi/v1/'
def req(u, b=None):
    r = urllib.request.Request(API + u, data=json.dumps(b).encode() if b else None,
                               headers={'Content-Type': 'application/json', 'Authorization': 'Bearer dummy'})
    return json.loads(urllib.request.urlopen(r).read())
def wait(u):
    while True:
        t = req(u)
        if t['status'] in ('SUCCEEDED', 'FAILED', 'CANCELED'): return t
        time.sleep(8)
if sys.argv[1] == 'rig':
    b = base64.b64encode(open(sys.argv[2], 'rb').read()).decode()
    rid = req('rigging', {'model_url': 'data:application/octet-stream;base64,' + b, 'height_meters': 1.6})['result']
    print('rig', rid)
    t = wait('rigging/' + rid)['result']
    urllib.request.urlretrieve(t['rigged_character_glb_url'], 'rigged.glb')
    urllib.request.urlretrieve(t['basic_animations']['walking_glb_url'], 'basic_walk.glb')
    urllib.request.urlretrieve(t['basic_animations']['running_glb_url'], 'basic_run.glb')
elif sys.argv[1] == 'anim':
    aid = req('animations', {'rig_task_id': sys.argv[2], 'action_ids': [30, 531, 516, 338, 31, 506, 219, 97, 450, 174]})['result']
    t = wait('animations/' + aid)
    print(t['status'])
    urllib.request.urlretrieve(t['result']['animation_glb_url'], 'moves_raw.glb')
