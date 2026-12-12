extends Node
## prompt291 probe (`--prompt291-probe[=tag]`, with --no-title --no-bots --no-cutscenes): every press-to-use prompt
## level 1 has (the Gizmart kiosks' SHOP and the hook rings' SWING; everything else in the level is hit, ridden or
## stepped on, with no prompt) checked from many spots:
##   kiosks  a 0.5 m grid round each kiosk on its floor (front, sides, behind) and a floor above / below; Vesk is put
##           there for two frames and the HUD prompt read; a walk-in from 9 m (front and side), then a walk-out, logs
##           where it appears / goes; a key press (the shared E / L1) at a spot where a hook is also on offer
##   hooks   rings 3..18 m round every hook at 12 bearings, on every floor under that spot (ray casts down), facing the
##           hook and facing away, standing and running past; trav153's find() picks the target. A pick with no line of
##           sight from Vesk's chest / head to the ring is "through a wall" (a floor between: "from below"); a run
##           line past the hooks counts target flips (A->B->A inside 0.5 s)
##   glyphs  the key / button each prompt shows on keys, PS5 pad, after a keyboard rebind and a pad rebind, and the
##           NO HOOK IN REACH card's key; text fit of every prompt string at its HUD font
## Prints "[prompt291] ..." lines and a per-prompt table (user://prompt291_<tag>.tsv); quits.

const H153 := preload("res://scripts/level/trav153/trav153_hook.gd")
const Pad := preload("res://scripts/pad.gd")
const PCS := preload("res://scripts/pc_settings.gd")
const P291 := preload("res://scripts/level/prompt291/prompt291.gd")

var tag := "run"
var rows: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prompt291-probe="): tag = a.substr(18)
	_run.call_deferred()

