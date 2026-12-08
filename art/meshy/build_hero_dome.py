# The masked "dome suit" hero (concept J2a, 2026-12-07): builds godot/models/hero_dome.glb (+ cutscene clips glb)
# from a Meshy rig and animation batches, with Vesk's bone names and clip names so player.gd, vesk_anim.gd and
# cutscene/vesk_actor.gd drive it unchanged. Meshy steps (art/meshy/chars.py helpers):
#   image-to-3d of characters/new-hero/j-variants/j2-jets/J2a_twin_jets.png (a-pose, 45k), rigging height 1.8 m,
#   animation batches: set1 [0,14,86,502,644,460,390,477,128,466], set2 [178,243,659,98,509] (= Vesk's gameplay clips),
#   moves [30,531,516,338,31,506,219,97,450,174] (-> tools/retarget_vesk.gd, hero_dome_moves.res),
#   cs0 [33,343,53,364,313,314,311,317,316], cs1 [36,290,29,47,26,342,25,333] (= Vesk's cutscene acting clips).
# Run: python3 -I build_hero_dome.py <dir with rigged.glb, anim_*.glb> <out dir>
import bpy, sys
D, OUT = sys.argv[1], sys.argv[2]
MAP = {'Hips': 'pelvis', 'Spine02': 'spine0', 'Spine01': 'spine', 'Spine': 'chest', 'neck': 'neck', 'Head': 'head',
       'LeftUpLeg': 'thigh.L', 'LeftLeg': 'shin.L', 'LeftFoot': 'foot.L', 'RightUpLeg': 'thigh.R', 'RightLeg': 'shin.R', 'RightFoot': 'foot.R'}
for b in ('LeftShoulder', 'LeftArm', 'LeftForeArm', 'LeftHand', 'RightShoulder', 'RightArm', 'RightForeArm', 'RightHand', 'LeftToeBase', 'RightToeBase'):
    MAP[b] = 'mixamorig:' + b

def fcurves(act):
    if hasattr(act, 'fcurves') and len(act.fcurves): return list(act.fcurves)
    return [fc for l in getattr(act, 'layers', []) for s in l.strips for cb in s.channelbags for fc in cb.fcurves]

def flatten_hips(act, axes=(0, 2)):
    for fc in fcurves(act):
        if fc.data_path == 'pose.bones["Hips"].location' and fc.array_index in axes and len(fc.keyframe_points):
            v0 = fc.keyframe_points[0].co[1]
            for k in fc.keyframe_points: k.co[1] = v0; k.handle_left[1] = v0; k.handle_right[1] = v0

def dup_range(src, name, f0, f1):
    a = src.copy(); a.name = name
    for fc in fcurves(a):
        for i in reversed(range(len(fc.keyframe_points))):
            c = fc.keyframe_points[i].co[0]
            if c < f0 - 0.01 or c > f1 + 0.01: fc.keyframe_points.remove(fc.keyframe_points[i], fast=True)
        for k in fc.keyframe_points: k.co[0] -= f0; k.handle_left[0] -= f0; k.handle_right[0] -= f0
    return a

def sink_brows():
    # The sculpted fur brow ridges would poke through the animated 3D brows (godot/scripts/chars/hero_face.gd):
    # push them back into the forehead. Ellipses in rest-pose world metres (Blender axes: front = -Y).
    from mathutils import Vector
    for o in bpy.data.objects:
        if o.type != 'MESH' or not o.material_slots: continue
        mw = o.matrix_world; inv = mw.inverted()
        n = 0
        for v in o.data.vertices:
            w = mw @ v.co
            if w.y > -0.28: continue
            f = 0.0
            for cx in (-0.0925, 0.0925):
                d = ((w.x - cx) / 0.085) ** 2 + ((w.z - 1.4525) / 0.05) ** 2
                if d < 1.0: f = max(f, (1.0 - d) ** 0.6)
            if f > 0.0:
                v.co = inv @ (w + Vector((0, 0.03 * f, 0))); n += 1
        print('sunk brow verts', n)

def load(files):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=D + '/rigged.glb')
    for o in list(bpy.data.objects):
        if o.type not in ('ARMATURE', 'MESH') or (o.type == 'MESH' and not o.material_slots): bpy.data.objects.remove(o)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    sink_brows()
    base = set(bpy.data.actions)
    for f in files:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=D + '/' + f)
        for o in set(bpy.data.objects) - before: bpy.data.objects.remove(o)
    for a in base:
        if a.name in bpy.data.actions: bpy.data.actions.remove(a)
    return arm

