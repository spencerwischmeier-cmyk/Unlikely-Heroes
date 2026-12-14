extends Node
## flinch403 logger (`--flinch403-log[=out.tsv]`): every hit on a level 1 bot (Roller, Plated Roller, Hornet, Work Crew, Crew
## Chief, Crane Bot) and what its body visibly did after it. On Game.bot_hit it snapshots the bot's drawn model (local
## transform under the bot) and the frame before, then for WIN seconds after (physics priority 1000, after every bot):
##   onset   physics ticks until the model visibly moves off its pre-hit pose (> 2 deg, 1.5 cm or 3% scale beyond the drift
##           it had over the ticks before the hit),
##   peak    largest turn (deg) / shift (cm) / squash (%) off the pre-hit pose,
##   snap    largest single-tick turn (deg): a jolt that jumps instead of moving,
##   rev     reversals of the model's turn direction per second (stacked hits shivering = jitter),
##   off_hb  how far the hit shove (hit_react flinch) moves the drawn body off its collider (m; past HB it is harder to hit),
##   body    what the knock did: "wall" (slid into a static wall), "edge" (fell 1.5 m+ off the floor it was hit on), "inside"
##           (its centre ends up inside level geometry),
##   tell    the attack phase it was in (tell259.phase_of) and what became of it: kept / cut (phase gone within 0.15 s).
## Hit size: tier 0 light / 1 medium / 2 heavy from combat.src and the amount (impact267's rule) and "kill".
## Repeats on one bot (same tier, < 2.5 s apart): "same" when peak turn and shift are within 8% and the turn is the same way.
## Writes HIT rows + SUMMARY on quit (and every 30 s, for runs that get killed).
const TL := preload("res://scripts/level/tell259/tell259_log.gd")
const WIN := 0.45
const HB := 0.25
var out := "user://flinch403.tsv"
var rows: PackedStringArray = []
var live: Array = []          # tracked hits (dicts)
var snaps := {}               # bot id -> [last local transform, drift deg per tick (ema)]
var last_hit := {}            # bot id -> finished record of the previous hit
var done_rows: Array = []
var t := 0.0
var _flush := 0.0
var _done := false

func _ready() -> void:
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flinch403-log="): out = a.substr(16)
	Game.bot_hit.connect(_on_hit)
	rows.append("kind\tt\tbot\tsrc\tamount\ttier\tkill\tonset_ticks\tpeak_deg\tpeak_cm\tpeak_sq\tsnap_deg\trev_per_s\toff_hb\tbody\ttell\trepeat\tgap_s")

func _model(b: Node) -> Node3D:
	var m = b.get("cab_model") if b.get("cab_model") != null else b.get("model")
	return m as Node3D if m is Node3D and is_instance_valid(m) else null

func _local(b: Node, m: Node3D) -> Transform3D:
	return (b as Node3D).global_transform.affine_inverse() * m.global_transform

static func _ang(a: Basis, b: Basis) -> float:
	var q := Quaternion(a.orthonormalized()).inverse() * Quaternion(b.orthonormalized())
	return rad_to_deg(2.0 * acos(clampf(absf(q.w), 0.0, 1.0)))

static func _scl(a: Basis, b: Basis) -> float:
	var sa := a.get_scale(); var sb := b.get_scale()
	return maxf(absf(sb.x / maxf(sa.x, 1e-4) - 1.0), maxf(absf(sb.y / maxf(sa.y, 1e-4) - 1.0), absf(sb.z / maxf(sa.z, 1e-4) - 1.0)))

func _tier(b: Node, amount: float) -> int:
	var src := String(Game.combat.get("src")) if Game.combat and Game.combat.get("src") != null else ""
	if src in ["finisher", "slam", "bomb", "airburst", "lance"]: return 2
	if src in ["wrench", "punch", "stomp", "parry"] or amount >= 1.8: return 1
	return 0

func _on_hit(b: Node, amount: float) -> void:
	if _done or not is_instance_valid(b): return
	var m := _model(b)
	if m == null: return
	var id := b.get_instance_id()
	var s: Array = snaps.get(id, [])
	var pre: Transform3D = s[0] if not s.is_empty() else _local(b, m)
	var src := String(Game.combat.get("src")) if Game.combat and Game.combat.get("src") != null else ""
	var kill: bool = b.get("hp") != null and float(b.get("hp")) <= 0.0 or bool(b.get("dead"))
	var b3 := b as Node3D
	live.append({"b": b, "id": id, "kind": TL.kind_of(b), "t": t, "f": Engine.get_physics_frames(), "src": src, "amount": amount,
		"tier": _tier(b, amount), "kill": kill, "pre": pre, "prev": pre, "drift": float(s[1]) if s.size() > 1 else 0.0,
		"onset": -1, "pk_a": 0.0, "pk_p": 0.0, "pk_s": 0.0, "snap": 0.0, "rev": 0, "last_w": 0.0, "off": 0.0, "body": "",
		"y0": b3.global_position.y, "floor0": b3.is_on_floor() if b3 is CharacterBody3D else false,
		"phase": TL.phase_of(b), "phase_end": -1.0, "ticks": 0})

