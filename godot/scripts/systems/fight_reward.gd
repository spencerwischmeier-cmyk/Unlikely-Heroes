extends CanvasLayer
## The reward loop after a fight.
##   Style bonus   flashy kills pay extra sprockets on the spot (a gold "STYLE" word and a nut burst):
##                 a Plated Roller's shell cracked by a wrench/stomp/slam, a kill within 2 s of a
##                 close-call dodge, a Return to Sender kill, and the final blow of a fight when it caps
##                 a hit chain of 5+, and a kill by a fight-space hazard (systems/hazards.gd: "env_kill"). Economy (2026-11-28): bot drops alone still buy the Plaza shop items
##                 at the same points as before; a stylish player picks up roughly 200-400 extra
##                 over the level (6 shells x30, 9 finishers x40 at most, 20 a Return to Sender), under a
##                 tenth of the ~5,000 the level drops, so the Thump Lobber comes about one fight earlier.
##   Fight clear   when a fight zone is cleared, a "FIGHT CLEAR" stamp slaps onto the lower screen with
##                 the fight's best hit chain, the sprockets it earned and the style count. It is only
##                 a picture: it never blocks input or movement.
## `--no-fight-reward` turns both off. `--reward-log` prints each bonus and the stamp figures.

const HD := preload("res://scripts/ui/hud_draw.gd")
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")   # a11y497: LARGE text grows this too
const STAMP_T := 3.4
const BONUS := {"plated_smash": 3, "close_call_kill": 3, "sender_kill": 2, "final_blow": 4, "vent_kill": 2, "env_kill": 2, "patch_cut": 2, "hoarder_bonk": 2, "hoarder_bare_kill": 2}   # extra nuts (x10 sprockets)
const FINISH_CHAIN := 5      # the final blow pays only on a hit chain of at least this
const WORDS := {"plated_smash": "SHELL SMASH!", "close_call_kill": "CLOSE CALL KILL!", "sender_kill": "RETURN TO SENDER!", "final_blow": "FINISHER!", "vent_kill": "COOLED OFF!", "env_kill": "ENVIRONMENTAL!", "patch_cut": "TAPE CUT!", "hoarder_bonk": "SPECIAL DELIVERY!", "hoarder_bare_kill": "EMPTY HANDED!"}

var off := OS.get_cmdline_user_args().has("--no-fight-reward")
var log_on := OS.get_cmdline_user_args().has("--reward-log")
var in_fight := false
var fight_best := 0
var fight_nuts := 0
var fight_style := 0
var last_total := -1
var count_t := 0.0          # sprockets still count toward the fight for a moment after the clear
var close_t := -10.0
var stamp_t := 0.0
var _cleared := false
var stamp := {}
var head: Font
var body: Font
var card: Control
var stamp_len := STAMP_T      # hud93 shortens it
var h93_on := false          # hud93: one compact top-centre AREA CLEAR beat (the banner and the area report wait their turn)

func _ready() -> void:
	if off: return
	layer = 6
	head = HD.head_font(); body = HD.body_font()
	card = Control.new(); card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_stamp)
	add_child(card)
	Game.zone_entered.connect(_on_zone_entered)
	Game.zone_cleared.connect(_on_zone_cleared)
	Game.nuts_changed.connect(_on_nuts)
	Game.close_call.connect(func(): close_t = _now())
	Game.bot_killed.connect(_on_kill)
	Game.combat_event.connect(_on_event)

func _now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

func _fight_zone(id: String) -> bool:
	var s: Node = Game.story
	if s == null: return false
	for z in s.get("zones"):
		if z.get("id", "") == id: return z.get("kind", "") == ""
	return false

func _on_zone_entered(id: String) -> void:
	if _fight_zone(id): begin_fight()

func _on_zone_cleared(id: String) -> void:
	if _fight_zone(id): finish_fight("FIGHT CLEAR")

## Start counting a fight (story zones; route skirmishes call this too).
func begin_fight() -> void:
	if off: return
	in_fight = true; fight_best = 0; fight_nuts = 0; fight_style = 0; count_t = 0.0

## The fight is over: stamp `title` with its figures a moment later.
func finish_fight(title: String) -> void:
	if off or not in_fight: return
	in_fight = false; count_t = 2.6     # the last sprockets still flying in count too
	stamp = { best = fight_best, nuts = fight_nuts, style = fight_style, title = title }
	get_tree().create_timer(1.3, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_show_stamp)

func _on_nuts(total: int) -> void:
	if last_total >= 0 and total > last_total:
		if in_fight: fight_nuts += total - last_total
		elif count_t > 0.0 and not stamp.is_empty(): stamp.nuts = int(stamp.nuts) + total - last_total
	last_total = total

func _on_kill(bot: Node, pos: Vector3, _kind: String) -> void:
	if bot and bot.get_meta("returned_to_sender", false): _bonus("sender_kill", pos)
	elif _now() - close_t < 2.0: _bonus("close_call_kill", pos); close_t = -10.0

func _on_event(kind: String, at: Vector3) -> void:
	if not BONUS.has(kind): return
	# every fight ends on a final blow, so it only pays when it caps a running hit chain (style, not routine)
	if kind == "final_blow" and _chain() < FINISH_CHAIN: return
	_bonus(kind, at)

func _chain() -> int:
	var hc: Node = Game.main.get_node_or_null("HitChain") if Game.main else null
	return int(hc.get("chain")) if hc else 0

