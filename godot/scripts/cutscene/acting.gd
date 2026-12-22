extends RefCounted
## act43: the always-on acting layer for the cutscene actors (`--no-act43` turns it all off).
## Hooked into vesk_actor.gd (VeskLayer) and cutscene_dodger.gd (DroneLayer) with small blocks marked `act43`.
##
## VeskLayer works on bones AFTER the AnimationPlayer has posed them (same pattern as vesk_actor's own head look:
## the pose is rebuilt from the clip every frame, so nothing stacks). `body()` runs before the head look,
## `head()` after it, so the head's own turn stays exact while the body leans and follows.
##   breathing, weight shifts, drifting head, head turns that lead and overshoot (spring) while the body follows slower,
##   beats on stressed words (loudness peaks of the playing voice line), nods / tilts on line ends, a breath before a line,
##   anticipate() and impact() for wind-ups and landings.
## DroneLayer (Dodger, hovering): drift and bob, banking and flaring from his acceleration, squash and settle when he
## stops, hops and wiggles on stressed words, a spin when he talks fast, droop when sad, jets that follow mood.
## It never touches his lens or eye colour.
##
## Voice loudness: audio/voice_env.json (art/act/voice_env.py) holds a 30 Hz envelope per line; Snd.voice_player's
## playback position indexes it.

static var enabled := not OS.get_cmdline_user_args().has("--no-act43") and not OS.get_cmdline_args().has("--no-act43")
class Voice:
	static var _env := {}
	static var _env_ok := false
	static var _frame := -1
	static var _loud := 0.0
	static var _loud_playing := false

	static func _load_env() -> void:
		_env_ok = true
		var p := "res://audio/voice_env.json"
		if not FileAccess.file_exists(p): return
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary: _env = d
		# the dome-suit hero's own recordings (audio/voice_pilot) share the ids but not the timing: their envelopes
		# are kept as "pilot/<id>" (audio/voice_env_pilot.json, same tool)
		var pp := "res://audio/voice_env_pilot.json"
		if FileAccess.file_exists(pp):
			var dp = JSON.parse_string(FileAccess.get_file_as_string(pp))
			if dp is Dictionary:
				for k in dp: _env["pilot/" + k] = dp[k]
		var d495 = JSON.parse_string(FileAccess.get_file_as_string("res://audio/voice_env_v495.json"))   # voice495 takes, "v495/<id>"
		if d495 is Dictionary:
			for k in d495: _env["v495/" + k] = d495[k]

	## Loudness (0..~1.3) of the voice line playing right now (0 when none is playing).
	static func loudness() -> float:
		var f := Engine.get_process_frames()
		if f == _frame: return _loud
		_frame = f
		_loud = 0.0; _loud_playing = false
		var vp: AudioStreamPlayer = Snd.voice_player
		if vp == null or not vp.playing or vp.stream == null: return 0.0
		_loud_playing = true
		if not _env_ok: _load_env()
		var id := vp.stream.resource_path.get_file().get_basename()
		if vp.stream.resource_path.contains("/voice_pilot/"): id = "pilot/" + id
		elif vp.stream.resource_path.contains("/voice/v495/"): id = "v495/" + id
		var e = _env.get(id)
		if e is String:
			e = Marshalls.base64_to_raw(e)
			_env[id] = e
		var pos := vp.get_playback_position()
		if e is PackedByteArray and e.size() > 2:
			var q := pos * 30.0
			var i := clampi(int(q), 0, e.size() - 2)
			_loud = lerpf(e[i], e[i + 1], clampf(q - i, 0.0, 1.0)) / 200.0
		else:
			_loud = clampf(0.45 + 0.4 * sin(pos * 9.0) * sin(pos * 2.3 + 1.0), 0.0, 1.2)   # no envelope: a lively stand-in
		return _loud

	static func is_voice_on() -> bool:
		loudness()
		return _loud_playing