func _physics_process(dt: float) -> void:
	if _done: return
	t += dt
	# per-bot pose history (for the pre-hit pose and its normal drift)
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		var m := _model(b)
		if m == null: continue
		var id := b.get_instance_id()
		var cur := _local(b, m)
		var s: Array = snaps.get(id, [])
		var d := _ang(s[0].basis, cur.basis) if not s.is_empty() else 0.0
		snaps[id] = [cur, lerpf(float(s[1]) if s.size() > 1 else d, d, 0.2)]
	var keep: Array = []
	for h in live:
		var b = h.b
		if not is_instance_valid(b) or b.is_queued_for_deletion() or t - float(h.t) > WIN:
			if int(h.ticks) <= 3: h.kill = true
			_finish(h); continue
		var m := _model(b)
		if m == null: _finish(h); continue
		h.ticks += 1
		if int(h.ticks) <= 3 and bool(b.get("dead")): h.kill = true   # (a roller wrenched up close is launched: a kill)
		var cur := _local(b, m)
		var a := maxf(0.0, _ang((h.pre as Transform3D).basis, cur.basis) - float(h.drift) * int(h.ticks))
		var p := ((cur.origin - (h.pre as Transform3D).origin).length())
		var sc := _scl((h.pre as Transform3D).basis, cur.basis)
		if b.get("jolt") != null:   # the Crane Bot: its cab recoil (the turret turning swamps a pose diff)
			a = rad_to_deg(absf(float(b.get("jolt")) * 0.12)); p = 0.0; sc = 0.0
			if int(h.onset) < 0 and a > 0.25: h.onset = int(h.ticks)
		if int(h.onset) < 0 and (a > 2.0 or p > 0.015 or sc > 0.03): h.onset = int(h.ticks)
		h.pk_a = maxf(h.pk_a, a); h.pk_p = maxf(h.pk_p, p); h.pk_s = maxf(h.pk_s, sc)
		var step := maxf(0.0, _ang((h.prev as Transform3D).basis, cur.basis) - float(h.drift))
		h.snap = maxf(h.snap, step)
		# turn direction about the model's up + side axes: count sign flips of the signed turn rate
		var w := ((h.prev as Transform3D).basis.inverse() * cur.basis).get_euler()
		var wv := w.x + w.z + w.y
		if absf(wv) > 0.004 and absf(float(h.last_w)) > 0.004 and signf(wv) != signf(float(h.last_w)): h.rev += 1
		if absf(wv) > 0.004: h.last_w = wv
		h.prev = cur
		# drawn body vs collider centre
		# (the hit shove only: hit_react's flinch, the drawn body's offset from its collider; a roller curling into its
		# rush roll moves the model too, which is not the hit)
		var cc: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position
		if b.get("flinch") is Vector3: h.off = maxf(h.off, (b.get("flinch") as Vector3).length())
		# what the knock did to the body
		if b is CharacterBody3D and h.body == "":
			var cb := b as CharacterBody3D
			for i in cb.get_slide_collision_count():
				var c := cb.get_slide_collision(i)
				var o := c.get_collider()
				if absf(c.get_normal().y) < 0.5 and o is StaticBody3D and not (o as Node).is_in_group("bots"):
					if Vector2(cb.velocity.x, cb.velocity.z).length() > 1.0: h.body = "wall"
			if h.floor0 and cb.global_position.y < float(h.y0) - 1.5: h.body = "edge"
			var q := PhysicsPointQueryParameters3D.new(); q.position = cc; q.collision_mask = 1; q.collide_with_areas = false
			for r in cb.get_world_3d().direct_space_state.intersect_point(q, 4):
				if r.collider is StaticBody3D: h.body = "inside"
		if String(h.phase) != "" and float(h.phase_end) < 0.0 and TL.phase_of(b) == "": h.phase_end = t - float(h.t)
		keep.append(h)
	live = keep
	_flush += dt
	if _flush > 30.0: _flush = 0.0; _write(false)

func _finish(h: Dictionary) -> void:
	var tell := ""
	if String(h.phase) != "": tell = "%s:%s" % [h.phase, "cut" if float(h.phase_end) >= 0.0 and float(h.phase_end) < 0.15 else "kept"]
	var rep := ""; var gap := -1.0
	var lh: Dictionary = last_hit.get(h.id, {})
	if not lh.is_empty() and int(lh.tier) == int(h.tier) and float(h.t) - float(lh.t) < 2.5 and not bool(h.kill):
		gap = float(h.t) - float(lh.t)
		var same_a := absf(float(h.pk_a) - float(lh.pk_a)) <= 0.08 * maxf(float(h.pk_a), 0.5)
		var same_p := absf(float(h.pk_p) - float(lh.pk_p)) <= 0.08 * maxf(float(h.pk_p), 0.01)
		rep = "same" if same_a and same_p else "varied"
	last_hit[h.id] = h
	var r := "HIT\t%.2f\t%d\t%s\t%.2f\t%d\t%s\t%d\t%.1f\t%.1f\t%.0f\t%.1f\t%.1f\t%.2f\t%s\t%s\t%s\t%.2f" % [float(h.t), int(h.id) % 100000, h.src,
		float(h.amount), int(h.tier), "kill" if h.kill else "", int(h.onset), float(h.pk_a), float(h.pk_p) * 100.0, float(h.pk_s) * 100.0,
		float(h.snap), float(h.rev) / maxf(float(h.ticks) / 120.0, 0.05), float(h.off), h.body, tell, rep, gap]
	rows.append(String(h.kind) + "\t" + r.substr(4))
	done_rows.append(h)

func _exit_tree() -> void:
	_write(true)

func _write(final: bool) -> void:
	if _done: return
	if final:
		_done = true
		for h in live: _finish(h)
		live.clear()
	var fa := FileAccess.open(out, FileAccess.WRITE)
	if fa: fa.store_string("\n".join(rows) + "\n"); fa.close()
	if final: print("[flinch403] %d hits, wrote %s" % [done_rows.size(), out])
