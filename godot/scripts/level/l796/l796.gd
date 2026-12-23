extends RefCounted
## l796 (`--no-l796`, PC only): people kept waiting for someone wait calmly. Whoever is picked for a chat (life495) or to be handed a crate
## (life495_cargo) has their standing about stretched to 18-22 s, and whatever clip they were in stretched with it: a cheer's
## hop or a wave went on until the other one got there, up to 9 s. The gesture now ends as it would have, and then they stand,
## with a look round now and then. No new clips; who meets whom, when, and how long they wait are unchanged.
const LOUD := ["hop", "wave", "shout"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l796") and preload("res://scripts/device.gd").tier() == "pc"
static var LOG: bool = OS.get_cmdline_user_args().has("--l796-log")      # prints how long each wait was spent hopping or waving (also with --no-l796)
const WAVE := 1.7                     # s a stall keeper's or bystander's wave lasts
static var _list: Array = []          # crowd people (dictionaries) being kept waiting
static var _rng := RandomNumberGenerator.new()      # its own, so nobody else's dice shift
static var stats := {held = 0, calmed = 0, looks = 0}

## Call BEFORE their time is stretched.
static func hold(p: Dictionary) -> void:
	if not ON and not LOG: return
	if not p.has("l796"): _list.append(p)
	p.l796 = {left = clampf(float(p.t), 0.3, 1.2), next = _rng.randf_range(2.0, 4.0), loud = 0.0, all = 0.0}
	stats.held += 1

## Every frame, from life495.
static func step(crowd: Node, dt: float) -> void:
	for i in range(_list.size() - 1, -1, -1):
		var p: Dictionary = _list[i]
		if not _waiting(p):
			if LOG and p.has("l796"): print("[l796] wait %.1f s, loud %.1f s" % [p.l796.all, p.l796.loud])
			p.erase("l796"); _list.remove_at(i); continue
		if p.has("l495_wave"): continue              # the hello as the other one comes up (life495 ends it)
		var h: Dictionary = p.l796
		h.all = float(h.all) + dt
		if p.anim in LOUD: h.loud = float(h.loud) + dt
		if not ON: continue
		if p.anim in LOUD:
			h.left = float(h.left) - dt
			if float(h.left) <= 0.0: crowd._play(p, "idle", 0.35); stats.calmed += 1
			continue
		h.next = float(h.next) - dt
		if float(h.next) > 0.0: continue
		if p.anim == "idle": crowd._play(p, "look", 0.35); h.next = _rng.randf_range(1.8, 2.8); stats.looks += 1
		elif p.anim == "look": crowd._play(p, "idle", 0.35); h.next = _rng.randf_range(3.0, 5.0)

## still standing there for someone on their way over
static func _waiting(p: Dictionary) -> bool:
	if p.state != "react": return false
	if p.has("l495"): return p.l495.phase == "walk" and p.l495.go != null
	if p.has("l495c"): return p.l495c.st == "carry" and p.l495c.to != null and is_same(p.l495c.to, p)
	return false

## The docks' and plaza's fixed folk and cart keepers (life.gd): a wave they pick ends after WAVE and they stand until their next pick,
## instead of waving on for the 2-5 s the pick lasts (or twice that when it came up again).
static func short(life: Object, a: Dictionary, dt: float) -> void:
	if not ON: return
	if a.clip != "wave": a.erase("l796w"); return
	a.l796w = float(a.get("l796w", 0.0)) + dt
	if float(a.l796w) > WAVE:
		a.erase("l796w"); life._clip(a, "idle", 1.0)
		if LOG: print("[l796] a wave ended, %.1f s of it cut" % maxf(float(a.t), 0.0))

## a new level: the old one's people go
static func clear() -> void:
	_list.clear()