## Beat detector: feeds on loudness, reports onsets (stressed syllables) with their strength.
class Beats:
	var prev := 0.0
	var cool := 0.0
	var slow := 0.0
	var times: Array = []     # clock stamps of recent beats (for "talking fast")
	var clock := 0.0
	func tick(dt: float, loud: float) -> float:
		clock += dt
		cool -= dt
		slow = lerpf(slow, loud, 1.0 - exp(-1.5 * dt))
		var hit := 0.0
		if cool <= 0.0 and loud > 0.5 and loud > prev + 0.1 and loud > slow * 1.15:
			hit = clampf(loud, 0.4, 1.2); cool = 0.38; times.append(clock)
		prev = loud
		while times.size() > 0 and clock - times[0] > 2.5: times.pop_front()
		return hit
	func rate() -> float: return times.size() / 2.5
	## Kicks: decaying one-shot impulses (fast attack, soft decay).
	static func kick(age: float) -> float:
		if age < 0.0: return 0.0
		if age < 0.09: return age / 0.09
		return exp(-(age - 0.09) * 5.0)

# ======================================================================================================== Vesk
class VeskLayer:
	var v: Node3D
	var sk: Skeleton3D
	var t := randf() * 20.0
	var beats := Beats.new()
	var shift := 0.0
	var shift_from := 0.0
	var shift_to := 0.5
	var shift_t := 0.0
	var shift_wait := 2.0
	var kick_age := 9.0
	var kick_s := 0.0
	var kick_side := 1.0
	var prev_talk := 0.0
	var end_age := 9.0
	var end_kind := 0
	var start_age := 9.0
	var ant_age := 9.0
	var ant_dur := 0.25
	var ant_amp := 1.0
	var imp_age := 9.0
	var imp_amp := 0.0
	var hard := 0.0            # breathing hard (after landing / startles), decays
	var yx := 0.0; var yv := 0.0   # head yaw spring
	var px := 0.0; var pv := 0.0   # head pitch spring
	var body_yaw := 0.0
	var pel_rest_y := 0.0
	var listen_age := 9.0
	var bone := {}

	func _init(actor: Node3D) -> void:
		v = actor
		sk = actor.sk

	func b(n: String) -> int:
		if not bone.has(n): bone[n] = sk.find_bone(n)
		return bone[n]

	## Rotate a bone about a model-space axis (after the clip has posed it).
	func rot(n: String, axis: Vector3, ang: float) -> void:
		if absf(ang) < 0.0004: return
		var i := b(n)
		if i < 0: return
		var p := sk.get_bone_parent(i)
		var pg: Basis = sk.get_bone_global_pose(p).basis if p >= 0 else Basis()
		var l := Basis(sk.get_bone_pose_rotation(i))
		sk.set_bone_pose_rotation(i, (pg.inverse() * Basis(axis, ang) * pg * l).get_rotation_quaternion())

	func seated() -> bool:
		return v.sit > 0.5 or String(v.base).begins_with("cs_sit") or String(v.cur).begins_with("cs_sit")

	func talking_clip() -> bool:
		var c := String(v.cur)
		return c.begins_with("cs_talk") or c in ["cs_shrug", "cs_beckon", "cs_point", "cs_chat", "cs_hip", "cs_explain"]

	## Events from the actor's play().
	func on_clip(n: String) -> void:
		if n == "land": impact(0.55)
		elif n.begins_with("cs_stomp"): hard = maxf(hard, 0.5)

	func anticipate(dur: float, a: float) -> void:
		ant_age = 0.0; ant_dur = maxf(0.08, dur); ant_amp = a

	func impact(a: float) -> void:
		imp_age = 0.0; imp_amp = a; hard = maxf(hard, a)

	## Body, before the head look: breathing, weight, beats, wind-ups, landings.
	func body(dt: float) -> void:
		if sk == null: return
		t += dt
		kick_age += dt; end_age += dt; start_age += dt; ant_age += dt; imp_age += dt; listen_age += dt
		hard = maxf(0.0, hard - dt * 0.28)
		var sit_ := seated()
		var voice_on := Voice.is_voice_on()
		var loud := Voice.loudness()
		var talk: float = v.talk
		var hit := beats.tick(dt, loud if voice_on else 0.0)
		if hit > 0.0:
			if talk > 0.4:
				kick_age = 0.0; kick_s = hit; kick_side = -kick_side
			elif talk < 0.2:
				listen_age = 0.0
		if prev_talk > 0.55 and talk <= 0.55:
			end_age = 0.0; end_kind = randi() % 3
		if prev_talk < 0.3 and talk >= 0.3: start_age = 0.0
		prev_talk = talk
		var clipk := 0.5 if talking_clip() else 1.0     # the talk clips already move the hands
		# --- breathing (chest, shoulders), faster when winded or talking
		var rate := 1.9 + hard * 2.6 + talk * 0.5
		var br := sin(t * rate)
		rot("chest", Vector3.RIGHT, -br * (0.016 + hard * 0.03))
		rot("spine", Vector3.RIGHT, -br * (0.008 + hard * 0.015))
		rot("mixamorig_LeftShoulder", Vector3.BACK, br * (0.02 + hard * 0.03))
		rot("mixamorig_RightShoulder", Vector3.BACK, -br * (0.02 + hard * 0.03))
		# --- weight shifts
		shift_wait -= dt
		if shift_wait <= 0.0:
			shift_wait = randf_range(2.6, 6.0) if not sit_ else randf_range(4.0, 8.0)
			shift_from = shift
			shift_to = -signf(shift_to) * randf_range(0.5, 1.0)
			shift_t = 0.0
		shift_t += dt
		shift = lerpf(shift_from, shift_to, smoothstep(0.0, 1.1, shift_t))
		var wa := 0.55 if sit_ else 1.0
		rot("pelvis", Vector3.BACK, shift * 0.03 * wa)
		rot("pelvis", Vector3.UP, shift * 0.035 * wa)
		rot("spine", Vector3.BACK, -shift * 0.04 * wa)
		rot("chest", Vector3.UP, -shift * 0.04 * wa)
		# --- the body follows where the head looks, later and smaller
		body_yaw = lerpf(body_yaw, clampf(yx, -0.9, 0.9) * 0.28, 1.0 - exp(-2.2 * dt))
		rot("spine", Vector3.UP, body_yaw * 0.4)
		rot("chest", Vector3.UP, body_yaw * 0.6)
		# --- a breath before a line
		if start_age < 0.6:
			var inh := Beats.kick(start_age * 1.8) * 0.5
			rot("chest", Vector3.RIGHT, -inh * 0.05)
			rot("mixamorig_LeftShoulder", Vector3.BACK, inh * 0.03)
			rot("mixamorig_RightShoulder", Vector3.BACK, -inh * 0.03)
		# --- beats on stressed words
		var e := Beats.kick(kick_age) * kick_s
		if e > 0.002:
			rot("chest", Vector3.RIGHT, e * 0.05 * clipk)
			rot("spine", Vector3.RIGHT, e * 0.025)
			rot("mixamorig_LeftShoulder", Vector3.BACK, -e * 0.03)
			rot("mixamorig_RightShoulder", Vector3.BACK, e * 0.03)
			var mugged: bool = v.mug != null and v.mug.get_parent().visible
			var rk := (0.35 if mugged else 1.0) * (1.0 if kick_side > 0.0 else 0.55)
			var lk := 1.0 if kick_side < 0.0 else 0.55
			if sit_: rk *= 0.6; lk *= 0.6
			# the upper arm swings forward, the forearm lifts: the hand makes the point
			rot("mixamorig_RightArm", Vector3.RIGHT, -e * 0.30 * rk * clipk)
			rot("mixamorig_RightForeArm", Vector3.RIGHT, -e * 0.42 * rk * clipk)
			rot("mixamorig_LeftArm", Vector3.RIGHT, -e * 0.30 * lk * clipk)
			rot("mixamorig_LeftForeArm", Vector3.RIGHT, -e * 0.42 * lk * clipk)
		# --- wind-up (a lean and a crouch) and landing (a damped dip)
		var crouch := 0.0
		if ant_age < ant_dur:
			crouch = sin(ant_age / ant_dur * PI * 0.5) * ant_amp
		elif ant_age < ant_dur + 0.2:
			crouch = ant_amp * (1.0 - (ant_age - ant_dur) / 0.2)        # released into the move
		if imp_age < 1.6: crouch += imp_amp * exp(-4.2 * imp_age) * cos(imp_age * 9.0)
		if absf(crouch) > 0.002: _crouch(crouch, sit_)

	func _crouch(c: float, sit_: bool) -> void:
		rot("spine0", Vector3.RIGHT, c * 0.16)
		rot("spine", Vector3.RIGHT, c * 0.14)
		rot("chest", Vector3.RIGHT, c * 0.10)
		rot("mixamorig_LeftShoulder", Vector3.BACK, c * 0.06)
		rot("mixamorig_RightShoulder", Vector3.BACK, -c * 0.06)
		if sit_: return
		rot("thigh.L", Vector3.RIGHT, -c * 0.55)
		rot("thigh.R", Vector3.RIGHT, -c * 0.55)
		rot("shin.L", Vector3.RIGHT, c * 0.9)
		rot("shin.R", Vector3.RIGHT, c * 0.9)
		rot("foot.L", Vector3.RIGHT, -c * 0.35)
		rot("foot.R", Vector3.RIGHT, -c * 0.35)
		var pi := b("pelvis")
		if pi >= 0:
			if pel_rest_y <= 0.0: pel_rest_y = maxf(sk.get_bone_global_rest(pi).origin.y, 0.1)
			sk.set_bone_pose_position(pi, sk.get_bone_pose_position(pi) + Vector3(0, -c * pel_rest_y * 0.16, 0))

	## Head, after the actor's own look: the spring that leads and overshoots, nods, tilts, drift.
	func head(dt: float, want_y: float, want_p: float) -> void:
		if sk == null: return
		var w := 13.0
		var z := 0.55
		var ty: float = want_y + v.head_turn
		var steps := maxi(1, ceili(dt / 0.008))   # sub-steps: a stiff spring blows up at low frame rates
		var h := dt / steps
		for _i in steps:
			yv += (w * w * (ty - yx) - 2.0 * z * w * yv) * h; yx += yv * h
			pv += (w * w * (want_p - px) - 2.0 * z * w * pv) * h; px += pv * h
		var dy: float = yx - v._yaw          # extra yaw over the actor's own smooth one: leads, then overshoots
		var dp: float = px - v._pitch
		# drift: the head is never still
		var dr_y := sin(t * 0.7) * 0.02 + sin(t * 1.9 + 1.0) * 0.01
		var dr_p := sin(t * 0.55 + 2.0) * 0.015 + sin(t * 1.5) * 0.008
		var roll := sin(t * 0.43 + 0.5) * 0.015
		# nods / tilts: on stressed words, line ends, and (smaller) while listening
		var nod := Beats.kick(kick_age) * kick_s * 0.07
		var le := Beats.kick(listen_age) * 0.35
		nod += le * 0.06
		roll += le * 0.02 * sin(t * 3.0)
		if end_age < 1.4:
			var u := end_age
			match end_kind:
				0: nod += sin(clampf(u / 0.55, 0.0, 1.0) * PI) * 0.10                       # a nod
				1: roll += sin(clampf(u / 0.9, 0.0, 1.0) * PI) * 0.08; nod += sin(clampf(u / 0.9, 0.0, 1.0) * PI) * 0.03   # a tilt
				_: nod += sin(clampf(u / 0.45, 0.0, 1.0) * PI) * 0.06; dr_y += sin(clampf(u / 0.45, 0.0, 1.0) * PI) * 0.05
		if start_age < 0.5: nod -= Beats.kick(start_age * 2.0) * 0.04    # chin up on the breath in
		nod += (Voice.loudness() - 0.4) * 0.015 * float(v.talk)
		var ay := dy + dr_y
		var ap_ := dp + dr_p
		rot("neck", Vector3.UP, ay * 0.4)
		rot("head", Vector3.UP, ay * 0.6)
		rot("neck", Vector3.RIGHT, -ap_ * 0.4 + nod * 0.4)
		rot("head", Vector3.RIGHT, -ap_ * 0.6 + nod * 0.6)
		rot("head", Vector3.BACK, roll)
		rot("neck", Vector3.BACK, roll * 0.5)

