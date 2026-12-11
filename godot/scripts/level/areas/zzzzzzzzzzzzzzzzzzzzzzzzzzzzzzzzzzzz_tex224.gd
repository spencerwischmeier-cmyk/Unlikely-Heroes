extends RefCounted
## tex224: PC texture filtering pass. Anisotropic filtering goes from 8x (look99) to 16x on the PC tier so floors, walls and
## posters seen at a grazing angle stay sharp. Phone/web keep look99's 4x. The sibling import change (mipmaps on the yard
## posters/banner and the story30 notices, which had none and shimmered at an angle) lives in the .import files
## (tools/tex224_imports.py) and cannot be toggled at runtime. `--no-tex224` leaves the 16x out. `--tex224-stats` prints
## the GPU texture memory. No geometry, lights or instance uniforms.
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--tex224-shots="):
			var sh: Node = load("res://scripts/level/tex224/tex224_shots.gd").new(); sh.name = "Tex224Shots"; L.add_child(sh)
	if args.has("--no-tex224") or Device.phone(): return
	L.get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	if args.has("--tex224-stats"):
		print("[tex224] aniso 16x, texture mem ", snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1), " MB")
