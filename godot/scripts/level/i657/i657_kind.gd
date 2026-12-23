extends RefCounted
## i657: what kind of ground a drawn face is, for the dust it gives. "" = no opinion, "-" = a stain, crack or shadow lying on
## the ground (what is under it answers).
const S204 := preload("res://scripts/level/step204/step204.gd")

const GROUND := { deck = "metal", junk = "gravel", cobble = "stone", terracotta = "tile", flagstone = "stone", planks = "wood", tread = "metal",
	concrete = "concrete", side = "stone", sandstone = "sand", timber = "wood", curb = "stone" }
## a texture's or shader's name -> kind (first match wins)
const LOOK := [
	["container", "metal"], ["scrap", "scrap"], ["bale", "scrap"], ["deck_fill", "concrete"], ["arenafloor_ground", "concrete"], ["painted_steel", "metal"],
	["lawn", "grass"], ["leaf", "grass"], ["grass", "grass"], ["cloth", "cloth"], ["rubber", "rubber"], ["brass", "metal"], ["hazard", "metal"], ["tread", "metal"],
	["flagstone", "stone"], ["cobble", "stone"], ["concrete", "concrete"], ["terracotta", "tile"], ["sandstone", "sand"], ["plaster", "stone"], ["limestone", "stone"], ["brick", "tile"], ["rock", "stone"],
	["plank", "wood"], ["wood", "wood"], ["junk", "gravel"], ["deck", "metal"],
]
## a model's or node's name -> kind, where the look says nothing
const NAME := [
	["scrap_heap", "scrap"], ["junk_pile", "scrap"],
	["sandbag", "sack"], ["sack", "sack"], ["soil", "gravel"], ["leafy", "grass"], ["clump", "grass"], ["leaves", "grass"], ["bloom506", "grass"], ["garden_tree", "grass"], ["pave", "stone"], ["stone", "stone"],
	["crate", "wood"], ["pallet", "wood"], ["rope_bridge", "wood"], ["tea_house", "wood"], ["bench", "wood"], ["spool", "wood"], ["plank", "wood"], ["stall", "cloth"], ["parasol", "cloth"], ["awning", "cloth"], ["duffel", "cloth"],
	["tire", "rubber"], ["container", "metal"], ["freighter", "metal"], ["smelter", "metal"], ["shack", "metal"], ["control_hut", "metal"], ["crane", "metal"], ["tram", "metal"], ["bot", "metal"], ["vent", "metal"],
	["barrel", "metal"], ["drum", "metal"], ["fuel_tank", "metal"], ["generator", "metal"], ["water_tower", "metal"], ["forklift", "metal"], ["flatbed", "metal"], ["car", "metal"], ["pipe", "metal"],
	["suitcase", "metal"], ["fountain", "stone"], ["chimney", "tile"], ["planter", "stone"], ["rock", "stone"],
]

static func _word(s: String, list: Array) -> String:
	for w in list: if s.contains(w[0]): return w[1]
	return ""

## `tall`: the height of the drawn piece in the world (a flat see-through piece is a stain, a tall one is glass)
static func of(node: Node, mesh: Mesh, m: Material, tall: float) -> String:
	var names := ""
	var p := node
	for i in 3:
		if p == null or p == Game.level: break
		if not String(p.name).begins_with("@"): names += String(p.name).to_lower() + " "
		p = p.get_parent()
		if p != null and p.get_child_count() > 24: break
	names += String(mesh.resource_name).to_lower() + " " + mesh.resource_path.get_file().to_lower()
	if m == null: return _word(names, NAME)
	if tall > 2.0 and names.contains("mk_stall"): return "cloth"          # a market stall's roof
	var k := S204._key(m).to_lower()
	if k.begins_with("ground:"): return GROUND.get(k.substr(7), "")
	if k.begins_with("tex:look"): return "-"
	if tall < 0.03 and not k.contains("cloth") and not k.contains("lawn"): return "-"       # paint, dirt or a print on the floor
	if tall < 0.15 and k == "tex:brass" or tall < 0.06 and k == "tex:rubber": return "-"        # a trim ring, a pad's mat
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			if tall < 0.06: return "-"
			if b.albedo_texture == null and b.albedo_color.a < 0.9: return "glass"
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		if k.contains("puddle") or k.contains("haze") or k.contains("smoke"): return "-"
		if k.contains("deck_fill") or k.contains("arenafloor_ground"): return "concrete"
		if k.contains("garden_surface") or k == "shader:inline" and sm.get_shader_parameter("base_col") != null and sm.get_shader_parameter("kind") != null: return "wood" if int(_num(sm, "kind")) == 0 else "stone"
		if sm.get_shader_parameter("wood") != null and sm.get_shader_parameter("rust") != null: return "wood" if _num(sm, "wood") > 0.5 else "scrap"
		if k == "shader:inline" and sm.get_shader_parameter("paint_metal") != null: return "metal"     # a painted-steel copy
	if k.ends_with("_image_0") or k == "tex:paint" or k == "plain" or k == "shader:inline":
		var n := _word(names, NAME)
		if n != "": return n
	var w := _word(k, LOOK)
	if w != "": return w
	if k == "tex:paint": return "metal"
	w = _word(names, NAME)
	if w != "": return w
	if m is BaseMaterial3D and (m as BaseMaterial3D).metallic >= 0.5 and k == "plain": return "metal"
	return ""

static func _num(m: ShaderMaterial, n: String) -> float:
	var v = m.get_shader_parameter(n)
	return float(v) if v is float or v is int else 0.0
