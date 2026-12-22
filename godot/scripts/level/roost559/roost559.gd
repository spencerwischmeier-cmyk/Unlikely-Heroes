extends RefCounted
## roost559 (`--no-roost559` = off; PC only): the decks of the two hidden roosts at the ends of the Pop Line and Twin Lines
## (areas/w_secrets.gd). The warm glowing slab meant as a lit edge lay 4 cm above the deck, so the whole floor was one flat bright
## yellow and Vesk's feet sank into it. It now sits just under the deck's top and shows as a lit line round the edge, and the floor is
## the plank top the Gull Nest already has (plat173). Colliders, sizes and the parapets are untouched.
const Device := preload("res://scripts/device.gd")
const P := preload("res://scripts/level/plat173/plat173.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-roost559")

static func dress(deck: MeshInstance3D, rim: MeshInstance3D) -> void:
	if not ON or Device.tier() != "pc" or Device.lite(): return
	rim.position.y = deck.position.y + (deck.mesh as BoxMesh).size.y * 0.5 - 0.06
	if not OS.get_cmdline_user_args().has("--no-plat173"): P.apply(deck, "planks_drift")
