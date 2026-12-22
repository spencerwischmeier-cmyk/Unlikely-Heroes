extends RefCounted
## Skyharbor's gadget locks (locks36; the builder is scripts/level/gadget_locks.gd, the live part
## systems/gadget_locks.gd). The plan: "Earlier planets hold locked areas you can see that pay off later."
##   sky_vault  the Savings & Loan vault on the Dock Plaza's east side. The door gets a hasp bar and a padlock
##              with the Pulse Key's glyph (a heartbeat line); a barred window in the bank's north wall (beside
##              the HATS FOR HEADS stall) shows what is inside: the level's Pink Slip Page on a velvet plinth and
##              a tray of Chrome Nibs, under a warm lamp, with a wall of deposit boxes behind. Level 1 never opens
##              it (no Pulse Key until Dustvein Gulch); level 12 or any return does.
## The north wall keeps its collider: only its look is swapped for one with a window, so no route changes.
## `--no-locks36` leaves all of it out (the page then sits sealed in the vault as before).
## Debug: `--at=vault` (in front of the door), `--at=vault_window` (outside the window).

const GL := preload("res://scripts/level/gadget_locks.gd")
const M := preload("res://scripts/mats.gd")
const Vault574 := preload("res://scripts/level/trim530/vault574.gd")
const P40 := preload("res://scripts/perf40.gd")

const WIN_X := Vector2(17.6, 20.4)     # the window in the bank's north wall (z 37), x range
const WIN_Y := Vector2(0.95, 2.85)
const PLINTH := Vector3(19.0, 0.0, 38.75)
const DISPLAY_PAGE := Vector3(18.75, 1.35, 38.75)   # also where the page pickup drops once the vault is open

const QUIPS := [
	[["dodger", "A bank vault, sealed tight. And that slot wants a pulse, not a wrench. Security: nine out of ten.", "lk36_vault_1"],
		["vesk", "Not our money anyway.", "lk36_vault_1v"]],
	[["dodger", "Something pink in there. And shiny bits! We'll come back with the right gizmo.", "lk36_vault_2"]],
	[["dodger", "Still locked. Staring at it won't help. Trust me, I've tried.", "lk36_vault_3"]],
]

static func build(L) -> void:
	if not GL.on(): return
	var vd: Dictionary = L.vault_door
	var door := _find_door(L, vd.pos)
	var blockers: Array = []
	if door:
		for sb in door.find_children("*", "StaticBody3D", true, false):
			for cs in sb.get_children(): if cs is CollisionShape3D: blockers.append(cs)
	var display := _window_and_display(L)
	Vault574.sweep(L)
	# the page waits in the vault: it drops on the plinth once the door is open (systems/collectibles.gd)
	for s in L.pickup_spots:
		if s.kind == "page" and s.id == "p1": s["lock"] = "sky_vault"; s.pos = DISPLAY_PAGE
	var front := Vector3(sin(vd.yaw), 0, cos(vd.yaw))
	var lock := GL.place(L, { id = "sky_vault", gadget = "pulse_key", kind = "door", pos = vd.pos + front * 0.66, yaw = vd.yaw,
		size = Vector2(2.7, 3.0), lift = 1.42, door = door, hinge = 1, blockers = blockers, display = display,
		rewards = [{ kind = "page", id = "p1" }, { kind = "nibs", n = 3 }], quips = QUIPS, near = 6.5, pad_scale = 1.45 })
	if door: preload("res://scripts/level/g659/g659.gd").with(door.find_children("*", "MeshInstance3D", true, false).front(), [lock])   # g659: the camera hides the lock with its door
	L.debug_spots["vault"] = [vd.pos + front * 5.5 + Vector3(0, 0.1, 0), vd.yaw + PI]
	L.debug_spots["vault_window"] = [Vector3(20.0, 0.1, 32.0), -0.12]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at=") and L.debug_spots.has(a.substr(5)) and a.substr(5).begins_with("vault"):
			L.start_pos = L.debug_spots[a.substr(5)][0]; L.start_yaw = L.debug_spots[a.substr(5)][1]

