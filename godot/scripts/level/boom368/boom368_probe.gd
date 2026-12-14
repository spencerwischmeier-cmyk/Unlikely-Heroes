extends Node
## boom368 loudness logger (`--boom368-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture; NOT
## --fixed-fps: the sounds are timed in audio samples and the pass holds far hits in game time, so the game clock must
## run at the audio's pace). Add --no-boom368 for the before. `--boom368-only=zone,zone`, `--boom368-test`.
## In each story zone it stands at an OPEN, an ALLEY and an UNDER spot (windsnd365's spot finders) and fires every big
## hit through Snd.at (the game's own path, so every layer, occl363 and this pass apply), then reads the real mix
## from a capture and a spectrum analyzer at the end of the World bus (where every hit, its layers and the occl363 /
## boom368 buses land), and the whole mix's peak before the Master limiter (LIMIT). Music, Voice and
## the ambience bus are muted, and every player already sounding is paused, while it listens. Per hit:
##   peak    dBFS on the World bus; LIMIT = dB the Master limiter (pre-gain 2.5, ceiling -0.8) has to take off the whole mix
##   attack  ms from the Snd.at call to the first sample within 12 dB of the peak (the mixer's own latency included: the
##           shake / hit-stop / flash fire on the call frame, so this is how late the hit lands after them)
##   low     low-end index over the first 0.4 s: 30-120 Hz power against 30 Hz-8 kHz (analyzer band averages x band width;
##           relative, compare sounds and runs); high = the same for 2-8 kHz (less = darker)
##   tail    s from the loudest 23 ms to 24 dB under it (or 6 dB over the floor heard just before the hit)
##   late    energy 0.3-1.5 s after the loudest window against its first 0.3 s (dB): how much tail the space adds
## Near hits are 8 m in front of the camera; explode_big also at 40 and 75 m, crane_slam at 60 m; and two stacks
## (explode_big + crane_slam from two spots on one frame, two explode_big on one frame).
## `--boom368-test` checks what boom368 did with each hit, read off the hit itself: every near big hit rides a B368_ tail
## bus whose reverb is the picked space's SPACES row, the picked space is what its rule gives there (all three heard over
## 6+ spots), the trimmed files start at their trim (crate_break_2 is fired by name too), far hits are held d/343 s and
## get a lower cutoff. Measured, with room for the dummy driver's ~93 ms mix-block step: relay/crate within 120 ms of
## explode_big, slam low end, stack under 3 dB over one hit. Late tails are printed only.
## `--boom368-debug` lists what played during each hit.
const FL := preload("res://scripts/level/flake265/flake265.gd")
const B := preload("res://scripts/level/boom368/boom368.gd")
const W365 := preload("res://scripts/level/windsnd365/windsnd365.gd")
const WP := preload("res://scripts/level/windsnd365/windsnd365_probe.gd")
const NEAR := ["explode_big", "explode_small", "lobber_explode", "relay_destroy", "crane_slam", "boss_defeat", "quake_crash",
	"hz_volt_blast", "hz_cargo_crash", "slam_impact", "crate_break"]
const FAR := [["explode_big", 40.0], ["explode_big", 75.0], ["crane_slam", 60.0]]   # Snd's pool reaches 90 m
const LISTEN := 2.6
var TEST := OS.get_cmdline_user_args().has("--boom368-test")

var out := ""
var only: PackedStringArray = []
var rows: Array = []
var res: Array = []
var cap: AudioEffectCapture
var spec: AudioEffectSpectrumAnalyzerInstance
var got := 0                  # audio frames read so far
var buf := PackedFloat32Array()
var low_acc := [0.0, 0.0, 0.0]
var voices: Array = []
var wp: Node
var heard := {}
var _fr := 0
var dbg := OS.get_cmdline_user_args().has("--boom368-debug")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boom368-probe="): out = a.substr(16)
		if a.begins_with("--boom368-only="): only = a.substr(15).split(",")
	_run.call_deferred()