# ======================================================================================================== Dodger
class DroneLayer:
	var d: Node3D
	var t := randf() * 30.0
	var beats := Beats.new()
	var prev_pos := Vector3.INF
	var vel := Vector3.ZERO       # local, smoothed
	var acc := Vector3.ZERO       # local, smoothed
	var prev_speed := 0.0
	var squash := 0.0
	var squash_v := 0.0
	var hop_age := 9.0
	var hop_side := 1.0
	var spin_age := 9.0
	var spin_cool := 0.0
	var jet := 0.0
	var droop := 0.0

	func _init(actor: Node3D) -> void:
		d = actor

	## Run BEFORE the drone's own _process: sets the body-language layer (pose_pos / pose_rot / jets / scale).
	func pre(dt: float) -> void:
		if dt <= 0.0: return
		t += dt
		hop_age += dt; spin_age += dt; spin_cool -= dt
		# --- motion from the real movement
		var gp: Vector3 = d.global_position
		var lv := Vector3.ZERO
		if prev_pos != Vector3.INF:
			var wv: Vector3 = (gp - prev_pos) / dt
			if wv.length() > 40.0: wv = Vector3.ZERO      # a teleport (setv) is not a move
			lv = d.global_transform.basis.orthonormalized().inverse() * wv
		prev_pos = gp
		var vold := vel
		vel = vel.lerp(lv, 1.0 - exp(-9.0 * dt))
		acc = acc.lerp((vel - vold) / dt, 1.0 - exp(-7.0 * dt))
		var speed := vel.length()
		# stopping: squash down and spring back
		if prev_speed > 1.8 and speed < prev_speed * 0.55 and speed < 3.0:
			squash_v += clampf(prev_speed * 0.35, 0.8, 3.0)
		prev_speed = maxf(speed, prev_speed - dt * 6.0)
		squash_v += (-110.0 * squash - 9.0 * squash_v) * dt
		squash = clampf(squash + squash_v * dt, -0.25, 0.3)
		# --- voice: hops and wiggles on stressed words, a spin when he talks fast
		var talk: float = d.talk
		var hit := beats.tick(dt, Voice.loudness() if (talk > 0.3 and Voice.is_voice_on()) else 0.0)
		if hit > 0.0:
			hop_age = 0.0; hop_side = -hop_side
		if beats.rate() >= 2.4 and spin_cool <= 0.0 and talk > 0.5:
			spin_age = 0.0; spin_cool = 4.0
		var he := Beats.kick(hop_age) * float(talk > 0.3)
		var face: String = d.face
		var mood_up := 1.0 if (face == "happy" or face == "surprised") else 0.0
		var sad := 1.0 if (face == "sad" or d.dim > 0.3) else 0.0
		droop = lerpf(droop, sad, 1.0 - exp(-3.0 * dt))
		# --- compose
		var lively := 1.0 - droop * 0.6
		var p := Vector3(sin(t * 0.63) * 0.035 + sin(t * 1.7) * 0.01, sin(t * 0.9 + 1.0) * 0.03 + sin(t * 2.3) * 0.008, cos(t * 0.5 + 0.3) * 0.03) * lively
		var r := Vector3(0.0, sin(t * 0.41) * 0.06 * lively, sin(t * 0.77 + 2.0) * 0.03 * lively)
		# banking into moves (roll toward the turn, nose down under thrust, flare when braking)
		r.z += clampf(-acc.x * 0.035 - vel.x * 0.05, -0.5, 0.5)
		r.x += clampf(acc.z * 0.02 + vel.z * 0.025, -0.4, 0.4)
		p.y -= squash * 0.12
		# beats
		p.y += he * 0.07 * (1.0 + mood_up)
		r.z += he * 0.10 * hop_side
		r.x -= he * 0.05
		if spin_age < 0.7: r.y += smoothstep(0.0, 0.7, spin_age) * PI * (1.0 if hop_side > 0.0 else -1.0)
		# sad: sag, slow sway
		p.y -= droop * 0.07
		r.x += droop * 0.12
		r.z += droop * sin(t * 0.8) * 0.05
		d.pose_pos = p
		d.pose_rot = r
		# jets follow mood, speech and acceleration; they swing against the acceleration like little fins
		var want_jet := mood_up * 0.25 + float(talk > 0.3) * (0.1 + he * 0.5) + clampf(acc.length() * 0.05, 0.0, 0.8) - droop * 0.2
		jet = lerpf(jet, want_jet, 1.0 - exp(-10.0 * dt))
		d.jet_kick = jet
		d.jet_lean = Vector2(clampf(acc.z * 0.04, -0.5, 0.5), clampf(-acc.x * 0.04, -0.5, 0.5))
		d.model.scale = Vector3(1.0 - squash * 0.3, 1.0 + squash * 0.5, 1.0 - squash * 0.3)
