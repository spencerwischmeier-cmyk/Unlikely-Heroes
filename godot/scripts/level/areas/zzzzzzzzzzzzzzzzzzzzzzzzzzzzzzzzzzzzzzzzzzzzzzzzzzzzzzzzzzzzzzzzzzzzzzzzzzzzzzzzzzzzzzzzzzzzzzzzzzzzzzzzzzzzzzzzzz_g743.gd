extends RefCounted
## g743: late file. The rock under the raised decks (level/g743/g743_rock.gd). PC only, `--no-g743` = off.
const G := preload("res://scripts/level/g743/g743.gd")

static func build(L) -> void:
	if not G.ON: return
	var n: Node3D = load("res://scripts/level/g743/g743_rock.gd").new(); n.name = "G743Rock"; L.add_child(n)
