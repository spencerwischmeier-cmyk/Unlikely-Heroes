extends RefCounted
## snd50 (2026-12-05): a sound of its own for each kind of react44 prop, played AT the prop (positional) with a base pitch
## per kind plus random pitch / volume so a pile of cans never sounds like one can twice:
##   tin cans and cones   s50_can_tumble   (bottles a bright high one, cones a hollow low one)
##   buckets, pipes       s50_bucket_clang (a pipe rings higher)
##   scrap and gears      impact_metal + a little debris / tink
##   crates               s50_crate_thud
##   foliage (tufts, hedges brushed)  s50_foliage_rustle (volume follows how hard he ran through it)
##   hanging lanterns     s50_lantern_creak + a lantern clink
##   puddles              s50_splash (oil puddles lower and duller)
## Every function returns false when it did not play (pass off, sound missing), and react44.gd then plays what it always did.
## `--no-snd50` turns these off with the rest of snd50 (systems/ambient_emitters.gd).

const AE := preload("res://scripts/systems/ambient_emitters.gd")

static func _pos(it: Dictionary) -> Vector3:
	if it.kind == "knock" and it.has("node") and is_instance_valid(it.node): return (it.node as Node3D).global_position
	return it.home + Vector3(0, 0.5, 0)

## a knocked prop hit something (kicked, or bounced on the floor); `power` 0..1
static func knock(it: Dictionary, power: float) -> bool:
	if not AE.on(): return false
	var p := _pos(it)
	var sub: String = it.sub
	var db := -8.0 + 5.0 * power
	match sub:
		"can_red": return AE.play3("s50_can_tumble", p, db, 1.0, 0.14, 0.1)
		"can_blue": return AE.play3("s50_can_tumble", p, db, 1.12, 0.12, 0.1)
		"can_vend": return AE.play3("s50_can_tumble", p, db + 1.0, 1.05, 0.1, 0.1)
		"bottle": return AE.play3("s50_can_tumble", p, db - 3.0, 1.32, 0.1, 0.1)
		"cone": return AE.play3("s50_can_tumble", p, db - 1.0, 0.78, 0.1, 0.1)
		"bucket": return AE.play3("s50_bucket_clang", p, db, 0.95, 0.1, 0.12)
		"bucket_o": return AE.play3("s50_bucket_clang", p, db, 1.1, 0.1, 0.12)
		"pipe": return AE.play3("s50_bucket_clang", p, db - 1.0, 1.4, 0.08, 0.12)
		"gear":
			AE.play3("impact_metal", p, db - 8.0, 1.25, 0.1, 0.1)
			return AE.play3("armor_tink", p, db - 5.0, 1.0, 0.1, 0.1)
		"scrap":
			AE.play3("impact_metal", p, db - 7.0, 0.9, 0.12, 0.1)
			return AE.play3("debris", p, db - 6.0, 1.1, 0.1, 0.2)
		"crate_g": return AE.play3("s50_crate_thud", p, db, 1.0, 0.1, 0.12)
	return AE.play3("s50_crate_thud", p, db - 2.0, 1.15, 0.1, 0.12)

## a hanging or springy prop was pushed (react44 `hit`): foliage rustles, lanterns creak. false for the kinds that keep their old sound
static func hit(it: Dictionary, power: float) -> bool:
	if not AE.on(): return false
	var p := _pos(it)
	match it.fx:
		"leaf":
			var big: bool = it.sub == "shrub"
			return AE.play3("s50_foliage_rustle", p, -11.0 + 5.0 * clampf(power, 0.0, 1.0) + (1.5 if big else 0.0), 0.9 if big else 1.08, 0.1, 0.16)
		"creak":
			AE.play3("mk_lantern_clink", p, -14.0, 1.0, 0.12, 0.2)
			return AE.play3("s50_lantern_creak", p, -9.0 + 3.0 * clampf(power, 0.0, 1.0), 1.0, 0.1, 0.5)
	return false

static func splash(it: Dictionary, power: float) -> bool:
	if not AE.on(): return false
	var oil: bool = it.sub != "water"
	return AE.play3("s50_splash", it.home + Vector3(0, 0.1, 0), -9.0 + 4.0 * power - (3.0 if oil else 0.0), 0.8 if oil else 1.0, 0.12, 0.2)
