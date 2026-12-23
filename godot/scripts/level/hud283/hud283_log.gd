extends Node
## hud283 logger (`--hud283-log[=<secs>]`, with story-auto, --enemy-test=zone --story-from=<zone> --et-bot, or the boss
## test): every drawn frame it lists the HUD elements actually showing and their screen rects, then counts
##   overlap   two elements' rects cross by more than 12 % of the smaller one (the crosshair is ignored: it's the centre)
##   crowd     more than CROWD elements in one screen region (top-left, top, top-right, middle, bottom-left, bottom,
##             bottom-right)
##   pile      toast cards stacked at once
##   midcombo  a text element appearing while a hit chain is running (the player can't read it then)
## Combat frames are hud93.in_combat(). Prints one line per new overlap pair and a summary at exit (`[hud283] ...`).
## hud.gd panels are gated by the state that makes them draw (their nodes are always visible); other HUD layers
## (chain, Dodger ratings, hint cards, side-job timers, pickup ticks, Ping markers...) count when visible and opaque.
const CROWD := 4
var frames := 0
var cframes := 0
var over_frames := 0
var over_cframes := 0
var pairs := {}
var max_el := 0
var max_el_c := 0
var max_el_names := []
var crowd_frames := 0
var crowd_max := {}
var pile_max := 0
var mid := {}
var prev := {}
var secs := -1.0
var t := 0.0
var sub_over := 0
var per_el := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 200          # after the HUD, hud93 and hud283 have set this frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud283-log="): secs = float(a.get_slice("=", 1))

