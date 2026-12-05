extends RefCounted
## polish32 (2026-12-05): follow-ups left open by story30, rails31 and phone29. The parts live where they act;
## this file only holds their switches. `--no-polish32` turns all of them off, `--no-polish32-<part>` one:
##   pile    the OUTBOUND pile (level/areas/y_story30.gd) stands in the open between the two billboards on the yard
##           gate's north wall, under the crane gantry, instead of round a gantry leg behind the Gizmart kiosk
##   pair    a story beat's lines stay together (systems/story_beats.gd): the next voiced line of a beat is
##           queued at the front, ahead of whatever else queued up while the first one played
##   chatter unvoiced beat subtitles (the crew bots' overheard break) wait for quiet like voiced lines do
##   haul    the Haul cutscene's long-lens shot is framed clear of the promenade lamp poles
##           (cutscene/scene_haul.gd)
##   rails   rails31: a long railing round a fight floor with floor beyond only part of it gets guards on the
##           stretches with void beyond (the yard gate's south rail, west end: its rail-top falls; systems/rails31.gd)
##   hedges  the Roof Gardens: rails31 treats edge hedges as railings (rail-top hop, guard) and a hedge closes the
##           south edge behind the greenhouse (level/gardens/garden_kit.gd, level/areas/x_geo23.gd)
##   tests   the qa checks (systems/zz_qa_test.gd) work without their companion flags
##   cam     the phone opening shot: the porch beam leaves the top of the phone frame (level/areas/junkyard.gd)

static var _args := OS.get_cmdline_user_args()

static func on(part := "") -> bool:
	if _args.has("--no-polish32"): return false
	return part == "" or not _args.has("--no-polish32-" + part)
