## gate421: gates, barriers and story blockers open on cue and never trap anyone. `--no-gate421` turns it off.
##
## What the audit found (report: manager/gate421): every story gate, locked rail and the cargo lift opens 0.01 s after
## its zone clears (the lift at the lift set piece's clear, by design), nothing traps Vesk, a bot or a citizen, and a
## Continue puts every blocker in the right state. One thing read wrong: on Continue, `story._resume()` opens the gates
## of finished zones with the same 1.2 s sink as a live clear, so a done zone's force field was still seen sinking
## (and its unlock chime and ring went off) for about half a second after the title faded, sometimes in view of the
## Continue spot (yard_west from the Container Row). The Crane Yard arena doors also slid open, siren and all, from
## shut on every Continue past the Row.
##
## Fix (existing pieces only): on `Game.progress_restored`, a gate the restore just opened is already gone: hidden at
## once with its colliders freed (its tween still frees the node), and the arena doors whose field is gone stand fully
## open with the green lock light, as they end after a live opening, without the siren.
extends Node

static var ON := true

var L: Node
var refs := {}      # gate id -> its field node, as built

static func build(level: Node) -> void:
	ON = not OS.get_cmdline_user_args().has("--no-gate421")
	if not ON: return
	var me := new(); me.name = "Gate421"; me.L = level
	level.add_child(me)

func _ready() -> void:
	refs = (L.get("gates") as Dictionary).duplicate()
	Game.progress_restored.connect(_restored)

func _restored(_done: Array) -> void:
	var gates: Dictionary = L.get("gates")
	for id in refs:
		var n = refs[id]
		if gates.has(id) or n == null or not is_instance_valid(n): continue
		(n as Node3D).visible = false
		for sb in (n as Node).find_children("*", "StaticBody3D", true, false): sb.queue_free()
	var yl: Node = L.find_child("YardLife", true, false)
	if yl == null or not (yl.get("doors") is Array): return
	for d in yl.doors:
		if gates.has(d.id) or float(d.open) >= 1.0: continue
		d.open = 1.0
		d.l.position = d.l0 + Vector3(-2.6, 0, 0)
		d.r.position = d.r0 + Vector3(2.6, 0, 0)
		if d.has("lock"): Kit.set_glow(d.gate, "lock_light", Color(0.4, 1, 0.45), 4.0)