def finish(arm, out, keep_mesh=True, gun=True):
    A = bpy.data.actions
    for a in A: a.use_fake_user = True
    if gun:
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode='EDIT')
        eb = arm.data.edit_bones; hand = eb['RightHand']
        g = eb.new('gun'); g.parent = hand
        g.head = hand.head + (hand.tail - hand.head).normalized() * 10.0   # Meshy's hand tail is ~37 m long: use a fixed 10 cm
        g.tail = g.head + (hand.tail - hand.head).normalized() * 12.0; g.roll = hand.roll; g.use_deform = False
        bpy.ops.object.mode_set(mode='OBJECT')
    for a in A:
        for fc in fcurves(a):
            for o, n in MAP.items():
                key = 'pose.bones["%s"]' % o
                if fc.data_path.startswith(key + '.'): fc.data_path = fc.data_path.replace(key, 'pose.bones["%s"]' % n); break
    for o, n in MAP.items():
        b = arm.data.bones.get(o)
        if b: b.name = n
    arm.name = 'Vesk'
    if not keep_mesh:
        for o in list(bpy.data.objects):
            if o.type == 'MESH': bpy.data.objects.remove(o)
    print('final', out, sorted((a.name, tuple(round(x) for x in a.frame_range)) for a in A))
    arm.animation_data_create(); arm.animation_data.action = None
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animation_mode='ACTIONS', export_force_sampling=True,
                              export_anim_single_armature=True, export_skins=True)

# after building, run art/meshy/hero_dome_fix_gun.py on both glbs (drops sampled gun tracks so clips keep the palm rest)
# and art/meshy/hero_dome_fix_weights.py on hero_dome.glb (turbine jetpack skinned to the chest, not the arms)
# 1) the model with its gameplay clips (same renames and trims as build_vesk.py)
arm = load(['anim_set1.glb', 'anim_set2.glb'])
A = bpy.data.actions
names = {'Idle_3': 'idle', 'run_fast_3_inplace': 'run', 'Regular_Jump': 'jump_full', 'Fall1': 'fall', 'Lean_Forward_Sprint': 'dash',
         'Jump_with_Arms_Open': 'glide_full', 'Stand_on_Pole_and_Balance': 'grind', 'Rope_Hang_Idle': 'swing', 'Heavy_Hammer_Swing': 'melee',
         'Hit_Reaction': 'hurt', 'Run_and_Shoot': 'run_shoot', 'Idle': 'idle_alt', 'Basic_Jump': 'jump_basic', 'Run_02': 'run_alt',
         'Lean_Forward_Sprint_inplace': 'dash_inplace'}
for o, n in names.items():
    if o in A: A[o].name = n
for n in ('jump_full', 'glide_full', 'jump_basic', 'run_alt', 'dash'): flatten_hips(A[n])
for n in ('jump_full', 'glide_full'): flatten_hips(A[n], (1,))
r = A['jump_full'].frame_range; dup_range(A['jump_full'], 'jump', r[0] + 8, r[0] + 22)
r = A['jump_basic'].frame_range; dup_range(A['jump_basic'], 'land', r[1] - 26, r[1] - 8)
r = A['glide_full'].frame_range; dup_range(A['glide_full'], 'glide', r[0] + 30, r[0] + 50)
for n in ('jump_full', 'glide_full', 'jump_basic', 'idle_alt'): A.remove(A[n])
finish(arm, OUT + '/hero_dome_raw.glb')

# 2) cutscene acting clips, animation only (vesk_actor.gd copies them in by track path)
arm = load(['anim_cs0.glb', 'anim_cs1.glb'])
A = bpy.data.actions
NAMES = [('chair_sit_idle', 'cs_sit'), ('sit_and_drink', 'cs_sit_drink'), ('sit_to_stand', 'cs_sit_stand'),
         ('arms_crossed', 'cs_sit_arms'), ('hands_open', 'cs_talk'), ('right_hand_open', 'cs_talk2'),
         ('talking_angry', 'cs_talk_angry'), ('shrug', 'cs_shrug'), ('headache', 'cs_facepalm'),
         ('confused_scratch', 'cs_scratch'), ('wave_one_hand', 'cs_wave'), ('call_gesture', 'cs_beckon'),
         ('listening', 'cs_listen'), ('angry_stomp', 'cs_stomp'), ('stand_and_drink', 'cs_drink'),
         ('agree', 'cs_nod'), ('dumbfounded', 'cs_look_around')]
for a in list(A):
    low = a.name.lower()
    for k, n in NAMES:
        if k in low: a.name = n; break
    else: A.remove(a)
for a in A:
    if not a.name.startswith('cs_sit'): flatten_hips(a)
finish(arm, OUT + '/hero_dome_cs_anims.glb', keep_mesh=False)
