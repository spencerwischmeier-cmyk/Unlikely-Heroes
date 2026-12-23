extends RefCounted
## f755: engine errors (not script errors) that were logged on every load. `--no-f755` puts the old calls back.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f755")

## A copy of `mm`. MultiMesh.duplicate() copies the buffer too, and headless keeps none: the engine logs
## "Cannot set a buffer on a Multimesh that is a different size" for each copy. There the copy is made without one.
static func copy(mm: MultiMesh) -> MultiMesh:
	if not ON or DisplayServer.get_name() != "headless": return mm.duplicate() as MultiMesh
	var c := MultiMesh.new(); c.transform_format = mm.transform_format; c.use_colors = mm.use_colors; c.use_custom_data = mm.use_custom_data
	c.instance_count = mm.instance_count; c.visible_instance_count = mm.visible_instance_count; c.mesh = mm.mesh; c.custom_aabb = mm.custom_aabb
	return c

## `st`'s arrays with an index. A tool that holds nothing gives none back: indexing it logs "index_array.is_empty()".
static func arrays(st: SurfaceTool) -> Array:
	var a := st.commit_to_arrays() if ON else []
	if ON and (a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_VERTEX].is_empty()): return a
	st.index()
	return st.commit_to_arrays()

## What `vp` last drew, null when nothing is drawn (headless: asking for it logs 'Parameter "t" is null').
static func frame(vp: Viewport) -> Image:
	return null if ON and DisplayServer.get_name() == "headless" else vp.get_texture().get_image()