var mcap: AudioEffectCapture
var mpk := 0.0
func _taps() -> void:
	# the hits' own bus (World: every big hit, its layers, occl363's and boom368's buses send into it), at its end
	var w := AudioServer.get_bus_index("World")
	cap = AudioEffectCapture.new(); cap.buffer_length = 4.0
	var sa := AudioEffectSpectrumAnalyzer.new(); sa.buffer_length = 0.5; sa.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_2048
	var n := AudioServer.get_bus_effect_count(w)
	AudioServer.add_bus_effect(w, cap, n)
	AudioServer.add_bus_effect(w, sa, n + 1)
	spec = AudioServer.get_bus_effect_instance(w, n + 1) as AudioEffectSpectrumAnalyzerInstance
	# and the whole mix before the limiter (LIMIT)
	mcap = AudioEffectCapture.new(); mcap.buffer_length = 4.0
	AudioServer.add_bus_effect(0, mcap, 0)
	for b in ["Music", "Voice", "Amb"]:
		var i := AudioServer.get_bus_index(b)
		if i >= 0: AudioServer.set_bus_mute(i, true)

func _pull() -> void:
	var m := mcap.get_frames_available()
	if m > 0:
		for v in mcap.get_buffer(m): mpk = maxf(mpk, maxf(absf(v.x), absf(v.y)))
	var n := cap.get_frames_available()
	if n <= 0: return
	var f := cap.get_buffer(n)
	for v in f: buf.append(maxf(absf(v.x), absf(v.y)))
	got += n

func _run() -> void:
	while Engine.get_physics_frames() < 16 * Engine.physics_ticks_per_second:
		if not await FL.frame(self, true): return
	_taps()
	wp = WP.new()
	var L = Game.level
	var pl: Node3D = Game.player
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	print("[boom368] probe: pass %s" % ("ON" if B.inst != null else "OFF"))
	for z in L.zones:
		if not only.is_empty() and not only.has(String(z.id)): continue
		var r: Rect2 = z.rect
		var y0 := float(z.get("y", 0.0))
		var c := r.get_center()
		var spots := {"OPEN": wp._floor(Vector3(c.x, y0 + 4.0, c.y), y0 - 3.0), "ALLEY": wp._alley(r, y0), "UNDER": wp._roofed(r, y0)}
		for kind in ["OPEN", "ALLEY", "UNDER"]:
			var at: Vector3 = spots[kind]
			if at == Vector3.INF: continue
			pl.global_position = at + Vector3(0, 1.1, 0)
			# settle by the clock (2 s), so audio_space's cover and the side rays read the new spot
			var st := Time.get_ticks_msec()
			while Time.get_ticks_msec() - st < 2000:
				if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
				if not await FL.frame(self): return
			var spot := "%s_%s" % [z.id, kind.to_lower()]
			if dbg: print("[boom368] at %s: cover %s, w365 open %s, pass space %s" % [spot, Snd.director.get("cover") if Snd.director else "-", (W365.inst.open if W365.inst else "-"), (B.inst._space() if B.inst else "-")])
			for n in NEAR:
				if not await _hit(spot, kind, n, [8.0]): return
			# the test pins the trimmed crate file (Snd.pick would only sometimes choose it)
			if TEST:
				if not await _hit(spot, kind, "crate_break_2", [8.0]): return
			for f in FAR:
				if not await _hit(spot, kind, f[0], [f[1]]): return
			# the stack check's reference: one explode_big where the stack's first hit lands (same spot, space and wall)
			if TEST and not await _hit(spot, kind, "REF explode_big", [8.0], ["explode_big"]): return
			if not await _hit(spot, kind, "STACK explode_big+crane_slam", [8.0, 8.0], ["explode_big", "crane_slam"]): return
			if not await _hit(spot, kind, "STACK explode_big x2", [8.0, 8.0], ["explode_big", "explode_big"]): return
	wp.free()
	_report()
	get_tree().quit(0)

