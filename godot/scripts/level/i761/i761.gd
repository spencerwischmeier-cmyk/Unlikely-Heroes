extends RefCounted
## i761 (level 1, PC tier): more of what looks shootable answers a hit: crates, barrels, cable spools, luggage carts, market goods,
## handcarts, net racks and the mast's electrics stood stiff. Only the list is here; i656.gd finds them and moves them.
## `--no-i761` = off (so does `--no-i656`). Report: /mnt/project-files/manager/i761/report.md.
## Looks only: no colliders, cover, loot, reward or damage changes. Crates that break (systems/crates.gd, magnet crates) and the
## hazard barrels have their own answer and are left out, and so is anything that rides on a moving platform.
static var OFF: bool = OS.get_cmdline_user_args().has("--no-i761")
static func on() -> bool: return not OFF

## as i656's WANT, except that a "rock" thing tips up on its far edge and its size is how high that edge lifts (m).
## A last entry "spark" = a few sparks from the spot that was hit.
const BATCHES := {               # by the end of the batch's node name
	"dk_crates_a": ["rock", "props", 0.06, 15.0, 4.0, "s50_crate_thud", -13.0, 0.8],
	"dk_crates_b": ["rock", "props", 0.06, 15.0, 4.0, "s50_crate_thud", -13.0, 0.8],
	"mk_crate_stack": ["rock", "props", 0.065, 16.0, 4.0, "s50_crate_thud", -14.0, 1.0],
	"mk_crate_spill": ["rock", "props", 0.06, 17.0, 4.5, "s50_crate_thud", -15.0, 1.1],
	"mk_crate_fruit": ["rock", "props", 0.065, 17.0, 4.5, "s50_crate_thud", -15.0, 1.2],
	"dk_barrels": ["rock", "props", 0.055, 14.0, 3.6, "s50_crate_thud", -13.0, 0.72],
	"mk_barrels": ["rock", "props", 0.055, 14.0, 3.6, "s50_crate_thud", -13.0, 0.78],
	"mk_barrel": ["rock", "props", 0.065, 14.0, 3.4, "s50_crate_thud", -13.0, 0.85],
	"kit_barrel": ["rock", "props", 0.065, 14.0, 3.4, "s50_bucket_clang", -15.0, 0.7],
	"kit_crate_small": ["rock", "props", 0.065, 16.0, 4.0, "s50_crate_thud", -14.0, 1.0],
	"kit_crate_large": ["rock", "props", 0.06, 14.0, 4.0, "s50_crate_thud", -13.0, 0.8],
	"luggage_cart": ["rock", "props", 0.06, 15.0, 3.0, "a35_rattle", -13.0, 0.85],
	"mk_jars": ["rock", "props", 0.065, 18.0, 3.4, "impact_stone", -15.0, 1.5],
	"mk_baskets": ["sack", "props", 0.12, 18.0, 6.0, "s496_goods", -11.0, 1.0],
	"mk_stools": ["rock", "props", 0.07, 17.0, 3.6, "s50_crate_thud", -16.0, 1.45],
	"mk_rug_rolls": ["sack", "props", 0.05, 15.0, 6.0, "s496_cloth", -10.0, 0.8],
	"mk_tarp_pile": ["sack", "props", 0.08, 15.0, 6.5, "s496_cloth", -10.0, 0.75],
	"mk_produce_table": ["rock", "props", 0.035, 17.0, 4.2, "s496_goods", -11.0, 0.95],
	"mk_spice_shelf": ["rock", "props", 0.025, 18.0, 4.0, "s496_goods", -11.0, 1.1],
	"mk_handcart": ["rock", "props", 0.06, 12.0, 3.0, "a35_rattle", -13.0, 0.75],
	"mk_handcart_tipped": ["rock", "props", 0.06, 13.0, 3.6, "a35_rattle", -13.0, 0.7],
	"mk_hover_barrow": ["rock", "props", 0.065, 11.0, 2.6, "a35_rail_wobble", -14.0, 0.8],
	"mk_cargo_trike": ["rock", "props", 0.065, 11.0, 3.0, "a35_rail_wobble", -14.0, 0.7],
	"dk_net_rack": ["flat", "props", 0.03, 14.0, 2.4, "s496_cloth", -11.0, 0.85],
	"ms_cable_drum": ["rock", "props", 0.03, 13.0, 4.0, "s50_crate_thud", -12.0, 0.6],
	"ms_junction": ["flat", "props", 0.012, 26.0, 5.0, "a35_rattle", -13.0, 1.2, "spark"],
	"ms_transformer": ["flat", "props", 0.008, 28.0, 5.0, "a35_rattle", -12.0, 0.8, "spark"],
}
const MODELS := {                # single pieces, by the model file their mesh comes from
	"res://models/docks/crates.glb": ["rock", "props", 0.06, 15.0, 4.0, "s50_crate_thud", -13.0, 0.8],
	"res://models/docks/barrels.glb": ["rock", "props", 0.055, 14.0, 3.6, "s50_crate_thud", -13.0, 0.72],
	"res://models/docks/cable_spool.glb": ["rock", "props", 0.035, 13.0, 4.0, "s50_crate_thud", -12.0, 0.62],
	"res://models/docks/hazard_barrier.glb": ["rock", "props", 0.06, 17.0, 3.4, "a35_rattle", -14.0, 1.0],
	"res://models/kit/barrel.glb": ["rock", "props", 0.065, 14.0, 3.4, "s50_bucket_clang", -15.0, 0.7],
	"res://models/kit/crate_small.glb": ["rock", "props", 0.065, 16.0, 4.0, "s50_crate_thud", -14.0, 1.0],
	"res://models/kit/crate_large.glb": ["rock", "props", 0.06, 14.0, 4.0, "s50_crate_thud", -13.0, 0.8],
}

static func model(d: MeshInstance3D) -> String:
	if d.mesh == null or not d.is_visible_in_tree(): return ""
	var p := d.mesh.resource_path
	if p == "":                    # reshaped in code: only the piece's own name is left
		var own := String(d.get_parent().name)
		if own.ends_with("cable_spool"): p = "res://models/docks/cable_spool.glb"
		elif own == "crates" and not OS.get_cmdline_user_args().has("--no-i826"): p = "res://models/docks/crates.glb"      # i826: the Market Terrace's pile
		else: return ""
	p = p.get_slice("::", 0)
	return p if MODELS.has(p) and _still(d) else ""

## not a thing that breaks, blows up or moves by itself
static func _still(d: Node) -> bool:
	var n := d.get_parent()
	while n != null and n.name != &"Level":
		if n is AnimatableBody3D or n is RigidBody3D or n is CharacterBody3D or n.has_method("smash") or String(n.name).begins_with("Hazard_"): return false
		n = n.get_parent()
	return true

## tipped up on the edge the blow pushes it over, by k (-1..1) of its lift. b: its box, at rest at wx
static func rock(b: AABB, wx: Transform3D, dir: Vector3, lift: float) -> Transform3D:
	var wb: AABB = wx * b
	var ext := (absf(wx.basis.x.dot(dir)) * b.size.x + absf(wx.basis.y.dot(dir)) * b.size.y + absf(wx.basis.z.dot(dir)) * b.size.z) * 0.5
	var c := wb.get_center()
	var p := Vector3(c.x, wb.position.y, c.z) + dir * ext * signf(lift)
	var r := Basis(Vector3.UP.cross(dir).normalized(), clampf(lift / maxf(ext * 2.0, 0.3), -0.14, 0.14))
	return Transform3D(r, p - r * p)
