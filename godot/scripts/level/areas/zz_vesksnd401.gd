extends RefCounted
## vesksnd401 (Vesk's own sounds sit right in the mix): see scripts/level/vesksnd401/vesksnd401.gd.
## Adds the PC pan node (not on phones) and, with `--vesksnd401-log`, the logger.
static func build(L) -> void:
	var V := preload("res://scripts/level/vesksnd401/vesksnd401.gd")
	if V.ON and preload("res://scripts/device.gd").tier() == "pc":
		var n := Node.new(); n.name = "Vesksnd401Pan"; n.set_script(preload("res://scripts/level/vesksnd401/vesksnd401_pan.gd"))
		L.add_child(n)
	if V.LOG:
		var p := Node.new(); p.name = "Vesksnd401Log"; p.set_script(preload("res://scripts/level/vesksnd401/vesksnd401_log.gd"))
		L.add_child(p)
