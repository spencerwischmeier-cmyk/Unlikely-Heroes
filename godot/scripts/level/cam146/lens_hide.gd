extends RefCounted
## cam146: hide / show a mesh through its render layers, counted, so two systems (fix142's arena blocks, cam146's lens
## clearing) can hide the same mesh and it comes back only when the last one lets go. No allocations after the first use.
static func hide(m: VisualInstance3D) -> void:
	var n := int(m.get_meta(&"c146_n", 0))
	if n == 0:
		m.set_meta(&"c146_lay", m.layers)
		m.layers = 0
	m.set_meta(&"c146_n", n + 1)

static func show(m: VisualInstance3D) -> void:
	var n := int(m.get_meta(&"c146_n", 0)) - 1
	if n > 0:
		m.set_meta(&"c146_n", n)
		return
	if m.has_meta(&"c146_lay"):
		m.layers = int(m.get_meta(&"c146_lay"))
		m.remove_meta(&"c146_lay")
	m.remove_meta(&"c146_n")
