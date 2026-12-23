extends Node
## occl363 logger (`--occl363-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --fixed-fps 60;
## add --no-occl363 for the before). Parks Vesk (and snaps the camera) at three spots in every story zone (the
## centre and either side), waits 2 s, then lists every 3D world sound the listener can hear there: its estimated
## level at the ear (volume, unit size and inverse-distance roll-off), whether the line to it is blocked (the same
## centre + two side rays the pass uses, cast here on their own), and which bus it plays on.
##   THROUGH  blocked (partly or fully) and still on its plain bus: heard at full clarity through the wall
##   MUFFLED  blocked and on a muffle bus (occl363)
##   OVER     on a muffle bus with a clear line (should not happen once settled)
##   CLEAR    a clear line, plain bus
## Also per spot: audio_space's cover value (roofs overhead; one extra spot per zone is under a roof, found on a 6 m grid), and the frame's process time (paired CPU cost:
## start the before and after runs together). `--occl363-only=zone,zone` limits zones; `--occl363-test` passes when
## under 1% of blocked sounds are fully blocked and THROUGH, under 2% of audible ones are OVER (moving sources caught
## between checks), and no enemy warning went past "lite".
const FL := preload("res://scripts/level/flake265/flake265.gd")
const O := preload("res://scripts/level/occl363/occl363.gd")
const AUDIBLE := -42.0

var out := ""
var only: PackedStringArray = []
var rows: Array = []
var counts := { CLEAR = 0, THROUGH = 0, THROUGH_FULL = 0, MUFFLED = 0, OVER = 0, WARN_HEAVY = 0 }
var proc: Array = []
var spots := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--occl363-probe="): out = a.substr(16)
		if a.begins_with("--occl363-only="): only = a.substr(15).split(",")
	_run.call_deferred()

func _run() -> void:
	while Engine.get_physics_frames() < 14 * Engine.physics_ticks_per_second:
		if not await FL.frame(self, true): return
	var L = Game.level
	var pl: Node3D = Game.player
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	for z in L.zones:
		if not only.is_empty() and not only.has(String(z.id)): continue
		var r: Rect2 = z.rect
		var c := r.get_center()
		for dx in [0.0, -0.3, 0.3]:
			var at := Vector3(c.x + r.size.x * dx, float(z.get("y", 0.0)) + 1.2, c.y)
			pl.global_position = at
			if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
			for i in 120:
				if not await FL.frame(self): return
				if i >= 60: proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			_check("%s%s" % [z.id, "" if dx == 0.0 else ("_w" if dx < 0.0 else "_e")])
		# a spot under a roof in this zone (under a deck, an awning, inside a shed or bay): does the space cue change?
		var under := _roofed(r, float(z.get("y", 0.0)))
		if under != Vector3.INF:
			pl.global_position = under + Vector3(0, 1.2, 0)
			if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
			for i in 120:
				if not await FL.frame(self): return
				if i >= 60: proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			_check("%s_roof" % z.id)
	_report()
	get_tree().quit(1 if _failed else 0)

func _check(spot: String) -> void:
	spots += 1
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ear := cam.global_position
	var space := cam.get_world_3d().direct_space_state
	var cover: float = float(Snd.director.cover) if Snd.director else -1.0
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		var a := p as AudioStreamPlayer3D
		if not a.playing or a.stream == null: continue
		var d := ear.distance_to(a.global_position)
		if a.max_distance > 0.0 and d > a.max_distance: continue
		var est := a.volume_db - 20.0 * log(maxf(d, a.unit_size) / a.unit_size) / log(10.0)
		if est < AUDIBLE: continue
		var bus := String(a.bus)
		if not (bus in ["World", "Amb"] or bus.ends_with("363L") or bus.ends_with("363H")): continue
		var lv := O.level(space, ear, a.global_position, O.own_body(a))
		var muff := bus.ends_with("363L") or bus.ends_with("363H")
		var kind := "CLEAR"
		if lv > 0 and not muff: kind = "THROUGH"
		elif lv > 0 and muff: kind = "MUFFLED"
		elif lv == 0 and muff: kind = "OVER"
		counts[kind] += 1
		if kind == "THROUGH" and lv == 2: counts.THROUGH_FULL += 1
		var nm := _name(a)
		var warn := false
		for w in preload("res://scripts/level/ears326/ears326.gd").WARN: if nm.begins_with(w): warn = true
		if warn and bus.ends_with("363H"): counts.WARN_HEAVY += 1
		if kind != "CLEAR":
			rows.append("%-8s %-16s %-26s blocked %d bus %-10s est %5.1f dB  %4.1f m  cover %.2f" % [kind, spot, nm.left(26), lv, bus, est, d, cover])
	rows.append("SPOT     %-16s cover %.2f" % [spot, cover])

