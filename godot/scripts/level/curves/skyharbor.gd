extends RefCounted
## gentle38: Skyharbor's difficulty curve (level 1 of 15, the gentle start). Read by scripts/level/difficulty_curve.gd
## (row keys and flags are documented there). Later levels add their own curves/<level>.gd: raise `scalar` for the
## whole level and shape their own peaks with zone rows.
##
## Target, weak player on Normal (hull lost per fight / share of runs with a knockout):
##   junkyard 0.10 / 0   plaza 0.20 / 0   docks 0.25 / 0   turbines 0.30 / 0   terrace 0.35 / 0   gardens 0.40 / 0
##   PEAK Crew Chief (mast_pylon) 0.65 / rare   mast 0.40 / 0 (a breather)   yard_gate 0.45 / 0
##   PEAK Container Row 0.75 / rare   PEAK Crane Bot 0.9-1.0 / rare (the top of the level)
## Measured before this table (2026-12-05, 4 runs each): junkyard 0.22, plaza 0.22, docks 0.34, turbines 0.41,
## terrace 0.41, gardens 0.59 (KO 1 in 4), pylon 0.91 (1 in 4), mast 0.75 (2 in 4), gate 0.38, Row 1.44 (2 in 4),
## boss 0.88 (1 in 4): a Row wall above the boss and a spiky mast. Easy (Relaxed) follows the same rows.
## Measured with this table (6-8 runs each): junkyard 0.02, plaza 0.23, docks 0.17, turbines 0.33, terrace 0.33,
## gardens 0.28, pylon 0.65 (no KO), mast 0.41 (no KO), gate 0.23, Row 0.44 (no KO), boss 0.88 (1 KO in 8).
## foes41 (2026-12-05, level 1 roster: no Spot Welder, Patch Drone or Scrap Hoarder; rosters/skyharbor.gd) and beta
## pass 5 ("the middle is too gentle"): docks 0.9 -> 1.1 dmg and 0.9 gap, turbines 0.75 -> 0.9, gardens cells 1.3 ->
## 1.15, gate 1.0 -> 1.1 dmg and cells 1.3 -> 1.1. Weak autoplayer, Normal, hull lost (of 8) per fight, 4-6 runs each,
## old roster + old rows -> new roster + these rows: terrace 0.25 -> 0.28, docks 0.25 -> 0.29, turbines 0.38 -> 0.31,
## gardens 0.34 -> 0.31, pylon 0.66 -> 0.63, gate 0.29 -> 0.41, Row 0.47 -> 0.41; no knockouts. The boss has no row
## here (yard = {}), so the curve does not reach it: 3 runs each 6-11 hull with the curve, 1-8 with --no-gentle38.
const CURVE := {
	scalar = 1.0,
	base = {},
	zones = {
		# the tutorial: less damage and a longer beat between its three small waves
		junkyard = { dmg = 0.8, pace = 0.6 },
		plaza = { dmg = 0.65 },
		# (foes41 + beta pass 5: the middle pushes back a little more: docks and turbines lose their discount)
		docks = { dmg = 1.1, gap = 0.9 },
		turbines = { dmg = 0.9 },
		terrace = { dmg = 0.85 },
		# open drops on a raised deck: a bit less damage and more repair cells
		gardens = { dmg = 0.8, cells = 1.15 },
		# PEAK 1, the Crew Chief: same squad and Chief, less damage, shots a touch further apart, more repair cells
		mast_pylon = { dmg = 0.7, gap = 1.2, cells = 1.5 },
		# the dish deck right after the Chief: hornet squads with one shooter at a time, a breather before the yard
		mast = { dmg = 0.6, gap = 1.25, aimers = 1 },
		yard_gate = { dmg = 1.1, cells = 1.1 },
		# PEAK 2, Container Row (was the level's wall, above the boss): one hornet fewer in the last wave, less
		# damage, one shooter winding up at a time, twice the repair cells and a longer beat between waves
		yard_row = { dmg = 0.4, bump = 4.0, cells = 2.0, aimers = 1, pace = 1.0, trim = { 2: { hornet = 1 } } },
		# PEAK 3, the Crane Bot: still the top of level 1, but a weak player is not knocked out (fix45: it had no row,
		# so it hit at full damage; beta pass 6 saw 15 hits and a knockout)
		yard = { dmg = 0.7, cells = 1.5 },
	},
}