func _w(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func _phys(n := 1) -> void:
	for i in n: await get_tree().physics_frame

func _giz() -> Node:
	return Game.main.get_node_or_null("Gizmart") if Game.main else null

func _ray(a: Vector3, b: Vector3, ex: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = ex
	q.collision_mask = 0xFFFFFFFF & ~P291.ZONE & ~P291.GUARD     # (invisible edge / railing guards are no wall to the eye)
	return Game.player.get_world_3d().direct_space_state.intersect_ray(q)

## floors (y) under xz between y_hi and y_lo, top first
func _floors(x: float, z: float, y_hi: float, y_lo: float) -> Array:
	var out: Array = []
	var y := y_hi
	var ex: Array = [Game.player.get_rid()]
	for i in 4:
		var h := _ray(Vector3(x, y, z), Vector3(x, y_lo, z), ex)
		if h.is_empty(): break
		var fy: float = h.position.y
		# room to stand: nothing within 1.7 m above the floor
		if _ray(Vector3(x, fy + 0.1, z), Vector3(x, fy + 1.8, z), ex).is_empty() and h.normal.y > 0.7: out.append(fy)
		y = fy - 0.3
		if h.collider is CollisionObject3D: ex.append((h.collider as CollisionObject3D).get_rid())
	return out

## line of sight from Vesk at `p` (chest and head) to `t`: true if either ray reaches within `slack` of it
func _los(p: Vector3, t: Vector3, slack := 0.7, hs: Array = [1.0, 1.6, 2.6]) -> bool:
	for hgt in hs:
		var a := p + Vector3(0, hgt, 0)
		var h := _ray(a, t, [Game.player.get_rid()])
		if h.is_empty() or (h.position as Vector3).distance_to(t) < slack: return true
	return false

func _who(h: Dictionary) -> String:
	var c: Node = h.collider
	var bits: Array = []
	var n := c
	for i in 3:
		if n == null: break
		bits.append(str(n.name)); n = n.get_parent()
	var ext := ""
	for ch in c.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D: ext = str(((ch as CollisionShape3D).shape as BoxShape3D).size.snapped(Vector3.ONE * 0.1))
	return "/".join(bits) + " " + ext

func _put(p: Vector3, yaw: float, vel := Vector3.ZERO) -> void:
	var pl := Game.player
	pl.global_position = p; pl.velocity = vel; pl.face_yaw = yaw
	if Game.cam and "yaw" in Game.cam: Game.cam.yaw = yaw + PI     # (the camera behind him, looking his way)

func _run() -> void:
	await _w(4.0)
	Game.input_locked = false
	var pl := Game.player
	pl.set_physics_process(false)     # (placed by hand; find() and the shop read the spot)
	print("[prompt291] probe start (tag %s): %d hooks, %d kiosks" % [tag, Game.level.hooks.size(), _giz().kiosks.size() if _giz() else 0])
	await _kiosks()
	await _kiosk_walks()
	_hooks()
	_flips()
	_glyphs()
	_write()
	print("[prompt291] DONE")
	get_tree().quit(0)

# ---------------------------------------------------------------- kiosks
func _kiosks() -> void:
	var g := _giz()
	if g == null: return
	for i in g.kiosks.size():
		var k: Dictionary = g.kiosks[i]
		var kp: Vector3 = (k.node as Node3D).global_position
		var yaw: float = float(k.spot.get("yaw", 0.0))
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var side := Vector3(fwd.z, 0, -fwd.x)
		var st := { shown = 0, front = 0, side = 0, behind = 0, wall = 0, above = 0, hook_too = 0, far = 0.0, spots = 0 }
		for gx in range(-10, 11):
			for gz in range(-10, 11):
				var xz: Vector3 = kp + side * gx * 0.4 + fwd * gz * 0.4
				for fy in _floors(xz.x, xz.z, kp.y + 6.0, kp.y - 6.0):
					var p := Vector3(xz.x, fy, xz.z)
					var to_k := kp - p
					_put(p, atan2(to_k.x, to_k.z))
					await get_tree().process_frame; await get_tree().process_frame
					st.spots += 1
					if g.near != i: continue
					st.shown += 1
					var rel := p - kp
					var along := rel.dot(fwd)
					var dy: float = fy - kp.y
					if absf(dy) > 1.0: st.above += 1
					elif along < -0.2: st.behind += 1
					elif absf(rel.dot(side)) > absf(along): st.side += 1
					else: st.front += 1
					if not _los(p, kp + Vector3(0, 1.0, 0) + fwd * 0.6, 0.9, [1.0, 1.6]): st.wall += 1
					st.far = maxf(st.far, Vector2(rel.x, rel.z).length())
					if H153.find(Game.player, Game.level) != null: st.hook_too += 1
		var line := "kiosk %d at %s: prompt at %d of %d spots (front %d, side %d, BEHIND %d, other floor %d, no line of sight %d), up to %.1f m, a hook on offer too at %d" % [
			i, kp.snapped(Vector3.ONE * 0.1), st.shown, st.spots, st.front, st.side, st.behind, st.above, st.wall, st.far, st.hook_too]
		print("[prompt291] " + line)
		rows.append(["kiosk %d SHOP" % i, "shown %d/%d" % [st.shown, st.spots], "behind %d" % st.behind, "other floor %d" % st.above, "no LOS %d" % st.wall, "max %.1f m" % st.far, "hook too %d" % st.hook_too])

## walk-ins: Vesk runs at the kiosk from 9 m (front, then side) and back out; where the prompt comes and goes, flicker
func _kiosk_walks() -> void:
	var g := _giz()
	if g == null: return
	for i in g.kiosks.size():
		var k: Dictionary = g.kiosks[i]
		var kp: Vector3 = (k.node as Node3D).global_position
		var yaw: float = float(k.spot.get("yaw", 0.0))
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var side := Vector3(fwd.z, 0, -fwd.x)
		for dir_name in ["front", "side"]:
			var d: Vector3 = fwd if dir_name == "front" else side
			var start := kp + d * 9.0
			var fl := _floors(start.x, start.z, kp.y + 3.0, kp.y - 3.0)
			if fl.is_empty(): continue
			Game.player.global_position = Vector3(start.x, fl[0], start.z); Game.player.velocity = Vector3.ZERO
			var on_at := -1.0; var off_at := -1.0; var flips := 0; var was := false
			var pos := Vector3(start.x, fl[0], start.z)
			for f in 120:
				var to_k := kp - pos; to_k.y = 0
				var back := f >= 60
				var step := (-to_k if back else to_k).normalized() * 0.2      # 6 m/s at 30 Hz
				if not back and to_k.length() < 1.6: step = Vector3.ZERO
				pos += step
				var fl2 := _floors(pos.x, pos.z, pos.y + 1.0, pos.y - 2.0)
				if not fl2.is_empty(): pos.y = fl2[0]
				_put(pos, atan2(step.x, step.z) if step.length() > 0.01 else Game.player.face_yaw, step * 30.0)
				await get_tree().process_frame
				var now: bool = g.near == i
				if f == 59: print("[prompt291]   closest: %.1f m from the kiosk, %.2f m in front of it, dy %.2f, counter in sight %s, prompt %s" % [Vector2(pos.x - kp.x, pos.z - kp.z).length(), (pos - kp).dot(fwd), pos.y - (k.front as Vector3).y, P291.seen(pos, kp + Vector3(0, 1.0, 0) + fwd * 0.6, 0.9), now])
				if now != was:
					flips += 1
					var dist := Vector2(pos.x - kp.x, pos.z - kp.z).length()
					if now and on_at < 0: on_at = dist
					if not now: off_at = dist
				was = now
			print("[prompt291] kiosk %d walk-in from the %s: prompt on at %.1f m, off at %.1f m on the way out, %d changes" % [i, dir_name, on_at, off_at, flips])
			rows.append(["kiosk %d walk %s" % [i, dir_name], "on %.1f m" % on_at, "off %.1f m" % off_at, "changes %d" % flips])

# ---------------------------------------------------------------- hooks
func _hooks() -> void:
	var tot := { picks = 0, wall = 0, below = 0, away = 0, spots = 0 }
	var hs: Array = Game.level.hooks
	for hi in hs.size():
		var h: Node3D = hs[hi]
		if not is_instance_valid(h): continue
		var hp := h.global_position
		var st := { picks = 0, wall = 0, below = 0, away = 0, spots = 0, self_ = 0 }
		for r in [3.5, 6.0, 9.0, 12.0, 15.0, 17.0]:
			for b in 12:
				var an := TAU * b / 12.0
				var xz: Vector3 = hp + Vector3(cos(an), 0, sin(an)) * r
				for fy in _floors(xz.x, xz.z, hp.y + 0.5, hp.y - 22.0):
					var p := Vector3(xz.x, fy, xz.z)
					var to_h := hp - p
					st.spots += 1
					for facing in [true, false]:
						var yaw := atan2(to_h.x, to_h.z) + (0.0 if facing else PI)
						_put(p, yaw)
						H153._last = null
						var t := H153.find(Game.player, Game.level)
						if t != h: continue
						if not facing: st.away += 1; continue
						st.picks += 1
						if not _los(p, hp):
							# a floor between (the ring is above a deck Vesk stands under) or a wall
							var up := _ray(p + Vector3(0, 1.0, 0), Vector3(p.x, hp.y, p.z), [Game.player.get_rid()])
							if not up.is_empty() and (up.position as Vector3).y < hp.y - 0.5:
								st.below += 1
								print("[prompt291]   hook %d from a floor below at %s (%.1f m), ceiling %s at y %.1f" % [hi, p.snapped(Vector3.ONE * 0.1), p.distance_to(hp), _who(up), (up.position as Vector3).y])
							else:
								st.wall += 1
								var hit := _ray(p + Vector3(0, 2.6, 0), hp, [Game.player.get_rid()])
								print("[prompt291]   hook %d through a wall from %s (%.1f m): hit %s at %s" % [hi, p.snapped(Vector3.ONE * 0.1), p.distance_to(hp), _who(hit) if not hit.is_empty() else "-", (hit.position as Vector3).snapped(Vector3.ONE * 0.1) if not hit.is_empty() else Vector3.ZERO])
		for k in ["picks", "wall", "below", "away", "spots"]: tot[k] += st[k]
		var bad: bool = st.wall + st.below > 0
		print("[prompt291] hook %d at %s: target from %d spots (+%d facing away); through a wall %d, from a floor below %d%s" % [hi, hp.snapped(Vector3.ONE * 0.1), st.picks, st.away, st.wall, st.below, "  <-- " if bad else ""])
		rows.append(["hook %d SWING" % hi, "picks %d" % st.picks, "away %d" % st.away, "wall %d" % st.wall, "below %d" % st.below])
	print("[prompt291] hooks total: %d spots, %d picks, through walls %d, from below %d, facing away %d" % [tot.spots, tot.picks, tot.wall, tot.below, tot.away])
	rows.append(["hooks total", "picks %d" % tot.picks, "away %d" % tot.away, "wall %d" % tot.wall, "below %d" % tot.below])

## run lines at and past every hook (and between close pairs): the SWING target coming and going (on -> off -> on inside
## 0.5 s) or switching hooks A -> B -> A inside 0.5 s
func _flips() -> void:
	var hs: Array = Game.level.hooks
	var lines := 0; var changes := 0; var blinks := 0
	for i in hs.size():
		if not is_instance_valid(hs[i]): continue
		var hp: Vector3 = hs[i].global_position
		for b in 8:
			var an := TAU * b / 8.0
			var dir := -Vector3(cos(an), 0, sin(an))
			for off in [0.0, 2.5, 5.0]:
				var perp := Vector3(dir.z, 0, -dir.x)
				var o: Vector3 = hp - dir * 20.0 + perp * off
				var fl := _floors(o.x, o.z, hp.y - 1.0, hp.y - 16.0)
				if fl.is_empty(): continue
				lines += 1
				H153._last = null
				var hist: Array = []
				var prev = -1
				var y: float = fl[0]
				for s in 100:       # 20 m at 6 m/s
					var p := o + dir * (s * 0.2)
					var f2 := _floors(p.x, p.z, y + 1.0, y - 3.0)
					if f2.is_empty(): continue
					y = f2[0]
					_put(Vector3(p.x, y, p.z), atan2(dir.x, dir.z), dir * 6.0)
					var t := H153.find(Game.player, Game.level)
					var id: int = hs.find(t) if t != null else -1
					if id != prev:
						changes += 1
						hist.append([s, id])
						if hist.size() >= 3 and hist[-1][1] == hist[-3][1] and s - int(hist[-3][0]) <= 15: blinks += 1
					prev = id
	print("[prompt291] run lines at the hooks: %d lines, %d target changes, %d blinks (on-off-on or A-B-A inside 0.5 s)" % [lines, changes, blinks])
	rows.append(["hook run lines", "lines %d" % lines, "changes %d" % changes, "blinks %d" % blinks])

# ---------------------------------------------------------------- glyphs
func _hud_key(text: String, pad: bool) -> String:
	var label := text.strip_edges()
	var sp := label.find("  ")
	var key := ""
	if sp > 0 and sp <= 6: key = label.substr(0, sp)
	if key == "": return "(none: '%s' shown as text)" % label.substr(0, 12)
	if key == "E" and not pad: key = PCS.label("interact", "E")
	return key

func _glyphs() -> void:
	var g := _giz()
	var pl := Game.player
	var cases := [["keys", false], ["PS5 pad", true]]
	Pad.style = 1     # (PlayStation glyphs, as with a PS5 pad plugged in)
	var out: Array = []
	var saved_kb: Array = PCS.slots("hook").duplicate()
	for pass_ in ["default", "rebound"]:
		if pass_ == "rebound":
			PCS.bind("hook", 0, "k:%d" % KEY_F)
			Pad.pads["hook"] = "b:%d" % JOY_BUTTON_Y
		for c in cases:
			pl.using_pad = c[1]
			var shop := ""
			if g:
				# (what gizmart's _process builds)
				shop = P291.shop_key(c[1]) + "   SHOP AT GIZMART"
			var swing: String = (Pad.btn("hook") if c[1] else "E") + "   SWING"
			var miss: String = P291.miss_key(c[1])
			var want_kb := PCS.label("hook", "E")
			var want_pad := Pad.btn("hook")
			var want: String = want_pad if c[1] else want_kb
			var sk := _hud_key(shop, c[1]); var wk := _hud_key(swing, c[1])
			var line := "%s %s: SHOP key %s, SWING key %s, NO HOOK card key %s (bound: %s)" % [pass_, c[0], sk, wk, miss, want]
			var bad := sk != want or wk != want or miss != want
			print("[prompt291] glyph %s%s" % [line, "  <-- WRONG" if bad else ""])
			out.append(["glyph %s %s" % [pass_, c[0]], "SHOP %s" % sk, "SWING %s" % wk, "card %s" % miss, "bound %s" % want, "WRONG" if bad else "ok"])
	PCS.bind("hook", 0, saved_kb[0])
	Pad.pads.erase("hook")
	pl.using_pad = false
	rows.append_array(out)
	# text fit: the prompt strings at the HUD's font, in its 640 px strip
	var f: Font = Game.hud.head if Game.hud and "head" in Game.hud else null
	if f:
		for s in ["SHOP AT GIZMART", "SWING"]:
			var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 34 + 30 + 44
			print("[prompt291] fit '%s': %.0f px of 640" % [s, w])
			rows.append(["fit %s" % s, "%.0f/640 px" % w, "ok" if w <= 640 else "OVER"])

func _write() -> void:
	var f := FileAccess.open("user://prompt291_%s.tsv" % tag, FileAccess.WRITE)
	for r in rows: f.store_line("\t".join(r.map(func(x): return str(x))))
	print("[prompt291] table -> %s" % ProjectSettings.globalize_path("user://prompt291_%s.tsv" % tag))
