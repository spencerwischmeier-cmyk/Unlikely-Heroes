"""model54 phone pass: the Meshy bots/citizens re-exported at a phone triangle budget (same hierarchy, same textures).
   python3 -I art/meshy/build_model54.py -- <name>...      (pip bpy)
Each mesh is decimated with the collapse modifier (UV seams kept, skin weights follow); node names, empties, the
rig and the clips are untouched, so the game code that finds "ball", "cap", "wing_L" or plays "run" keeps working.
Output goes to godot/models/m54/ and is used unless the game runs with --no-model54 (scripts/chars/model54.gd)."""
import bpy, sys, os
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
M = os.path.join(ROOT, 'godot', 'models')
JOBS = {  # name: (source, target tris for the whole model)
    'roller': ('roller.glb', 9000), 'crew_roller': ('crew_roller.glb', 8500), 'hornet': ('hornet.glb', 8500),
    'cit_goat': ('citizens/cit_goat.glb', 5200), 'cit_bird': ('citizens/cit_bird.glb', 5200),
    'cit_frog': ('citizens/cit_frog.glb', 5200), 'cit_mole': ('citizens/cit_mole.glb', 5200),
}
def run(name):
    src, target = JOBS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(M, src))
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    total = sum(len(o.data.polygons) for o in meshes)
    for o in meshes:
        if len(o.data.polygons) < 600: continue
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new('d', 'DECIMATE'); m.decimate_type = 'COLLAPSE'; m.ratio = min(1.0, target / total)
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier='d')
    after = sum(len(o.data.polygons) for o in meshes)
    out = os.path.join(M, 'm54', f'{name}.glb')
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_image_format='AUTO',
                              export_cameras=False, export_lights=False, export_apply=False,
                              export_animations=True, export_skins=True)
    print(name, total, '->', after, 'tris', os.path.getsize(out) // 1024, 'KB')
if __name__ == '__main__':
    for n in sys.argv[sys.argv.index('--') + 1:]: run(n)
