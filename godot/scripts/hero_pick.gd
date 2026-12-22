extends RefCounted
## Which main hero the game uses (2026-12-07): the masked dome-suit hero (concept J2a: a small furry pilot under a
## glass dome with a rebreather, in a teal-and-brass suit with twin turbine jets) or Vesk (`--hero-vesk`).
## Both models share Vesk's bone names and clip names (art/meshy/build_hero_dome.py), so player.gd, vesk_anim.gd
## and cutscene/vesk_actor.gd drive either one; only the files and a few body measurements differ.

static func dome() -> bool:
	# pack515: the website's build leaves Vesk's old files out (web/drop_unused.py), so the switch does nothing there
	return not OS.get_cmdline_user_args().has("--hero-vesk") or not ResourceLoader.exists("res://models/vesk.glb")

static func model() -> String:
	return "res://models/hero_dome.glb" if dome() else "res://models/vesk.glb"

static func moves() -> String:
	return "res://models/hero_dome_moves.res" if dome() else "res://models/vesk_moves.res"

static func cs_anims() -> String:
	return "res://models/hero_dome_cs_anims.glb" if dome() else "res://models/vesk_cs_anims.glb"

## jet nozzles in the player's body space (x is mirrored per side) and the flame tilt (radians about +X; 0 = straight down)
static func nozzle() -> Vector3:
	return Vector3(0.56, 1.26, -0.40) if dome() else Vector3(0.17, 0.86, -0.36)

static func nozzle_tilt() -> float:
	return deg_to_rad(62.0) if dome() else 0.0
