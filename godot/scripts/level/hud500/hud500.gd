extends RefCounted
## hud500: in a fight something in the HUD's state changes nearly every frame (heat, a cooldown, a bot's health), and one
## change redrew all eight panels every frame: hull, sprockets, collectibles and weapon alone took about 2.5 ms on the test
## box. Now each panel has its own short list of what it shows (key) and is redrawn when that changes, or every frame
## while it plays an animation of its own (moving). Every panel is still redrawn every 6th frame as before, so
## anything not listed (a settings change) shows within a tenth of a second. Subtitles get the same rule.
## `--no-hud500`: the old way. `--hud500-log`: redraws per panel every 10 s.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hud500")
static var LOG: bool = OS.get_cmdline_user_args().has("--hud500-log")
static var BLIND: bool = OS.get_cmdline_user_args().has("--hud500-blind")      # the check's own check: panels never redrawn

var last := {}
var n := {}
var frames := 0

## the panels to redraw this frame; `every`: the slow beat (6, or 15 all together on phones)
func run(h, slow: Dictionary, together: bool) -> void:
	var f := Engine.get_process_frames()
	var i := 0
	for name in slow:
		var beat: bool = (f % 15 == 0) if together else ((f + i) % 6 == 0)
		i += 1
		var k: Array = key(h, name)
		var changed: bool = last.get(name) != k
		if changed: last[name] = k
		if BLIND and f > 200: continue
		if changed or beat or moving(h, name):
			slow[name].queue_redraw()
			if LOG: n[name] = n.get(name, 0) + 1
	if LOG:
		frames += 1
		if frames % 600 == 0: print("[hud500] redraws in 600 frames: ", n); n = {}

static func key(h, name: String) -> Array:
	match name:
		"vitals":
			var p = h.player
			var k := [h.hull, h.hull_max, h.hull_pop, h.heal_t, h.cell_flash.duplicate()]
			if p:
				var j: int = int(p.get("jumps")) if p.get("jumps") != null else 0
				var dcd = p.get("dash_cd")
				k.append(j)
				k.append(j >= 2 and p.velocity.y < 0.0 and Input.is_action_pressed("jump") and not p.is_on_floor())
				k.append(snappedf(clampf(1.0 - float(dcd) / 0.6, 0.0, 1.0), 0.02) if dcd != null else 1.0)
			return k
		"objective": return [h.obj_text, h.obj_k]
		"wallet": return [h.wallet_pop, h.wallet_slide, int(round(h.nut_shown)), h.nut_gain_n, clampf(h.nut_gain_t / 0.4, 0.0, 1.0)]
		"collect": return [h.collect_counts.hash(), h.collect_pop, h.wallet_slide]
		"weapon":
			var c = h.combat
			if c == null or not c.has_method("weapon_name"): return []
			var id: String = c.current
			var k := [id, h.prev_wpn, c.level(id), h.wpn_pop, h.swap_t, h.lvl_pop, h.ammo_pop, c.overheated, c.xp_frac(id), snappedf(h.heat_shown, 0.002)]
			if c.uses_ammo(id): k.append(c.ammo(id)); k.append(c.max_ammo(id))
			if c.has_method("secondary_state"):
				var s: Dictionary = c.secondary_state()
				k.append_array([s.on, s.ready, s.count, s.max, s.name, snappedf(s.frac, 0.01)])
			return k
		"waves":
			var st = Game.story
			if st == null or not st.get("active"): return [false]
			return [st.get("index"), st.get("wave"), h.wave_pop, _left(st)]
		"saved": return [h.save_t > 0.0]
		"prompt": return [h.prompt_a, h.prompt_text]
		"subs": return [h.sub_a, h.sub_text, h.sub_who, h.sub_col, h.sub_large, h.sub_solid] + h.I675.key() if h.sub_a > 0.0 else [0.0] + h.I675.key()
	return []

static func _left(st) -> int:
	var left := 0
	for b in st.get("alive"):
		if is_instance_valid(b) and not b.get("dead"): left += 1
	return left

## something in this panel moves by itself right now
static func moving(h, name: String) -> bool:
	match name:
		"vitals": return h.hull <= 2
		"objective": return h.obj_text != "" and h.obj_t < 3.0
		"wallet": return h.gear_spin > 0.0
		"weapon":
			var c = h.combat
			if c == null or not c.has_method("weapon_name"): return false
			var id: String = c.current
			return c.overheated or (c.uses_ammo(id) and c.ammo(id) * 4 <= c.max_ammo(id))
		"waves":
			var st = Game.story
			return st != null and st.get("active") and _left(st) == 0
		"saved": return h.save_t > 0.0
		"prompt": return h.prompt_a > 0.0 and h.prompt_text != ""
	return false
