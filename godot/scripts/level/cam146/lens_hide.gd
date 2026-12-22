extends RefCounted
## cam146: hide / show a mesh through its render layers, counted, so two systems (fix142's arena blocks, cam146's lens
## clearing) can hide the same mesh and it comes back only when the last one lets go. No allocations after the first use.
const Y501 := preload("res://scripts/level/yard501/yard501.gd")   # yard501: a block's glowing lip goes with it
const G659 := preload("res://scripts/level/g659/g659.gd")   # g659: a door's ribs, trim and frame go with its slab
static func hide(m: VisualInstance3D) -> void:
	var lip := Y501.lip_of(m)
	if lip: hide(lip)
	for p in G659.take(m): _off(p)
	_off(m)

static func _off(m: VisualInstance3D) -> void:
	var n := int(m.get_meta(&"c146_n", 0))
	if n == 0:
		m.set_meta(&"c146_lay", m.layers)
		set_layers(m, 0)
	m.set_meta(&"c146_n", n + 1)

static func show(m: VisualInstance3D) -> void:
	var lip := Y501.lip_of(m)
	if lip: show(lip)
	for p in G659.give(m): _back(p)
	_back(m)

static func _back(m: VisualInstance3D) -> void:
	var n := int(m.get_meta(&"c146_n", 0)) - 1
	if n > 0:
		m.set_meta(&"c146_n", n)
		return
	if m.has_meta(&"c146_lay"):
		set_layers(m, int(m.get_meta(&"c146_lay")))
		m.remove_meta(&"c146_lay")
	m.remove_meta(&"c146_n")

## Changes a mesh's render layers without tripping Godot 4.7's light-pairing bug. On Forward+ the renderer does not unpair a
## lit mesh before its layer mask changes; when the mask drops the light's layers, the later unpair skips (masks no longer
## match) and the light keeps a dangling pointer to the mesh: "BUG, indexing did not unpair geometries from light", then a
## hard crash once that mesh is freed (Spencer's PC, mid-fight in the plaza). Hiding the instance first unpairs it cleanly
## with the old mask; showing it again re-pairs with the new one. Use this for every runtime `layers` change.
static func set_layers(m: VisualInstance3D, v: int) -> void:
	if v & 1 != 0 and m.has_meta(&"d358"): v = (v & ~1) | (1 << 18)     # decal358: a character hidden while it moved everyone off the stains' layer
	if m.layers == v: return
	var rid := m.get_instance()
	var shown := m.is_visible_in_tree() and rid.is_valid()
	if shown: RenderingServer.instance_set_visible(rid, false)
	m.layers = v
	if shown: RenderingServer.instance_set_visible(rid, true)
