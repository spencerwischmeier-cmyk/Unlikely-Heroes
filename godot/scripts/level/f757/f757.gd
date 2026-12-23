extends RefCounted
## f757 (2026-12-23): a Continue in the middle of the story shows the city as the panic left it, from the first moment.
## The far lights (atmos501, atmos508), the searchlights (atmos510) and the lamps in areas the bots still hold (liberation) all took
## "the panic is showing" for "the panic has just begun": after every Continue the city stood fully lit, then its windows and towers
## went out and the beams came on over the next 10 s, and at 3 s some hundred near lamps dropped to half power in one frame.
## Now only the panic that follows the intro in this session starts live; a Continue finds the lights already out, and the near lamps
## (which have to be watched for 3 s first, to leave other systems' lamps alone) ease down instead of dropping.
## `--no-f757` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-f757")
const EASE := 2.5                # s the near lamps take

static var _cont := false       # (outlives the level: every press on the title sets it again)

## menus.gd, Continue or New Game pressed (the save is read by now). A quit in the middle of the intro plays it again: live
static func pressed(continue_game: bool) -> void:
	_cont = continue_game and not Game.data.get("s207_intro", false)

## is the panic that shows now one that was already going on when the game was saved?
static func resumed() -> bool: return ON and _cont
