extends RefCounted
## f888 (`--no-f888`): a fight can't pay the same sprockets twice. A save made in a running story fight leaves out what the fight has
## paid (save207), because it is fought again on Continue. Pay that was already spent can't be left out: the wallet stopped at 0, and
## the thing bought was kept while the fight paid once more. The save now remembers how much that was (data.f888_owed) next to the
## purchase, and the refought fight's bots drop that much less, ten a sprocket. What is left of it is forgotten when the zone is clear.
const KEY := "f888_owed"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f888")
static var _left := -1        # still to be held back in the running fight; -1: no fight begun since the level was built
static var _short := -1       # how far under 0 the file's wallet would have gone; -1: no fight is running

static func reset() -> void: _left = -1; _short = -1

static func _owed() -> int:
	return int(Game.data.get(KEY, 0))

static func fight_began() -> void:
	if not ON: return
	if _left < 0: _left = _owed()
	elif _left >= 10: Game.data[KEY] = _left      # (a second try without a quit: what the first try paid stays paid)
	else: Game.data.erase(KEY)

static func fight_over(cleared: bool) -> void:
	if cleared: Game.data.erase(KEY); _left = -1

## bots about to drop n sprockets in the running fight: how many they do drop
static func pay(n: int) -> int:
	if not ON or _left < 10 or not preload("res://scripts/level/save207/save207.gd")._fight: return n
	var k := mini(n, _left / 10)
	_left -= k * 10
	return n - k

## the file's wallet, from save495: v under 0 is pay that is spent already
static func wallet(v: int) -> int:
	_short = maxi(0, -v)
	return maxi(0, v)

static func no_fight() -> void: _short = -1

## what the file says is owed. ending: the zone was cleared this very tick
static func to_save(ending: bool) -> int:
	if not ON: return _owed()
	if _short >= 0: return _owed() + _short
	return 0 if ending else _owed()

static func mend(d: Dictionary) -> void:
	if not d.has(KEY): return
	var v = d[KEY]
	if (v is int or v is float) and is_finite(v) and v >= 1: d[KEY] = mini(int(v), 100000)
	else: d.erase(KEY)
