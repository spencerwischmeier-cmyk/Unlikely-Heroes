extends RefCounted
## Vesk's wrench (melee) progression, built to grow across all 15 levels (melee202, 2026-12-11).
##
## The wrench starts SLOW: every swing has a cool-down before the next one (BASE.cool), and the spinning
## finisher (the third swing of a combo) a longer one. Parts make it faster, harder and longer. A part is
## owned like any other item (Game.unlock -> Game.data.unlocked), so saves, Continue and the pause menu's
## upgrade strip need nothing new. Parts come from two places:
##   source "gizmart"  sold for sprockets at a kiosk (listed in systems/upgrades.gd ITEMS and a level's
##                     shop_spots stock). Level 1 (Skyharbor) sells TORQUE GRIP, HEAVY HEAD, RATCHET HANDLE.
##   source "find"     discovered in a later level: a pickup there calls WrenchKit.grant_find(id). Their data
##                     is here now (planet = the level they are planned for) but no level 1 content places one.
## Every effect is one of the plain knobs below, so a new part is one dictionary entry:
##   cool   multiplies the swing cool-down (and the finisher's)       0.8 = 20% faster
##   dmg    multiplies wrench, finisher and slam damage               1.25 = +25%
##   reach  metres added to the swing's reach (and the lock-on pick)
## Stats are recomputed from the owned set (player.gd reads them each swing; the HUD draws the cool-down).
## Flags: `--old-melee` (the pre-2026-12-11 fast wrench: 0.24 s swings, 0.6 s after a finisher, no parts),
## `--wrench-find=<id>[,<id>]` (debug: own those find parts). Checked by `--upgrade-test` (systems/upgrades.gd).

const BASE := { cool = 0.62, fin_cool = 1.1, dmg = 1.0, reach = 0.0 }
## The old fast wrench, for `--old-melee` A/B runs.
const OLD := { cool = 0.24, fin_cool = 0.6, dmg = 1.0, reach = 0.0 }
## Fastest the wrench can ever get, whatever the parts stack to (keeps the swing animation readable).
const MIN_COOL := 0.2

const PARTS := {
	# ---- level 1, Gizmart (sprockets; prices and story gates in systems/upgrades.gd ITEMS)
	"torque_grip":    { source = "gizmart", planet = 1, cool = 0.78 },
	"heavy_head":     { source = "gizmart", planet = 1, dmg = 1.25 },
	"ratchet_handle": { source = "gizmart", planet = 1, cool = 0.72 },
	# ---- discoverable in later levels (hooks only: nothing in level 1 places these)
	"gyro_bearing":   { source = "find", planet = 3, cool = 0.85, name = "GYRO BEARING",
		desc = "A spinning bearing in the wrench head. Swings come round faster." },
	"long_handle":    { source = "find", planet = 5, reach = 0.6, name = "LONG HANDLE",
		desc = "A telescoping handle. The wrench reaches further." },
	"forge_head":     { source = "find", planet = 8, dmg = 1.2, name = "FORGE HEAD",
		desc = "A head cast in a foundry furnace. Every hit lands harder." },
	"perfect_balance": { source = "find", planet = 12, cool = 0.85, dmg = 1.1, name = "PERFECT BALANCE",
		desc = "A wrench weighted just right. Faster and harder at once." },
}

static func old() -> bool:
	return OS.get_cmdline_user_args().has("--old-melee")

static func owned(id: String) -> bool:
	if not PARTS.has(id): return false
	if PARTS[id].source == "gizmart" and OS.get_cmdline_user_args().has("--no-upgrades"): return false
	return Game.has(id)

## Parts that come from a level's world (future levels), in planet order.
static func finds() -> Array:
	var out := PARTS.keys().filter(func(id): return PARTS[id].source == "find")
	out.sort_custom(func(a, b): return PARTS[a].planet < PARTS[b].planet)
	return out

## A later level's pickup calls this. Returns false if the id isn't a find part or is already owned.
static func grant_find(id: String) -> bool:
	if not PARTS.has(id) or PARTS[id].source != "find" or Game.has(id): return false
	Game.unlock(id)
	if Game.hud and Game.hud.has_method("toast_small"):
		Game.hud.toast_small("WRENCH PART FOUND: " + String(PARTS[id].get("name", id.to_upper())), Color(1.0, 0.85, 0.35))
	return true

## The wrench as it is right now: { cool, fin_cool, dmg, reach }.
static func stats() -> Dictionary:
	if old(): return OLD.duplicate()
	var s := BASE.duplicate()
	var extra := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wrench-find="): extra.append_array(arg.substr(14).split(","))
	for id in PARTS:
		if not (owned(id) or extra.has(id)): continue
		var p: Dictionary = PARTS[id]
		s.cool *= p.get("cool", 1.0); s.fin_cool *= p.get("cool", 1.0)
		s.dmg *= p.get("dmg", 1.0); s.reach += p.get("reach", 0.0)
	s.cool = maxf(MIN_COOL, s.cool); s.fin_cool = maxf(MIN_COOL * 2.0, s.fin_cool)
	return s