static func _find_door(L, pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 2.5
	for c in L.get_children():
		if c is Node3D and String(c.name).begins_with("bank_vault_door"):
			var d: float = (c as Node3D).global_position.distance_to(pos)
			if d < bd: bd = d; best = c
	return best

## swaps the north wall's look for one with a barred window and builds what is seen through it; returns the
## nodes to hide once the vault is open (the still page on the plinth)
static func _window_and_display(L) -> Array:
	var wall: MeshInstance3D = null
	for c in L.get_children():
		if c is MeshInstance3D and c.mesh is BoxMesh and (c.position - Vector3(16, 2.25, 37)).length() < 0.2 \
				and ((c.mesh as BoxMesh).size - Vector3(10, 4.5, 0.5)).length() < 0.05:
			wall = c; break
	var root := Node3D.new(); root.name = "VaultWindow"; L.add_child(root)
	if wall:
		var wm: Material = wall.material_override
		wall.visible = false   # its StaticBody stays: the wall still stops Vesk (and bots and shots) as before
		var x0 := 11.0; var x1 := 21.0; var h := 4.5
		_piece(root, Vector3((x0 + WIN_X.x) / 2, h / 2, 37), Vector3(WIN_X.x - x0, h, 0.5), wm)
		_piece(root, Vector3((WIN_X.y + x1) / 2, h / 2, 37), Vector3(x1 - WIN_X.y, h, 0.5), wm)
		_piece(root, Vector3((WIN_X.x + WIN_X.y) / 2, WIN_Y.x / 2, 37), Vector3(WIN_X.y - WIN_X.x, WIN_Y.x, 0.5), wm)
		_piece(root, Vector3((WIN_X.x + WIN_X.y) / 2, (WIN_Y.y + h) / 2, 37), Vector3(WIN_X.y - WIN_X.x, h - WIN_Y.y, 0.5), wm)
	var cx := (WIN_X.x + WIN_X.y) / 2; var cy := (WIN_Y.x + WIN_Y.y) / 2
	var brass := M.brass(); var steel: Material = GL.material("steel"); var dark: Material = GL.material("dark")
	# a brass frame, a sill and heavy bars
	_piece(root, Vector3(cx, WIN_Y.x - 0.06, 36.68), Vector3(WIN_X.y - WIN_X.x + 0.4, 0.14, 0.32), brass, "sill")
	_piece(root, Vector3(cx, WIN_Y.y + 0.06, 36.7), Vector3(WIN_X.y - WIN_X.x + 0.3, 0.14, 0.2), brass, "frame")
	for x in [WIN_X.x - 0.07, WIN_X.y + 0.07]: _piece(root, Vector3(x, cy, 36.7), Vector3(0.14, WIN_Y.y - WIN_Y.x + 0.26, 0.2), brass, "frame")
	for i in 6:
		var x := lerpf(WIN_X.x, WIN_X.y, (i + 1) / 7.0)
		var bar := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = 0.04; cm.bottom_radius = 0.04; cm.height = WIN_Y.y - WIN_Y.x; cm.radial_segments = 8; cm.rings = 1
		var shaped := Vault574.shape("bar", Vector3(0.08, cm.height, 0.08))
		bar.mesh = shaped if shaped else cm; bar.material_override = steel; bar.position = Vector3(x, cy, 36.9); root.add_child(bar)
	_piece(root, Vector3(cx, cy, 36.9), Vector3(WIN_X.y - WIN_X.x, 0.07, 0.07), steel, "strap")
	# inside: a velvet plinth with the page on a little brass easel, a tray of Chrome Nibs beside it
	var velvet := M.cloth(Color(0.55, 0.08, 0.14))
	_piece(root, PLINTH + Vector3(0, 0.5, 0), Vector3(1.4, 1.0, 0.8), dark, "plinth")
	_piece(root, PLINTH + Vector3(0, 1.02, 0), Vector3(1.46, 0.05, 0.86), velvet, "velvet")
	_piece(root, DISPLAY_PAGE + Vector3(0, -0.28, 0.1), Vector3(0.06, 0.12, 0.06), brass, "easel")
	var page := Node3D.new(); page.name = "VaultPage"; page.position = DISPLAY_PAGE; page.rotation = Vector3(-0.2, PI, 0.12); root.add_child(page)
	var q := QuadMesh.new(); q.size = Vector2(0.45, 0.6)
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(1.0, 0.62, 0.78); pm.roughness = 0.7
	pm.emission_enabled = true; pm.emission = Color(1.0, 0.4, 0.65); pm.emission_energy_multiplier = 0.9; pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pq := MeshInstance3D.new(); pq.mesh = q; pq.material_override = pm; page.add_child(pq); Vault574.page(pq)
	var lines := M.std(Color(0.5, 0.15, 0.3), 0.0, 0.9)
	for k in 4:
		_piece(page, Vector3(-0.025 if k == 3 else 0.0, 0.17 - k * 0.1, 0.004), Vector3(0.3 - (0.1 if k == 3 else 0.0), 0.025, 0.004), lines)
	var nibs := Node3D.new(); nibs.name = "VaultNibs"; nibs.position = PLINTH + Vector3(0.38, 1.06, 0.05); root.add_child(nibs)
	_piece(nibs, Vector3(0, 0.02, 0), Vector3(0.42, 0.04, 0.3), brass, "tray")
	var nib_mesh := PrismMesh.new(); nib_mesh.size = Vector3(0.07, 0.2, 0.03)
	var nib_shape := Vault574.shape("nib", nib_mesh.size)
	var chrome := M.chrome(Color(0.9, 0.93, 0.98))
	for k in 3:
		var n := MeshInstance3D.new(); n.mesh = nib_shape if nib_shape else nib_mesh; n.material_override = chrome
		n.position = Vector3(-0.12 + k * 0.12, 0.07, 0.0); n.rotation = Vector3(PI / 2, 0.3 * (k - 1), 0); nibs.add_child(n)
	# the back wall: rows of brass deposit boxes catching the lamp
	_piece(root, Vector3(16, 1.9, 44.62), Vector3(9.4, 3.4, 0.25), dark)
	for r in 3:
		for k in 7:
			_piece(root, Vector3(12.4 + k * 1.2, 0.85 + r * 1.05, 44.46), Vector3(1.05, 0.9, 0.06), brass, "box")
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.82, 0.55); lamp.light_energy = 1.4
	lamp.omni_range = 7.0; lamp.position = Vector3(18.5, 3.6, 40.0); lamp.shadow_enabled = false
	root.add_child(lamp)
	if P40.phone():
		# perf40: the page and the nib tray are one mesh per material each, and the lamp lights the vault's own
		# pieces only (it reached through the bank wall onto the plaza's merged batches: one more draw each)
		(func():
			if is_instance_valid(root): P40.merge_meshes(page); P40.merge_meshes(nibs); P40.light_only(lamp, root)).call_deferred()
	return [page, nibs]

static func _piece(parent: Node3D, pos: Vector3, size: Vector3, m: Material, shape := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size
	var shaped := Vault574.shape(shape, size)      # vault574: PC
	mi.mesh = shaped if shaped else b; mi.material_override = m; mi.position = pos
	parent.add_child(mi)
	return mi
