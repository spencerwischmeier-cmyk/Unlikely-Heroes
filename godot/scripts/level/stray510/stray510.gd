extends RefCounted
## stray510: smoke, sparks, mist, leaves, dust and two warm lamps back where they belong (PC). Area files with four or
## more z's build before the Spread pass moves the areas (areas.gd is_late), so what vfx76, air150 and light75 read off
## the level then (props, islands) is still at its ORIGINAL place, 14 to 45 m from where the area ends up.
## `shift()` is what to add to such a position. Positions typed in as final world coordinates need nothing.
## `--no-stray510` leaves everything where it was; phones are unchanged.

const Device := preload("res://scripts/device.gd")
const Spread := preload("res://scripts/level/layout/spread.gd")
const V495 := preload("res://scripts/level/vfix495/vfix495.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-stray510")

static func wanted() -> bool:
	return ON and Device.tier() == "pc"

## for a position read off the level while building: nothing to add when vfix495 already builds these files after Spread
static func shift(p: Vector3) -> Vector3:
	return Vector3.ZERO if V495.on("order") else typed(p)

## how far the area holding `p` (an original position typed into the file, or read before Spread) moves
static func typed(p: Vector3) -> Vector3:
	return Spread.offset(Spread.group_at(p)) if wanted() else Vector3.ZERO

static func shift2(c: Vector2, y := 0.0) -> Vector3:
	return shift(Vector3(c.x, y, c.y))
