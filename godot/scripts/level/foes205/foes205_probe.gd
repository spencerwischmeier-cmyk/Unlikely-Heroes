extends Node
## foes205 dev probe (`--foes205-probe`, with --no-title --no-cutscenes --enemy-test=zone --story-from=<zone> --et-bot):
## how every hit and death on the level 1 bots reads, in a real fight with the autoplayer. For each hit (Game.bot_hit):
## the bot's kind, distance from the camera, on screen or not, its size on a 1080p screen, whether it has anything that
## flashes (flash materials / eyes), the knock it got, and which sounds fired in that frame and the next (Snd.last); for a
## 3D sound the level it reaches the camera at (its distance attenuation). For each death: the sounds in the next 2.5 s and
## whether it was on screen. Prints a table per kind and distance band, then the list of weak hits. Dev only.
const HIT_SND := ["bolt_hit", "melee_hit", "seeker_hit", "slam_impact", "impact_metal", "plated_tink", "armor_tink", "lobber_bounce",
	"armor_crack", "blaster_snap"]
var hits: Array = []
var deaths: Array = []
var prev := {}
var pend: Array = []          # [frame, rec]
var dpend: Array = []
var t := 0.0
var cam: Camera3D

func _ready() -> void:
	process_priority = 2000
	Game.bot_hit.connect(_on_hit)
	Game.bot_killed.connect(_on_kill)
	get_tree().root.tree_exiting.connect(_report)

func _kind(b: Node) -> String:
	var k: String = b.kind() if b.has_method("kind") else "?"
	if b.get("plated") == true and float(b.get("armor")) > 0.0: k = "plated"
	return k

func _view(p: Vector3) -> Dictionary:
	cam = get_viewport().get_camera_3d()
	if cam == null: return {d = 0.0, on = false, px = 0.0}
	var d := cam.global_position.distance_to(p)
	var on := not cam.is_position_behind(p)
	if on:
		var s := cam.unproject_position(p) / get_viewport().get_visible_rect().size
		on = s.x > 0.0 and s.x < 1.0 and s.y > 0.0 and s.y < 1.0
	var px := 1080.0 * 1.0 / (2.0 * maxf(d, 0.1) * tan(deg_to_rad(cam.fov) * 0.5))   # a 1 m bot, in pixels tall at 1080p
	return {d = d, on = on, px = px}

var _cov := {}
func _coverage(bot: Node) -> void:
	var k := _kind(bot)
	if _cov.has(k): return
	var fm: Array = bot.get("flash_mats") if bot.get("flash_mats") != null else []
	var tot := 0; var fl := 0; var other := []
	var stack: Array = [bot]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).visible:
			var mi := n as MeshInstance3D
			for si in mi.mesh.get_surface_count():
				var m := mi.get_active_material(si)
				tot += 1
				if m in fm: fl += 1
				elif not (m is BaseMaterial3D and (m as BaseMaterial3D).emission_enabled):
					var sz := mi.get_aabb().size * mi.global_transform.basis.get_scale()
					other.append("%s<%s %s %.2fx%.2fx%.2f vis%s a%.2f" % [bot.get_path_to(mi), mi.mesh.get_class(), (m as BaseMaterial3D).albedo_color.to_html(false) if m is BaseMaterial3D else "?", sz.x, sz.y, sz.z, mi.is_visible_in_tree(), (m as BaseMaterial3D).albedo_color.a if m is BaseMaterial3D else 1.0])
	_cov[k] = true
	print("[f205] flash cover %s: %d of %d surfaces flash" % [k, fl, tot])
	for o in other: print("[f205]    no flash: ", o)

func _on_hit(bot: Node, amount: float) -> void:
	if not is_instance_valid(bot) or not bot is Node3D: return
	_coverage(bot)
	var c: Vector3 = bot.center() if bot.has_method("center") else (bot as Node3D).global_position
	var v := _view(c)
	var rec := {t = t, kind = _kind(bot), amt = amount, d = v.d, on = v.on, px = v.px, fl = (bot.get("flash_mats") as Array).size() if bot.get("flash_mats") != null else 0,
		eyes = (bot.get("eyes") as Array).size() if bot.get("eyes") != null else 0, snd = [], vel0 = (bot.get("velocity") as Vector3) if bot.get("velocity") != null else Vector3.ZERO, pos = c, bot = bot}
	pend.append([Engine.get_process_frames() + 1, rec])

func _on_kill(bot: Node, pos: Vector3, _k: String) -> void:
	var v := _view(pos)
	dpend.append({t = t, kind = _kind(bot) if is_instance_valid(bot) else _k, d = v.d, on = v.on, snd = [], pos = pos})