## the first floor point (6 m grid) in the zone with a roof 2.5-9 m over it on at least 3 of audio_space's 5 cover rays
func _roofed(r: Rect2, y0: float) -> Vector3:
	var space := Game.player.get_world_3d().direct_space_state
	var x := r.position.x + 3.0
	while x < r.end.x:
		var z := r.position.y + 3.0
		while z < r.end.y:
			var dn := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 4.0, z), Vector3(x, y0 - 3.0, z), 1))
			if not dn.is_empty():
				var f: Vector3 = dn.position
				var hits := 0
				for rv in [Vector3(0, 1, 0), Vector3(0.45, 1, 0), Vector3(-0.45, 1, 0), Vector3(0, 1, 0.45), Vector3(0, 1, -0.45)]:
					var from := f + Vector3(0, 3.1, 0)
					var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (rv as Vector3).normalized() * 9.0, 1))
					if not h.is_empty() and (h.normal as Vector3).y < -0.3: hits += 1
				var room := space.intersect_ray(PhysicsRayQueryParameters3D.create(f + Vector3(0, 0.3, 0), f + Vector3(0, 2.4, 0), 1))
				if hits >= 3 and room.is_empty(): return f
			z += 6.0
		x += 6.0
	return Vector3.INF

func _name(a: AudioStreamPlayer3D) -> String:
	var k := String(a.get_meta("n", ""))
	if k != "": return k
	var rp := a.stream.resource_path.get_file().get_basename()
	return rp if rp != "" else "loop:" + String(a.get_parent().name)

var _failed := false
func _report() -> void:
	var s := 0.0
	for x in proc: s += float(x)
	var mean := s / maxf(1.0, proc.size())
	var own := ""
	if O.inst != null and is_instance_valid(O.inst) and O.inst.frames > 0:
		own = " | occl363 own %.3f ms/frame, %.1f rays/frame, %d bus changes" % [O.inst.cost_us / 1000.0 / O.inst.frames, float(O.inst.rays) / O.inst.frames, O.inst.changes]
	var summ := "[occl363] SUMMARY %s | spots %d | audible sounds: clear %d, THROUGH %d (fully blocked %d), MUFFLED %d, OVER %d, warnings heavy %d | process %.2f ms/frame%s" % [
		"ON" if O.ON else "OFF", spots, counts.CLEAR, counts.THROUGH, counts.THROUGH_FULL, counts.MUFFLED, counts.OVER, counts.WARN_HEAVY, mean, own]
	print(summ)
	if OS.get_cmdline_user_args().has("--occl363-test"):
		var bad: PackedStringArray = []
		# a snapshot catches a moving source (a ship 300 m out, a lift) between two checks now and then: allow 1-2%
		var blocked: int = counts.THROUGH + counts.MUFFLED
		var audible: int = blocked + counts.CLEAR + counts.OVER
		if counts.THROUGH_FULL * 100 > blocked: bad.append("%d of %d blocked heard clear" % [counts.THROUGH_FULL, blocked])
		if counts.OVER * 50 > audible: bad.append("%d of %d muffled with a clear line" % [counts.OVER, audible])
		if counts.WARN_HEAVY > 0: bad.append("%d warnings heavy" % counts.WARN_HEAVY)
		_failed = not bad.is_empty()
		var res := "[occl363] TEST %s %s" % ["PASS" if bad.is_empty() else "FAIL", ", ".join(bad)]
		print(res); summ = res + "\n" + summ
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string(summ + "\n" + "\n".join(rows) + "\n")