func _bonus(kind: String, at: Vector3) -> void:
	var c: Node = Game.combat
	if c == null: return
	var n: int = BONUS[kind]
	if in_fight: fight_style += 1
	elif count_t > 0.0 and not stamp.is_empty(): stamp.style = int(stamp.style) + 1   # the final blow lands just after the clear
	c.drop_nuts(at + Vector3(0, 0.6, 0), n)
	c.float_text(at + Vector3(0, 1.6, 0), "%s +%d" % [WORDS[kind], n * 10], Color(1, 0.85, 0.3), 46)
	FX.sparks(at + Vector3(0, 0.8, 0), Color(1, 0.85, 0.35), 14, 5.0)
	Snd.play("style_bonus" if Snd.has_sound("style_bonus") else "coin_burst", -5, 0.04, 0.05)
	if log_on: print("[reward] ", kind, " +", n * 10)

func _show_stamp() -> void:
	if stamp.is_empty(): return
	var hh = Game.hud.get("h93") if Game.hud else null
	h93_on = hh != null
	stamp_len = 2.8 if h93_on else STAMP_T
	stamp_t = stamp_len
	Snd.play("fight_clear" if Snd.has_sound("fight_clear") else "cutscenes_poster_slam", -5, 0.0, 0.0)
	if log_on: print("[reward] fight clear: best chain x%d, +%d sprockets so far, style %d" % [stamp.best, stamp.nuts, stamp.style])

func _process(dt: float) -> void:
	if off: return
	if in_fight:
		var hc: Node = Game.main.get_node_or_null("HitChain") if Game.main else null
		if hc: fight_best = maxi(fight_best, int(hc.get("chain")))
	count_t = maxf(0.0, count_t - dt)
	if stamp_t > 0.0:
		stamp_t -= dt
		card.queue_redraw()
		_cleared = false
	elif not _cleared:
		# one last redraw clears the stamp; after that the card stays still (it was redrawn every frame)
		card.queue_redraw(); _cleared = true

## screen rect of the compact stamp (hud93); empty when it is not up
func stamp_rect() -> Rect2:
	if not h93_on or stamp_t <= 0.0 or stamp.is_empty(): return Rect2()
	var w := 340.0 * A497.v(1.0, A497.STAMP); var h := 66.0 * A497.v(1.0, A497.STAMP)
	return Rect2(card.get_viewport_rect().size.x * 0.5 - w * 0.5, 14.0, w, h)

## will a stamp follow this fight clear (hud93 drops the plain AREA CLEAR banner then)
func will_stamp() -> bool:
	return not off and (in_fight or (count_t > 0.0 and not stamp.is_empty()) or stamp_t > 0.0)

func _draw_compact() -> void:
	var age := stamp_len - stamp_t
	var a := clampf(stamp_t / 0.4, 0.0, 1.0)
	var k := clampf(age / 0.2, 0.0, 1.0)
	var r := stamp_rect()
	var gold := Color(1.0, 0.82, 0.3)
	var c := r.get_center()
	var s := lerpf(1.25, 1.0, k * k)
	var big := A497.v(1.0, A497.STAMP)     # a11y497
	card.draw_set_transform(c, 0.0, Vector2(s, s) * big)
	r = Rect2(-r.size * 0.5 / big, r.size / big)
	HD.panel(card, r, gold, 12, 0.1, a * 0.95)
	var ttl := String(stamp.get("title", "FIGHT CLEAR"))
	if ttl == "FIGHT CLEAR": ttl = "AREA CLEAR"
	HD.text(card, head, Vector2(0, -6), ttl, 28, gold.lerp(Color.WHITE, 0.3), 1, 6, a)
	var line := "CHAIN x%d   +%d SPROCKETS" % [int(stamp.best), int(stamp.nuts)]
	if int(stamp.style) > 0: line += "   STYLE x%d" % int(stamp.style)
	HD.text(card, body, Vector2(0, 21), line, 14, Color(0.92, 0.94, 1.0), 1, 4, a)
	card.draw_set_transform(Vector2.ZERO)

func _draw_stamp() -> void:
	if stamp_t <= 0.0 or stamp.is_empty() or get_tree().paused: return
	if h93_on: _draw_compact(); return
	var age := stamp_len - stamp_t
	var a := clampf(stamp_t / 0.5, 0.0, 1.0)
	# slams in big and tilted, settles with a little bounce
	var k := clampf(age / 0.22, 0.0, 1.0)
	var s := lerpf(1.7, 1.0, k * k) + (sin(clampf((age - 0.22) / 0.3, 0.0, 1.0) * PI) * 0.06 if age > 0.22 else 0.0)
	var vp := card.get_viewport_rect().size
	var c := Vector2(vp.x * 0.5, vp.y * 0.74)
	card.draw_set_transform(c, -0.05, Vector2(s, s))
	var w := 420.0; var h := 96.0
	var r := Rect2(-w * 0.5, -h * 0.5, w, h)
	var gold := Color(1.0, 0.82, 0.3)
	HD.panel(card, r, gold, 14, 0.1, a * 0.95)
	HD.text(card, head, Vector2(0, -6), String(stamp.get("title", "FIGHT CLEAR")), 38, gold.lerp(Color.WHITE, 0.3), 1, 7, a)
	var line := "BEST CHAIN x%d    +%d SPROCKETS" % [int(stamp.best), int(stamp.nuts)]
	if int(stamp.style) > 0: line += "    STYLE x%d" % int(stamp.style)
	HD.text(card, body, Vector2(0, 30), line, 17, Color(0.92, 0.94, 1.0), 1, 4, a)
	card.draw_set_transform(Vector2.ZERO)