func _hit(spot: String, kind: String, label: String, dists: Array, names: Array = []) -> bool:
	if names.is_empty(): names = [label]
	# quiet first (the last tail and anything else gone)
	for i in 20:
		if not await FL.frame(self): return false
		_pull()
	buf.clear()
	# everything already playing is paused while the hit is heard (music, beds, machines, crowds), so the capture holds
	# only the hit and what it sets off
	var paused: Array = []
	var all: Array = get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)
	for q in all:
		if not q.playing or q.stream_paused: continue
		# Snd's one-shot pools are stopped (a paused pool player reads as free and would be handed the hit)
		if (q is AudioStreamPlayer3D and Snd.pool3.has(q)) or (q is AudioStreamPlayer and Snd.pool.has(q)): q.stop()
		else: q.stream_paused = true; paused.append(q)
	for i in 6:
		if not await FL.frame(self): return false
		_pull()
	_hush(true)
	for i in 4:
		if not await FL.frame(self): return false
		_pull()
	# and the last hit's tail gone (under -70 dBFS for a 2048-sample stretch, at most 5 s)
	var qt := Time.get_ticks_msec()
	buf.clear()
	while Time.get_ticks_msec() - qt < 5000:
		_quiet_others([], paused)
		if not await FL.frame(self): return false
		_pull()
		if buf.size() >= 2048:
			var mx := 0.0
			for k in range(buf.size() - 2048, buf.size()): mx = maxf(mx, buf[k])
			if mx < 0.0003: break
	buf.clear()
	var fl := 0.0
	for v in buf: fl += v * v
	var floor_rms := sqrt(fl / maxf(1.0, buf.size()))
	buf.clear(); mpk = 0.0
	var cam := get_viewport().get_camera_3d()
	var fwd := -cam.global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var side := cam.global_transform.basis.x
	_pull(); buf.clear()
	var t0 := 0
	for i in names.size():
		var pos: Vector3 = cam.global_position + fwd * float(dists[i]) + side * ((-4.0 if label.begins_with("REF") else 0.0) if names.size() == 1 else (-4.0 if i == 0 else 4.0))
		pos.y = Game.player.global_position.y + 0.5
		Snd.at(names[i], pos, 0.0, 0.0, 0.0)
	var rt := _route(names[0])
	low_acc = [0.0, 0.0, 0.0]
	var spec_n := 0
	var nv := 0
	var guard := Time.get_ticks_msec()
	while buf.size() < int(LISTEN * AudioServer.get_mix_rate()):
		_quiet_others(names, paused)
		if Time.get_ticks_msec() - guard > 15000:
			push_warning("[boom368] probe: no audio for %s (%d samples)" % [label, buf.size()]); break
		if not await FL.frame(self): return false
		_pull()
		if buf.size() < int(0.45 * AudioServer.get_mix_rate()):
			var M := AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE
			var lo := pow(spec.get_magnitude_for_frequency_range(30.0, 120.0, M).length(), 2.0) * 90.0
			var al := pow(spec.get_magnitude_for_frequency_range(30.0, 8000.0, M).length(), 2.0) * 7970.0
			var hi := pow(spec.get_magnitude_for_frequency_range(2000.0, 8000.0, M).length(), 2.0) * 6000.0
			low_acc[0] += lo; low_acc[1] += al; low_acc[2] += hi; spec_n += 1
		var v := 0
		_fr += 1
		if _fr % 6 != 0: continue
		for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
			if (p as AudioStreamPlayer3D).playing:
				v += 1
				var nm: String = String(p.get_meta("n", "")) if p.has_meta("n") else (p.stream.resource_path.get_file() if p.stream else "?") + "@" + String(p.get_parent().name)
				heard[nm] = true
		nv = maxi(nv, v)
	voices.append(nv)
	if dbg: print("[boom368] heard during %s: %s" % [label, heard.keys()])
	heard.clear()
	for q in paused: if is_instance_valid(q): q.stream_paused = false
	_hush(false)
	var sr := AudioServer.get_mix_rate()
	var pk := 0.0; var pki := 0
	for i in buf.size(): if buf[i] > pk: pk = buf[i]; pki = i
	var att := 0
	for i in buf.size():
		if buf[i] >= pk * 0.25: att = i; break
	var onset := 0
	for i in buf.size():
		if buf[i] >= 0.003: onset = i; break
	# tail: 1024-sample windows from the loudest one to 24 dB under it
	var win := 1024
	var rm: Array = []
	var j := 0
	while j + win <= buf.size():
		var s := 0.0
		for k in range(j, j + win, 4): s += buf[k] * buf[k]
		rm.append(sqrt(s / (win / 4.0))); j += win
	var mi := 0
	for i in rm.size(): if rm[i] > rm[mi]: mi = i
	var tail := float(rm.size() - mi) * win / sr
	var thr := maxf(rm[mi] * 0.063, floor_rms * 2.0)
	for i in range(mi, rm.size()):
		if rm[i] < thr: tail = float(i - mi) * win / sr; break
	# late energy (0.3-1.5 s after the loudest window) against the early part (its first 0.3 s): the space's tail
	var e_early := 0.0; var e_late := 0.0
	var w03 := int(0.3 * sr / win); var w15 := int(1.5 * sr / win)
	for i in range(mi, mini(rm.size(), mi + w15)):
		if i < mi + w03: e_early += rm[i] * rm[i]
		else: e_late += rm[i] * rm[i]
	var late := 10.0 * log(maxf(e_late, 1e-12) / maxf(e_early, 1e-12)) / log(10.0)
	var pdb := linear_to_db(maxf(pk, 1e-6))
	var mdb := linear_to_db(maxf(mpk, 1e-6))
	var d := {spot = spot, kind = kind, name = label, dist = float(dists[0]), peak = pdb, limit = maxf(0.0, mdb + 2.5 + 0.8),
		attack = 1000.0 * att / sr, onset = 1000.0 * onset / sr, pkat = 1000.0 * pki / sr, low = (low_acc[0] / low_acc[1]) if low_acc[1] > 0.0 else 0.0,
		high = (low_acc[2] / low_acc[1]) if low_acc[1] > 0.0 else 0.0, tail = tail, late = late, floor = linear_to_db(maxf(floor_rms, 1e-6)), voices = nv}
	d.space = String(B.inst.space) if B.inst != null and is_instance_valid(B.inst) else "-"
	d.rt = rt
	res.append(d)
	rows.append("HIT %-18s %-5s %-30s %3.0f m  peak %5.1f dBFS  LIMIT %4.1f  attack %4.0f ms (onset %4.0f, peak at %4.0f)  low %.2f high %.2f  tail %.2f s  late %+5.1f dB  floor %5.1f  voices %d  heard-as %s%s" % [
		spot, kind, label, d.dist, d.peak, d.limit, d.attack, d.onset, d.pkat, d.low, d.high, d.tail, d.late, d.floor, nv, d.space, ("  bus %s from %.3f hold %.3f cut %.0f" % [rt.bus, rt.from, rt.hold, rt.cut]) if not rt.is_empty() else ""])
	print(rows[-1])
	return true

