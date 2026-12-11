extends RefCounted
## ping273 (`--no-ping273` = off): the Sky Vault page (find p1) is easier to see from the plaza. It sat on its little easel at the back of
## the barred window (z 38.75, 1.8 m behind the bars), 0.45 x 0.6 m with a dim glow, and the vault's one lamp hung BEHIND it (z 40), so
## from outside it read as a small dark card among the plinth, the nib tray, the bars and the deposit boxes (finds audit: seen from
## 0 of 8 far views; 13 drawn pieces within 1.5 m). No new props, lights or particles, all existing pieces:
##   - the page keeps its tilt but comes 0.35 m toward the window and 0.12 m up (still on the plinth, still the pickup's spot: the
##     pickup, which drops there when the vault opens, is the same size as before: the page grows to the pickup's 0.55 x 0.75 m);
##   - its glow is the pickup page's (emission 0.9 -> 1.6, lines unchanged), the same pink as the pickup, so what shows through the bars is
##     what the player will collect;
##   - the vault lamp moves from behind the page to just in front of it (z 40 -> 38.0, still inside the room), so the lamp lights the
##     page's face and the bars throw their shadow stripes on it instead of lighting its back.
## The easel moves up with the page. The page's place in the level's `pickup_spots` moves with it (same area, same lock).
const SHIFT := Vector3(0.0, 0.12, -0.35)
const GROW := 1.22
const GLOW := 1.6

static func apply(L) -> void:
	var dbg := OS.get_cmdline_user_args().has("--ping273-dbg")
	var root := L.get_node_or_null("VaultWindow") as Node3D
	if root == null:
		if dbg: print("[ping273] vault: no VaultWindow")
		return
	var page := root.get_node_or_null("VaultPage") as Node3D
	if page == null:
		if dbg: print("[ping273] vault: no VaultPage")
		return
	if dbg: print("[ping273] vault page %s -> %s" % [page.position, page.position + SHIFT])
	var old_pos := page.position
	page.position = old_pos + SHIFT
	page.scale = Vector3.ONE * GROW
	for c in page.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is StandardMaterial3D:
			var m := (c as MeshInstance3D).material_override as StandardMaterial3D
			if m.emission_enabled: m.emission_energy_multiplier = GLOW
	for c in root.get_children():
		if c is MeshInstance3D and (c.position - (old_pos + Vector3(0, -0.28, 0.1))).length() < 0.02: c.position += SHIFT   # the easel
		elif c is OmniLight3D: c.position = Vector3(c.position.x, c.position.y - 0.4, 38.0)
	for s in L.pickup_spots:
		if s.kind == "page" and s.id == "p1": s.pos = (s.pos as Vector3) + SHIFT
