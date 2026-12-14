extends RefCounted
## fix371 (`--no-fix371` = off), part 1: the plaza market stalls are camera units.
## Beta pass 49 item 3: in the plaza fight the lens sat low beside the SKY-FRUIT stall and its dark wood back wall / counter covered the
## left half of the picture for 2 frames. plaza.gd stall() builds three identical stalls (SKY-FRUIT, PROP-POPS, HATS FOR HEADS) and
## _merge_static then merges every primitive into one mesh per material, so a stall had no mesh of its own: cam187 only found cloth
## pieces (and the merged cloth spans the whole plaza, over its 12 m unit cap), and the wood wall, counter and posts were never units.
## Now every primitive of a stall (counter, top, cloth, back wall, posts, roof slats, valances, goods on the counter and shelf, lantern)
## takes cam325's awning route: they merge on their own per stall (one mesh per material, about +10 draw calls a stall) and each stall
## is one cam187 unit, hidden by the usual COVER rule (4 of 15 picture rays, or the lens inside it). Goods hide with their stall (a
## first try kept the small goods and left fruit floating in the air when the stall hid). The stall bot (a character) stays.
## Colliders are untouched. Signs are not touched. PC / web only: cam187 does not run on the phone build, so phones merge as before.
const C325 := preload("res://scripts/level/cam325/cam325.gd")
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix371")

## plaza.gd stall(): pieces made from index `from` of plaza._made belong to stall `title`
static func mark(made: Array, from: int, title: String) -> void:
	if not ON or not C325.ON or Device.phone(): return
	for i in range(from, made.size()):
		var mi := made[i] as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		C325.mark_awning(mi, "stall371:" + title)