## no new background sounds while a hit is heard: the director is held, and anything else that starts is stopped
## (_quiet_others). Level nodes are NOT disabled: a disabled node's collision bodies leave the physics world, and the
## walls and roofs the pass reads the space from would go with them
var _held_nodes: Array = []
func _hush(on: bool) -> void:
	if on:
		if Snd.director and Snd.director.process_mode != Node.PROCESS_MODE_DISABLED:
			_held_nodes.append([Snd.director, Snd.director.process_mode]); Snd.director.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		for h in _held_nodes: if is_instance_valid(h[0]): h[0].process_mode = h[1]
		_held_nodes.clear()

const HIT_LAYERS := ["explode_sub", "debris", "armor_clatter"]
func _quiet_others(names: Array, paused: Array) -> void:
	for q in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		if not q.playing or paused.has(q): continue
		if B.inst != null and q.get_parent() == B.inst: continue
		var n := String(q.get_meta("n", ""))
		var ok := false
		for k in names + HIT_LAYERS: if n.begins_with(k): ok = true
		if not ok: q.stop()

## what boom368 did with the hit on the frame it fired: its bus and that bus's reverb, the space it picked and the space
## its rule gives now, where in the file it started, how long it is held, and its distance cutoff
func _route(n: String) -> Dictionary:
	if B.inst == null or not is_instance_valid(B.inst): return {}
	for q in Snd.pool3:
		if not is_instance_valid(q) or not q.has_meta("n") or String(q.get_meta("n")) != n: continue
		var he = null
		for h in B.inst.held: if h[1] == q: he = h
		if not q.playing and he == null: continue
		var rt := {bus = String(q.bus), file = q.stream.resource_path.get_file().get_basename() if q.stream else "",
			from = float(he[4]) if he != null else q.get_playback_position(), hold = float(he[0]) if he != null else 0.0,
			space = String(B.inst.space), want = B.inst._space(), cut = q.attenuation_filter_cutoff_hz, rev = []}
		var bi := AudioServer.get_bus_index(rt.bus)
		if bi >= 0 and AudioServer.get_bus_effect_count(bi) > 0 and AudioServer.get_bus_effect(bi, 0) is AudioEffectReverb:
			var r := AudioServer.get_bus_effect(bi, 0) as AudioEffectReverb
			rt.rev = [r.room_size, r.damping, r.predelay_msec, r.wet, r.spread]
		return rt
	return {}

