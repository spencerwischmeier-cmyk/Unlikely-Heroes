extends RefCounted
## roost559 (`--no-roost559` = off; PC only): the decks of the two hidden roosts at the ends of the Pop Line and Twin Lines
## (areas/w_secrets.gd). The warm glowing slab meant as a lit edge lay 4 cm above the deck, so the whole floor was one flat bright
## yellow and Vesk's feet sank into it. It is now a lit band round the deck's edge, tall enough to be noticed from the rails that
## lead there (that glow is the hint that something is up here), and the floor is the plank top the Gull Nest already has (plat173). Colliders, sizes and the parapets are untouched.
const Device := preload("res://scripts/device.gd")
const P := preload("res://scripts/level/plat173/plat173.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-roost559")

const BAND := 0.24      # m, height of the lit edge

static func dress(deck: MeshInstance3D, rim: MeshInstance3D) -> void:
	if not ON or Device.tier() != "pc" or Device.lite(): return
	var size := (deck.mesh as BoxMesh).size
	var band := BoxMesh.new(); band.size = Vector3(size.x + 0.14, BAND, size.z + 0.14)      # a new mesh, L.box may share the old one
	if rim.mesh.surface_get_material(0): band.material = rim.mesh.surface_get_material(0)
	rim.mesh = band
	rim.position.y = deck.position.y + size.y * 0.5 - 0.01 - BAND * 0.5
	if not OS.get_cmdline_user_args().has("--no-plat173"): P.apply(deck, "planks_drift")