func _alpha(c: CanvasItem) -> float:
	var a := 1.0
	var n: Node = c
	while n != null and n is CanvasItem:
		if not (n as CanvasItem).visible: return 0.0
		a *= (n as CanvasItem).modulate.a * (n as CanvasItem).self_modulate.a if n == c else (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a

func _els() -> Dictionary:
	var h = Game.hud
	var out := {}
	if h == null or not h.visible: return out
	var h93 = h.get("h93")
	var gate := {
		vitals = (h93.vit_a if h93 else 1.0) > 0.1,
		objective = h.obj_text != "" and h.objective.modulate.a > 0.05,
		wallet = h.wallet_slide < 0.95,
		collect = h.wallet_slide < 0.95 and not h.collect_counts.is_empty(),
		boss = h.boss_a > 0.05 or h.boss_dead_t > 0.0,
		weapon = (h93.wpn_a if h93 else 1.0) > 0.1,
		wstrip = h.strip_t > 0.0,
		lvup = h.lv_t > 0.0,
		results = h.res_t > 0.0,
		saved = h.save_t > 0.0,
		prompt = h.prompt_a > 0.05,
		banner = h.banner_t > 0.0,
		subs = h.sub_a > 0.05 and h.sub_text != "",
	}
	for k in gate:
		if gate[k]:
			var c: Control = h.get(k)
			if c and c.is_visible_in_tree():
				var lr := content(h, k)
				if k == "vitals":
					# the hull ring is open at the bottom: its two lower tips reach lowest, the rest stays higher
					var parts := {ring = Rect2(7, 7, 154, 115), tipL = Rect2(28, 120, 20, 17), tipR = Rect2(120, 120, 20, 17), plates = Rect2(166, 32, 242, 92)}
					if preload("res://scripts/level/a11y497/a11y497.gd").big(): parts.plates = Rect2(166, 32, 222, 44); parts["strip"] = Rect2(176, 92, 262, 32)      # a11y497: the chain chip sits in the corner between them
					if h.hull <= 2: parts["repair"] = Rect2(110, 136, 92, 28)
					for pk in parts: out["vitals_" + pk] = c.get_global_transform() * (parts[pk] as Rect2)
					continue
				if lr.has_area(): out[k] = c.get_global_transform() * lr
				elif not (k in ["objective", "subs", "vitals", "boss"]): out[k] = c.get_global_rect()
	var st = Game.story
	if st and st.get("active"):
		var zs = st.get("zones"); var idx: int = int(st.get("index"))
		if zs is Array and idx >= 0 and idx < zs.size() and (zs[idx] as Dictionary).get("kind", "") == "" and ((zs[idx] as Dictionary).get("waves", []) as Array).size() > 0:
			out["waves"] = h.waves.get_global_transform() * Rect2(70, 6, 260, 38)
	if h.wp_a > 0.05 and h.wp_pos.x >= 0.0: out["ping_marker"] = Rect2(h.wp_pos - Vector2(36, 36), Vector2(72, 72))
	if _dp == null and Game.main:
		for n in Game.main.get_children():
			if n.get_script() and String(n.get_script().resource_path).ends_with("dodger_ping.gd"): _dp = n
	if _dp and is_instance_valid(_dp) and float(_dp.pip_a) > 0.01 and _dp.get("ui"): out["ping_pip"] = (_dp.ui as Control).get_global_transform() * _dp.pip_rect()
	var i := 0
	for c in h.toast_box.get_children():
		if c is Control and _alpha(c) > 0.05:
			out["toast%d" % i] = (c as Control).get_global_rect(); i += 1
	# everything else on the HUD's own root and on other canvas layers
	for c in h.root.get_children():
		if c is Control and not _known(h, c) and _alpha(c) > 0.05 and _size_ok(c):
			out[_nm(c)] = (c as Control).get_global_rect()
	var vs := get_viewport().get_visible_rect().size
	if _layers.is_empty() or Engine.get_process_frames() % 120 == 0: _layers = get_tree().root.find_children("*", "CanvasLayer", true, false)
	for layer in _layers:
		if not is_instance_valid(layer) or layer == h or not layer.visible: continue
		var src := _src(layer)
		var o: Node = layer if layer.get_script() else layer.get_parent()
		if src in ["menus", "cutscenes", "knockout", "touch_controls", "ui56", "gizmart"]: continue
		match src:
			"hit_chain":
				var r: Rect2 = o.chip_rect()
				if r.has_area(): out["chain"] = r
			"fight_reward":
				var r: Rect2 = o.stamp_rect()
				if r.has_area() and o.card.is_visible_in_tree(): out["clear_stamp"] = r
			"side_jobs":
				if not o.run.is_empty() and not o.job(o.run.id).is_empty(): out["job_card"] = preload("res://scripts/level/a11y497/a11y497.gd").card_rect(vs.x * 0.5, 22, 520, 84)
			"setpieces":
				if not o._card_info().is_empty(): out["setpiece_card"] = preload("res://scripts/level/a11y497/a11y497.gd").card_rect(vs.x * 0.5, 22, 540, 92)
			_:
				for c in layer.get_children():
					if c is Control and _alpha(c) > 0.05 and _size_ok(c):
						out[src + ":" + _nm(c)] = (c as Control).get_global_rect()
	return out

## The part of a hud.gd panel that is actually drawn (panel-local), mirroring its _draw_* function; empty = use the box.
func content(h, k: String) -> Rect2:
	match k:
		"vitals":
			var r := Rect2(7, 7, 401, 131)
			if h.hull <= 2: r = r.merge(Rect2(110, 136, 92, 28))
			return r
		"objective":
			var a: float = clampf(h.obj_t / 0.35, 0.0, 1.0)
			var r := Rect2()
			if h.obj_k > 0.0:
				var line: String = h.obj_text
				var cfs: int = preload("res://scripts/level/a11y497/a11y497.gd").fs(15)      # a11y497
				while line.length() > 8 and h.body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x > 400.0 * cfs / 15.0: line = line.substr(0, line.length() - 4) + "..."
				r = Rect2(30, 14, h.body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x + 62.0, 32)
				a *= 1.0 - h.obj_k
			if a > 0.01:
				var tw: float = h.body.get_string_size(h.obj_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
				var tw18: float = h.body.get_string_size(h.obj_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				if tw > 540.0 and tw18 <= 540.0: tw = tw18
				var two := tw > 540.0
				if two: tw = h.P496.even(h.body, h.obj_text, 540.0, 18)      # a1047: as drawn, not the full 540
				var card := Rect2(8, 14, clampf(tw + 92.0, 260.0, 640.0) + 22.0, 82.0 if two else 54.0)
				r = card if not r.has_area() else r.merge(card)
			return r
		"subs":
			var fs := 34 if h.sub_large else 25
			var wrap: float = preload("res://scripts/level/a11y497/a11y497.gd").sub_wrap() if h.sub_large else 620.0
			var sz: Vector2 = h.body.get_multiline_string_size(h.sub_text, HORIZONTAL_ALIGNMENT_CENTER, wrap, fs)
			var w := minf(wrap, sz.x) + 56.0
			var hh := sz.y + 28.0
			var r := Rect2(520 - w * 0.5, 160 - hh, w, hh)
			if h.sub_who != "": r = r.merge(Rect2(r.position.x + 18, r.position.y - 16 - (fs - 18), 200, 28))
			return r
		"results":      # the card, not its box
			return Rect2(24, 18, 370, 236 + preload("res://scripts/level/a11y497/a11y497.gd").v(0, 24))
		"boss":
			return Rect2(50, 12, 620, 62)
	return Rect2()

var _layers: Array = []
var _obj := ""
var obj_changes := 0
var obj_fight := 0
var obj_combo := 0
var obj_card_fight := 0
var _midlog := 0
var _dp: Node = null
func _src(layer: Node) -> String:
	if layer.get_script(): return String(layer.get_script().resource_path).get_file().get_basename()
	var p := layer.get_parent()
	if p and p.get_script(): return String(p.get_script().resource_path).get_file().get_basename()
	return String(layer.name)

func _known(h, c) -> bool:
	for k in ["vitals", "objective", "wallet", "collect", "boss", "weapon", "wstrip", "lvup", "results", "saved", "prompt", "banner", "subs", "waves", "waypoint", "threats", "flyer_layer", "cross", "toast_box"]:
		if h.get(k) == c: return true
	return c == h.vignette

func _size_ok(c: Control) -> bool:
	# full-screen overlays (vignettes, flashes, letterbox) aren't elements
	var vs := get_viewport().get_visible_rect().size
	var r := c.get_global_rect()
	return r.size.x > 4 and r.size.y > 4 and r.size.x * r.size.y < vs.x * vs.y * 0.5

func _nm(c: Node) -> String:
	return String(c.name).replace("@", "").left(22)

func _region(r: Rect2, vs: Vector2) -> String:
	var c := r.get_center()
	var cx := "left" if c.x < vs.x / 3.0 else ("right" if c.x > vs.x * 2.0 / 3.0 else "centre")
	var cy := "top" if c.y < vs.y / 3.0 else ("bottom" if c.y > vs.y * 2.0 / 3.0 else "middle")
	return cy + "-" + cx

func _process(dt: float) -> void:
	t += dt
	if secs > 0.0 and t > secs: _summary(); get_tree().quit(); return
	var h = Game.hud
	if h == null: return
	if Game.get("in_cutscene") or (get_tree().paused): return
	var els := _els()
	frames += 1
	var h93 = h.get("h93")
	var fight: bool = h93 != null and h93.in_combat()
	if fight: cframes += 1
	var n := 0
	for k in els: if not (String(k).begins_with("vitals_") and k != "vitals_ring"): n += 1
	if n > max_el: max_el = n
	if fight and n > max_el_c: max_el_c = n; max_el_names = els.keys().filter(func(k): return not (String(k).begins_with("vitals_") and k != "vitals_ring"))
	for k in els:
		var b := String(k).rstrip("0123456789")
		if not per_el.has(b): per_el[b] = 0
		per_el[b] += 1
	# overlaps
	var ks := els.keys()
	var any := false
	for a in ks.size():
		for b in range(a + 1, ks.size()):
			var ra: Rect2 = els[ks[a]]; var rb: Rect2 = els[ks[b]]
			var ix := ra.intersection(rb)
			if String(ks[a]).begins_with("vitals_") and String(ks[b]).begins_with("vitals_"): continue
			if ix.has_area() and ix.get_area() > 0.12 * minf(ra.get_area(), rb.get_area()):
				any = true
				var pk := "%s + %s" % [_base(ks[a]), _base(ks[b])]
				if not pairs.has(pk):
					pairs[pk] = {n = 0, c = 0}
					print("[hud283] new overlap %s at %.1f s (fight %s)%s" % [pk, t, fight, (" boss '%s' a %.2f dead_t %.2f" % [h.boss_name, h.boss_a, h.boss_dead_t]) if pk.contains("boss") else ""])
				pairs[pk].n += 1
				if fight: pairs[pk].c += 1
				if ks[a] == "subs" or ks[b] == "subs": sub_over += 1
	if any:
		over_frames += 1
		if fight: over_cframes += 1
	# crowding
	var vs := get_viewport().get_visible_rect().size
	var reg := {}
	for k in els:
		if String(k).begins_with("vitals_") and k != "vitals_ring": continue
		var rg := _region(els[k], vs)
		reg[rg] = reg.get(rg, 0) + 1
	var crowded := false
	for rg in reg:
		crowd_max[rg] = maxi(crowd_max.get(rg, 0), reg[rg])
		if reg[rg] > CROWD: crowded = true
	if crowded and fight: crowd_frames += 1
	var toasts := 0
	for k in els: if String(k).begins_with("toast"): toasts += 1
	if toasts > pile_max and toasts >= 3: print("[hud283] %d toast cards at once at %.1f s (fight %s)" % [toasts, t, fight])
	pile_max = maxi(pile_max, toasts)
	# arrivals mid-combo
	var chain := _chain()
	for k in els:
		if not prev.has(k) and chain >= 2:
			var b := String(k).rstrip("0123456789")
			if b in ["vitals", "weapon", "wallet", "collect", "ping_marker", "prompt", "waves", "chain"]: continue
			mid[b] = mid.get(b, 0) + 1
			if _midlog < 40:
				_midlog += 1
				print("[hud283] mid-combo arrival %s (chain %d) at %.1f s: %s" % [k, chain, t, _txt(String(k))])
	prev = els
	if h.obj_text != _obj:
		if _obj != "" and h.obj_text != "":
			obj_changes += 1
			if fight: obj_fight += 1
			if chain >= 2: obj_combo += 1
			print("[hud283] objective change at %.1f s (fight %s, chain %d): %s" % [t, fight, chain, h.obj_text.left(60)])
		_obj = h.obj_text
	# the full objective card (not the chip) up during a fight
	if fight and h.obj_text != "" and h.obj_k < 0.99: obj_card_fight += 1

var _hc: Node = null
var _listed := false
func _chain() -> int:
	if _hc == null or not is_instance_valid(_hc):
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if n.get_script() and String(n.get_script().resource_path).ends_with("hit_chain.gd"): _hc = n
		if not _listed:
			_listed = true
			for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
				var sp: String = String(n.get_script().resource_path) if n.get_script() else "-"
				var par: Node = n.get_parent()
				var ps: String = String(par.get_script().resource_path).get_file() if par and par.get_script() else "-"
				var kids := []
				for c in n.get_children(): kids.append("%s(%s%s)" % [c.name, c.get_class(), ("," + String(c.get_script().resource_path).get_file()) if c.get_script() else ""])
				print("[hud283] layer %-24s %3d %s parent %s/%s children %s" % [n.name, n.layer, sp.get_file(), par.name if par else "-", ps, ", ".join(kids).left(300)])
	if _hc == null: return 0
	return int(_hc.chain)

func _base(k) -> String:
	var b := String(k).rstrip("0123456789")
	return "vitals(" + b.substr(7) + ")" if b.begins_with("vitals_") else b

func _txt(k: String) -> String:
	var h = Game.hud
	if k == "subs": return "%s: %s" % [h.sub_who, h.sub_text.left(60)]
	if k == "objective": return h.obj_text.left(60)
	if k == "banner": return h.banner_title
	if k.begins_with("toast"):
		var i := int(k.substr(5)); var n := 0
		for c in h.toast_box.get_children():
			if c is Control and _alpha(c) > 0.05:
				if n == i:
					var tx := []
					for l in c.find_children("*", "Label", true, false): tx.append((l as Label).text)
					return "card %.0fx%.0f px (%s)" % [(c as Control).get_global_rect().size.x, (c as Control).get_global_rect().size.y, "one-line" if (c as Control).size.y <= 63.0 else "with text"]
				n += 1
	if k.contains(":Label"):
		for layer in _layers:
			if is_instance_valid(layer) and _src(layer) == k.get_slice(":", 0):
				for c in layer.get_children():
					if c is Label and _alpha(c) > 0.05: return (c as Label).text.left(50)
	return ""

func _exit_tree() -> void:
	_summary()

var _done := false
func _summary() -> void:
	if _done: return
	_done = true
	print("[hud283] summary: frames %d (fight %d)  overlap frames %d (fight %d)  max elements %d (fight %d: %s)  crowded fight frames (>%d in a region) %d  toasts at once max %d  subtitle overlaps %d" % [frames, cframes, over_frames, over_cframes, max_el, max_el_c, ",".join(max_el_names), CROWD, crowd_frames, pile_max, sub_over])
	for pk in pairs: print("[hud283] overlap %-40s frames %5d (fight %5d)" % [pk, pairs[pk].n, pairs[pk].c])
	print("[hud283] region max: %s" % [crowd_max])
	print("[hud283] objective: changes %d (in a fight %d, mid-combo %d), full card up in fight frames %d" % [obj_changes, obj_fight, obj_combo, obj_card_fight])
	print("[hud283] arrived mid-combo: %s" % [mid])
	var pe := []
	for k in per_el: pe.append("%s %.0f%%" % [k, 100.0 * per_el[k] / maxf(frames, 1)])
	print("[hud283] on screen share: %s" % [", ".join(pe)])
