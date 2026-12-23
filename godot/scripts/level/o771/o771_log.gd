extends Node
## o771 dev tool: `--o771-log=<tsv>` writes one row per save with what each part took on the game's thread (ms), and
## `--o771-drive` sets Vesk down on every checkpoint in turn (`--o771-n=`: only the first few).
## `--o771-quit`: at the end it touches one more and quits in the same tick. `--o771-pad` fills the data as a finished game would.
static var F: FileAccess = null
static var T := 0
static var row: Array = []

## a part of the save just ended: `mark("open")`
static func mark(part: String) -> void:
	if F == null: return
	var t := Time.get_ticks_usec()
	if part == "begin": row = [str(Engine.get_process_frames())]
	else: row.append("%s=%.3f" % [part, (t - T) / 1000.0])
	T = Time.get_ticks_usec()

static func done(bytes: int) -> void:
	if F == null: return
	F.store_line("\t".join(row) + "\tbytes=%d" % bytes); F.flush()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--o771-log="): F = FileAccess.open(a.substr(11), FileAccess.WRITE)
	if args.has("--o771-drive"): _drive.call_deferred()

func _exit_tree() -> void:
	F = null

func _drive() -> void:
	for i in 300: await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--o771-pad"):
		for i in 120: Game.data.collected["skyharbor:cache:sec_pad_%d" % i] = true
		Game.data["laid"] = []
		for i in 80: Game.data.laid.append("GardenLife:%d,%d,%d" % [i * 13, i * 7, i * 29])
	var n: int = Game.level.checkpoints.size()
	var order := range(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o771-n="): order = range(int(a.substr(9)))
	for i in order:
		var c: Dictionary = Game.level.checkpoints[i]
		F.store_line("# checkpoint %d %s" % [i, c.pos])
		Game.player.global_position = (c.pos as Vector3) + Vector3(0, 0.4, 0); Game.player.velocity = Vector3.ZERO
		for k in 30: await get_tree().physics_frame
	if OS.get_cmdline_user_args().has("--o771-quit"):      # quit in the very tick of a checkpoint
		Game.data["o771_quit"] = 771; Game.checkpoint_reached.emit(Game.level.checkpoints[5].pos)
	print("[o771] drive done, %d checkpoints" % n)
	get_tree().quit()
