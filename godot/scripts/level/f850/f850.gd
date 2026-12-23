extends RefCounted
## f850 (`--no-f850` = off): the game closed while a story beat's cutscene plays (the haul in the Roof Gardens): the beat was saved as
## seen before its scene began, so Continue never showed it. The save now names a beat whose scene is still running
## (data.f850_beat); reading such a save makes the beat due again, at its own spot. save207 does the same for the scenes after a zone.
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
