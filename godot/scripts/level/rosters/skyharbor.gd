extends RefCounted
## foes41: Skyharbor's enemy roster (level 1 of 15). Read by scripts/level/enemy_roster.gd (keys documented there).
## Level 1 fields the core bots (Scrap Roller, Tin Hornet, Work Crew), its local variant (the Plated Roller), the
## Crew Chief mini-boss and the Crane Bot boss. The Spot Welder, Patch Drone and Scrap Hoarder are kept for later
## planets: a spawn of one here becomes the bot below.
##   welder  -> hornet   the same stand-in as `--no-welder`: a low flyer that keeps the pressure on from range (tried
##                       Plated Roller first: every fight with a welder in it got clearly easier for a weak player)
##   patch   -> hornet   a small flyer that hangs back (the drone parked behind its patient)
##   hoarder -> plated   an armoured ground bot that bolts glance off (the hoarder's scrap wall)
const ROSTER := {
	allowed = ["roller", "plated", "hornet", "crew", "chief"],
	subs = { welder = "hornet", patch = "hornet", hoarder = "plated" },
	zones = {
		# the Market Terrace opener (two rollers and the welder): a Plated Roller keeps it a wrench lesson; with a
		# hornet there the fight ran 0.53 hull for a weak player against the 0.35 it is set for
		terrace = { welder = "plated" },
	},
}
