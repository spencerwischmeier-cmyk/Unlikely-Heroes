extends "res://scripts/level/save207/save207_test.gd"
## f888 (`--f888-test[=case,case]`, with --no-capture --no-cutscenes --save=<name>; NOT --no-title). The plaza fight pays, Vesk spends it
## at once, and the game is left in that fight:
##   spent    Quit to Title; the refought fight must hold back exactly what was spent, over two quits, and nothing is owed once it is clear
##   closed   the same with the window closed
##   unspent  nothing spent (or less than he brought): the save is as before, nothing owed
##   retry    after Continue the fight stops and starts again without a quit: nothing is held back twice
const F888 := preload("res://scripts/level/f888/f888.gd")
const PAID := 100          # what the first bots pay; HAD is 70 short of the coil, so 70 of it is spent

func _cases() -> Array:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f888-test="): return Array(a.substr(12).split(",", false))
	return ["spent", "closed", "unspent", "retry"]

func _price() -> int: return int(Game.main.get_node("Gizmart")._item("spring_coil").price)

func _to_plaza() -> void:
	_into("plaza")
	_ok("the plaza fight starts", await _wait_until(func(): return Game.story.active and Game.story.alive.size() > 0, 20.0))
	await _frames(3)

func _spend(more: int, soft: bool) -> void:
	_write({ nuts = 5000, completed = _done(PLAZA_DONE), checkpoint_pos = _cp(1) })
	await _start_continue()
	Game.add_nuts(_price() - PAID + 30 + more - Game.nuts())
	await _to_plaza()
	Game.add_nuts(PAID)
	var g: Node = Game.main.get_node("Gizmart")
	g._open(0, false); await _frames(4); g._buy("spring_coil"); g._close(); await _frames(2)
	_ok("the coil is bought in the fight", Game.has("spring_coil") and Game.nuts() == 30 + more, "%d left" % Game.nuts())
	_quit(soft)

func _setup_spent() -> void: await _spend(0, true)
func _setup_closed() -> void: await _spend(0, false)
func _setup_unspent() -> void: await _spend(300, true)
func _setup_retry() -> void: await _spend(0, true)

## the fight's bots go down: [what they were worth, what they dropped]
func _kill(n: int) -> Array:
	var worth := 0; var before := 0; var got := 0
	for b in Game.story.alive.duplicate():
		if n <= 0: break
		if not is_instance_valid(b) or b.dead or not ("nuts" in b): continue
		worth += int(b.nuts) * 10; before = Game.nuts() + Game.combat.pickups.filter(func(p): return p.kind == "nut").size() * 10
		b.die(); n -= 1
		got += Game.nuts() + Game.combat.pickups.filter(func(p): return p.kind == "nut").size() * 10 - before
	await _secs(0.4)
	return [worth, got]

func _to_clear() -> Array:
	var sum := [0, 0]; var zone: String = Game.story.zones[Game.story.index].id
	for i in 200:
		if Game.is_complete(zone): break
		var r := await _kill(99)
		sum[0] += r[0]; sum[1] += r[1]
	_ok("the fight is over", Game.is_complete(zone))
	return sum

func _check_spent() -> void:
	var owed := PAID - 30
	_ok("the save has the coil, no sprockets, and what is owed", int(st.snap.file.get(F888.KEY, 0)) == owed and Game.has("spring_coil") and Game.nuts() == 0, "%s owed, %d sprockets" % [st.snap.file.get(F888.KEY), Game.nuts()])
	await _to_plaza()
	var a := await _kill(1)
	Game.save()
	var f := _file()
	_ok("left again in the fight: the same is owed, no more", int(f.get(F888.KEY, 0)) == owed and int(f.nuts) == 0, "%s owed, %s sprockets" % [f.get(F888.KEY), f.nuts])
	var b := await _to_clear()
	_ok("the fight held back what was spent, once", a[0] + b[0] - a[1] - b[1] == owed, "worth %d, dropped %d" % [a[0] + b[0], a[1] + b[1]])
	await _secs(1.0); Game.save()
	_ok("nothing is owed after it", not _file().has(F888.KEY) and not Game.data.has(F888.KEY), str(_file().get(F888.KEY)))

func _check_closed() -> void: await _check_spent()

func _check_unspent() -> void:
	_ok("nothing owed, the fight's pay left out", not st.snap.file.has(F888.KEY) and Game.nuts() == 230, "%s owed, %d sprockets" % [st.snap.file.get(F888.KEY), Game.nuts()])
	await _to_plaza()
	var a := await _to_clear()
	_ok("the fight pays in full", a[0] == a[1], "worth %d, dropped %d" % a)

func _check_retry() -> void:
	await _to_plaza()
	var a := await _kill(2)
	Game.story.active = false; await _secs(0.1); Game.story.active = true; await _secs(0.1)      # (the fight stops and starts)
	var b := await _to_clear()
	_ok("held back once over both tries", a[0] + b[0] - a[1] - b[1] == PAID - 30, "worth %d, dropped %d" % [a[0] + b[0], a[1] + b[1]])