func _med(a: Array) -> float:
	if a.is_empty(): return 0.0
	var b := a.duplicate(); b.sort()
	return float(b[b.size() / 2])

func _report() -> void:
	var lines: PackedStringArray = []
	var by := {}
	for d in res:
		var k: String = d.name + ("@%d" % int(d.dist) if d.dist > 10.0 else "")
		(by.get_or_add(k, []) as Array).append(d)
	for k in by:
		var a: Array = by[k]
		var pk := []; var lim := []; var at := []; var lo := []; var hi := []; var tl := []
		for d in a: pk.append(d.peak); lim.append(d.limit); at.append(d.attack); lo.append(d.low); hi.append(d.high); tl.append(d.tail)
		lines.append("SOUND %-34s n %2d  peak %5.1f  LIMIT %4.1f  attack %4.0f ms  low %.2f  high %.2f  tail %.2f s" % [k, a.size(), _med(pk), _med(lim), _med(at), _med(lo), _med(hi), _med(tl)])
	var sp := {}
	for d in res:
		if d.dist > 10.0 or String(d.name).begins_with("STACK"): continue
		(sp.get_or_add(d.kind, []) as Array).append(d.tail)
		(sp.get_or_add(d.kind + "L", []) as Array).append(d.late)
	for k in ["OPEN", "ALLEY", "UNDER"]: lines.append("SPACE %-5s near hits %3d  tail %.2f s  late %+5.1f dB" % [k, (sp.get(k, []) as Array).size(), _med(sp.get(k, [])), _med(sp.get(k + "L", []))])
	var vs := 0.0; var vm := 0
	for v in voices: vs += v; vm = maxi(vm, v)
	var own := ""
	if B.inst != null and is_instance_valid(B.inst) and B.inst.calls > 0:
		own = " | boom368 %.1f us per 3D one-shot, %s" % [float(B.inst.cost_us) / B.inst.calls, B.inst.stats]
	lines.append("[boom368] SUMMARY %s | hits %d | 3D voices max per hit: mean %.1f max %d%s" % ["ON" if B.inst != null else "OFF", res.size(), vs / maxf(1.0, voices.size()), vm, own])
	for l in lines: print(l)
	if OS.get_cmdline_user_args().has("--boom368-test"):
		var bad: PackedStringArray = []
		var g := func(k: String, f: String) -> float:
			var a: Array = by.get(k, [])
			var v := []
			for d in a: v.append(d[f])
			return _med(v)
		# measured in the mix (with room for the dummy driver's ~93 ms mix-block step, which moves single readings by one block)
		var base: float = g.call("explode_big", "attack")
		for n in ["relay_destroy", "crate_break"]:
			if g.call(n, "attack") - base > 120.0: bad.append("%s lands %.0f ms after explode_big" % [n, g.call(n, "attack") - base])
		# far starts are checked off the hold below: at 40-75 m a hit is quiet enough that the 25%-of-peak reading wanders
		lines.append("[boom368] far start after explode_big (measured, for the record): @40 %+.0f ms, @75 %+.0f ms" % [g.call("explode_big@40", "attack") - base, g.call("explode_big@75", "attack") - base])
		print(lines[-1])
		if g.call("slam_impact", "low") < 0.25: bad.append("slam low %.2f" % g.call("slam_impact", "low"))
		# per spot: each stack against one explode_big fired at the same spot, in the same space, where the stack's first
		# hit lands (same walls, so the same occl363 bus); no more than 3 dB over it
		var refs := {}
		for d in res: if String(d.name) == "REF explode_big": refs[d.spot] = d
		for d in res:
			if not String(d.name).begins_with("STACK"): continue
			var r = refs.get(d.spot)
			if r == null: bad.append("no reference hit at %s" % d.spot); continue
			if String(r.space) != String(d.space): bad.append("%s %s: space %s vs reference %s" % [d.spot, d.name, d.space, r.space]); continue
			var over: float = float(d.peak) - float(r.peak)
			lines.append("[boom368] stack %-14s %-28s %+5.1f dB over one hit (%5.1f vs %5.1f dBFS, %s)" % [d.spot, d.name, over, d.peak, r.peak, d.space])
			print(lines[-1])
			if over > 3.0: bad.append("stack spike %.1f dB over one hit at %s (%s)" % [over, d.spot, d.name])
		# what boom368 did, read off the hit itself (exact, no noise): every near big hit rides a B368_ tail bus whose reverb
		# is the picked space's setting, the picked space is what its rule gives where the listener stands, the trimmed
		# files start at their trim, far hits are held d/343 s and get a lower cutoff
		var kinds := {}; var nroute := 0; var ntrim := 0
		for d in res:
			var rt: Dictionary = d.rt
			if rt.is_empty(): bad.append("%s %s: hit not found" % [d.spot, d.name]); continue
			nroute += 1
			kinds[rt.space] = true
			if not String(rt.bus).begins_with("B368_"): bad.append("%s %s on bus %s" % [d.spot, d.name, rt.bus])
			var want: Array = B.SPACES.get(rt.space, [])
			var ok := (rt.rev as Array).size() == 5
			if ok:
				for i in 5: if absf(float(rt.rev[i]) - float(want[i])) > 0.01: ok = false
			if not ok: bad.append("%s %s: %s reverb %s, want %s" % [d.spot, d.name, rt.bus, rt.rev, want])
			if rt.space != rt.want: bad.append("%s: space %s but rule says %s" % [d.spot, rt.space, rt.want])
			if B.LEAD.has(rt.file):
				ntrim += 1
				if float(rt.from) < float(B.LEAD[rt.file]) - 0.005: bad.append("%s %s starts at %.3f s, trim %.3f" % [d.spot, rt.file, rt.from, B.LEAD[rt.file]])
			if d.dist > 25.0:
				if float(rt.hold) < minf(d.dist / 343.0, 0.35) - 0.03: bad.append("%s %s@%d held %.3f s" % [d.spot, d.name, int(d.dist), rt.hold])
				if float(rt.cut) >= 9000.0: bad.append("%s %s@%d cutoff %.0f (not darker)" % [d.spot, d.name, int(d.dist), rt.cut])
		if ntrim == 0: bad.append("no trimmed file was heard")
		var nspots := {}
		for d in res: nspots[d.spot] = true
		if nspots.size() >= 6:
			for k in ["open", "alley", "under"]: if not kinds.has(k): bad.append("no spot was heard as %s" % k)
		lines.append("[boom368] ROUTE hits %d, trimmed-file hits %d, spaces heard %s" % [nroute, ntrim, kinds.keys()])
		print(lines[-1])
		# measured tails, for the record only (under 1 dB apart and noisy over a few dozen hits): by the space heard
		var hs := {}
		for d in res:
			if d.dist <= 10.0 and not String(d.name).begins_with("STACK"): (hs.get_or_add(String(d.space), []) as Array).append(d.late)
		var info := []
		for k in hs: info.append("%s %+.1f dB (n %d)" % [k, _med(hs[k]), (hs[k] as Array).size()])
		lines.append("[boom368] LATE by space heard: %s" % ", ".join(info))
		print(lines[-1])
		lines.append("[boom368] TEST %s %s" % ["PASS" if bad.is_empty() else "FAIL", ", ".join(bad)])
		print(lines[-1])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			for r in rows: f.store_line(r)
			for l in lines: f.store_line(l)