func _heard(name_: String, pos: Vector3) -> float:
	# rough level at the camera for a 3D one-shot of Snd's pool (unit 8 m, inverse distance) relative to its own db
	if cam == null: return 0.0
	var d := cam.global_position.distance_to(pos)
	return 20.0 * log(8.0 / maxf(d, 8.0)) / log(10.0)

func _process(dt: float) -> void:
	t += dt
	var last: Dictionary = Snd.get("last")
	var now := Time.get_ticks_msec() / 1000.0
	var fresh: Array = []
	for k in last:
		if float(last[k]) > float(prev.get(k, -99.0)) and now - float(last[k]) < 0.25: fresh.append(String(k))
	var keep: Array = []
	for e in pend:
		var rec: Dictionary = e[1]
		for f in fresh: if not f in rec.snd: rec.snd.append(f)
		if Engine.get_process_frames() >= int(e[0]):
			var b = rec.bot
			if is_instance_valid(b) and b.get("velocity") != null: rec.knock = ((b.velocity as Vector3) - (rec.vel0 as Vector3)).length()
			else: rec.knock = -1.0
			rec.erase("bot")
			hits.append(rec)
		else: keep.append(e)
	pend = keep
	for dd in dpend:
		if t - float(dd.t) < 2.5:
			for f in fresh: if not f in dd.snd: dd.snd.append(f)
		elif not dd.has("done"):
			dd.done = true; deaths.append(dd)
	dpend = dpend.filter(func(x): return not x.has("done"))
	prev = last.duplicate()

func _band(d: float) -> String:
	return "near<10" if d < 10.0 else ("mid10-20" if d < 20.0 else "far20+")

func _report() -> void:
	for dd in dpend: deaths.append(dd)
	var tab := {}
	for h in hits:
		var key := "%s %s" % [h.kind, _band(h.d)]
		if not tab.has(key): tab[key] = {n = 0, on = 0, snd = 0, snd2d = 0, fl0 = 0, knock = 0.0, px = 0.0}
		var r: Dictionary = tab[key]
		r.n += 1
		if h.on: r.on += 1
		var hs: Array = (h.snd as Array).filter(func(s): return s in HIT_SND or String(s).begins_with("hr_"))
		if not hs.is_empty(): r.snd += 1
		if "melee_hit" in hs or "blaster_snap" in hs: r.snd2d += 1
		if int(h.fl) == 0 and int(h.eyes) == 0: r.fl0 += 1
		r.knock += maxf(float(h.get("knock", 0.0)), 0.0); r.px += float(h.px)
	print("[f205] kind band          hits  onscr  w/sound  2d  noflash  knock  px(1m)")
	var keys := tab.keys(); keys.sort()
	for k in keys:
		var r: Dictionary = tab[k]
		print("[f205] %-22s %5d %6d %8d %3d %8d %6.2f %7.0f" % [k, r.n, r.on, r.snd, r.snd2d, r.fl0, r.knock / r.n, r.px / r.n])
	var sil := 0
	for h in hits:
		var hs: Array = (h.snd as Array).filter(func(s): return s in HIT_SND or String(s).begins_with("hr_"))
		if hs.is_empty():
			sil += 1
			if sil <= 12: print("[f205]   silent hit: %s %.1f m amt %.1f sounds %s" % [h.kind, h.d, h.amt, h.snd])
	print("[f205] hits %d, silent %d" % [hits.size(), sil])
	var freq := {}
	var busy := 0
	for i in hits.size():
		var h: Dictionary = hits[i]
		for s_ in h.snd: freq["%s:%s" % [h.kind, s_]] = int(freq.get("%s:%s" % [h.kind, s_], 0)) + 1
		if i > 0 and float(h.t) - float(hits[i - 1].t) < 0.12: busy += 1
	var fk := freq.keys(); fk.sort()
	for k in fk: print("[f205]   snd %-34s %d" % [k, freq[k]])
	print("[f205] hits within 0.12 s of the previous: %d" % busy)
	var dt_ := {}
	for d in deaths:
		var k: String = d.kind
		if not dt_.has(k): dt_[k] = {n = 0, on = 0, brk = 0, far = 0}
		dt_[k].n += 1
		if d.on: dt_[k].on += 1
		if d.d > 20.0: dt_[k].far += 1
		if (d.snd as Array).any(func(s): return s in ["chars_bot_break", "explode_small"] or String(s).begins_with("hr_")): dt_[k].brk += 1
	for k in dt_: print("[f205] deaths %-12s %d  on screen %d  with break sound %d  far(20+) %d" % [k, dt_[k].n, dt_[k].on, dt_[k].brk, dt_[k].far])
	for d in deaths:
		if not (d.snd as Array).any(func(s): return s in ["chars_bot_break", "explode_small"] or String(s).begins_with("hr_")):
			print("[f205]   quiet death: %s %.1f m sounds %s" % [d.kind, d.d, d.snd])
