extends RefCounted
## dodge464 (`--no-dodge464`, PC only): Dodger stays off the lens's line to an enemy that is attacking or telling.
## dodger235 gave Dodger a fight spot beside Vesk, inside the picture, and dodger_life keeps him out of the lens's
## sight line to Vesk and out of the crosshair ray. Nothing kept him off the line to a THREAT: a hornet aiming from
## above and behind Vesk's shoulder, its aim line, a fusing roller, the Chief revving, the crane's tell. Dodger flies
## at Vesk's head height a metre or so to his side, which is right where a hornet up and to that side shows on screen
## (hornet456 found 2 of its 5 weak hornet frames were Dodger's white shell in front of the hornet).
## clear(): for every threat (a bot the HUD counts as winding up: aiming, fusing, Chief rev, a shot in flight, the
## crane's tells) the goal is pushed out of a cone from the lens to the bot, as wide as the bot plus Dodger, and out of
## thin cones to three points of a hornet's aim line. It runs before dodger_life's own Vesk sight-line clear, so Vesk
## stays the first thing kept in view, and before the lens/face/wall clamps, so they all still win. dodger235's spot
## keeps him in the picture: the push is at most the threat's size, sideways to the line, on the side he's already on.
## Voice, ratings and eye colour are untouched; so is what any bot does.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-dodge464")
static var PC := not Device.phone()
const DR := 0.3 + 0.2            # Dodger's radius plus a margin
const LINE_R := 0.25             # an aim line point's own size

## the threats this frame: [world point, radius]
## strict: only what is attacking or telling right now (the logger's measure); otherwise every hornet counts too
static func threats(tree: SceneTree, strict := false) -> Array:
	var out: Array = []
	var hud: Node = Game.hud
	var list: Array = tree.get_nodes_in_group("bots")
	var boss := tree.get_first_node_in_group("boss")
	for b in list:
		if not is_instance_valid(b) or b.get("dead") or not (b is Node3D): continue
		# a hornet counts all the time, not just while it aims: Dodger flies at its height, and his spring takes ~0.25 s
		# to move, so waiting for the aim to start left him in front for the first part of the tell
		var hornet: bool = b.get("flier") == true
		if (strict or not hornet) and (hud == null or not hud.has_method("_winding_up") or not hud._winding_up(b)): continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var r: float = 0.5
		var hr = b.get("hull_r")
		if hr is float: r = maxf(r, hr + 0.15)
		out.append([c, r])
		if b.get("aiming") == true and b.get("aim_at") is Vector3:
			var to: Vector3 = b.get("aim_at")
			for f in [0.3, 0.55, 0.8]: out.append([c.lerp(to, f), LINE_R, c, to])
	if boss is Node3D and preload("res://scripts/level/boss439/boss439.gd").winding(boss):
		out.append([boss.call("center"), 1.6])
		var m: Node3D = boss.get("magnet")
		if m: out.append([m.global_position, 1.2])
	return out

## the follow goal, off every lens-to-threat line (called from dodger_life._goal, before its Vesk sight-line clear)
static func clear(life: Object, g: Vector3) -> Vector3:
	if not ON or not PC: return g
	var cam: Node3D = Game.cam
	if cam == null or cam.get("camera") == null: return g
	var c: Vector3 = (cam.camera as Camera3D).global_position
	var right: Vector3 = life.call("_right")
	var side: float = life.get("side")
	var inv := (cam.camera as Camera3D).global_transform.affine_inverse()
	var segs := {}
	for th in threats(Game.player.get_tree()):
		if (th as Array).size() > 2:                    # an aim line: once per line, as a whole segment (below)
			var key := str(th[2])
			if not segs.has(key): segs[key] = true; g = _off_segment(cam.camera as Camera3D, inv, g, th[2], th[3], right * side)
			continue
		var p: Vector3 = th[0]
		var s := p - c
		var l2 := s.length_squared()
		if l2 < 1.0: continue
		var u := (g - c).dot(s) / l2
		if u <= 0.05 or u >= 0.97: continue          # behind the lens, or beyond the threat (he doesn't hide it then)
		var cp := c + s * u
		var rad: float = DR + 0.05 + (float(th[1]) + 0.15) * u     # his size, plus the threat's as it looks at his depth
		var n := g - cp
		n = n - s * (n.dot(s) / l2)
		var dist := n.length()
		if dist < rad:
			if dist < 0.02: n = right * side
			g = cp + n.normalized() * rad
			stats.pushed += 1
	return g

## off an aim line as Dodger sees it from the lens: in the picture plane at his own depth, the part of the line that is
## further from the lens than he is; pushed straight out from the line, on the side he is on
static func _off_segment(cam: Camera3D, inv: Transform3D, g: Vector3, a: Vector3, b: Vector3, fallback: Vector3) -> Vector3:
	var gl := inv * g
	var zd := -gl.z
	if zd < 0.5: return g
	var al := inv * a; var bl := inv * b
	var za := -al.z; var zb := -bl.z
	if maxf(za, zb) <= zd + 0.3: return g               # the line is all in front of him: he can't hide it
	# clip to the part behind him
	if za < zd + 0.3: al = al.lerp(bl, clampf((zd + 0.3 - za) / maxf(zb - za, 0.001), 0.0, 1.0))
	elif zb < zd + 0.3: bl = bl.lerp(al, clampf((zd + 0.3 - zb) / maxf(za - zb, 0.001), 0.0, 1.0))
	if -al.z < 0.1 or -bl.z < 0.1: return g
	var pa := Vector2(al.x, al.y) / -al.z * zd
	var pb := Vector2(bl.x, bl.y) / -bl.z * zd
	var pg := Vector2(gl.x, gl.y)
	var ab := pb - pa
	var u := clampf((pg - pa).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	var q := pa + ab * u
	var n := pg - q
	var rad := DR + 0.05 + LINE_R
	if n.length() >= rad: return g
	if n.length() < 0.02:
		var fl := inv.basis * fallback
		n = Vector2(fl.x, fl.y) if Vector2(fl.x, fl.y).length() > 0.01 else Vector2(ab.y, -ab.x)
	var np := q + n.normalized() * rad
	stats.pushed += 1
	return cam.global_transform * Vector3(np.x, np.y, gl.z)

static var stats := { pushed = 0 }
