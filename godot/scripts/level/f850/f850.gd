extends RefCounted
## f850 (`--no-f850` = off): the game closed while a story beat's cutscene plays (the haul in the Roof Gardens): the beat was saved as
## seen before its scene began, so Continue never showed it. The save now names a beat whose scene is still running
## (data.f850_beat); reading such a save makes the beat due again, at its own spot. save207 does the same for the scenes after a zone.
## Also: the bots the turbines and the dish finish off just after the zone's save drop up to 120 sprockets under the cutscene. A game
## killed during it lost those (closing the window saves them), so they are saved as they drop.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f850")

## story_beats.fire, before it saves
static func began(id: String) -> void:
	if ON: Game.data["f850_beat"] = id

## ... and when the scene has ended (played out or skipped)
static func ended() -> void:
	if Game.data.has("f850_beat"): Game.data.erase("f850_beat"); Game.save()

## save207.mend: a save just read
static func mend(d: Dictionary) -> void:
	if not d.has("f850_beat"): return
	if ON and d.get("collected") is Dictionary: (d.collected as Dictionary).erase("beat:" + str(d.f850_beat))
	d.erase("f850_beat")

## sky_zones._zap: a leftover bot dropped its sprockets after the zone was saved. One save for all that fall in the same tick
static var _due := false
static func paid() -> void:
	if not ON or _due: return
	_due = true
	(func(): _due = false; Game.save()).call_deferred()
