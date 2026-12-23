extends RefCounted
## i675: a short shout heard over a cast line keeps its subtitle (PC tier only; `--no-i675` = off, as before).
## subs322 lets a world voice (Crew Chief, citizen) wait while a cast line owns the box and drops it once its voice is
## over. The Crew Chief shouts for 1.1 to 1.5 s just as Dodger calls out what it does, so "RALLY! RALLY!" and "Nobody
## gets past!" were heard and never written. A shout that would be dropped now stands on one small line of its own,
## over the box, for its voice or its reading time; the box itself is not touched.
const Device := preload("res://scripts/device.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const MAX_CHARS := 40
static var ON := not OS.get_cmdline_user_args().has("--no-i675")
static var text := ""
static var who := ""
static var col := Color.WHITE
static var until := 0.0        # real time
static var _y := -1.0          # its line's bottom, kept while the box under it goes away

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

## subs322.hold_back: a world line of `voice_len` seconds waits for a box that is free at `free_at`. true = it is shown here
static func shout(sp: String, line: String, voice_len: float, now: float, free_at: float) -> bool:
	if not on() or voice_len <= 0.0 or line.length() > MAX_CHARS: return false
	if now + voice_len - free_at >= 1.0: return false      # the box is free in time: it shows there
	text = line; who = sp; _y = -1.0
	until = now + maxf(voice_len + 0.35, maxf(1.2, line.length() / 15.0) + 0.15)
	return true

## the Crew Chief has one voice: a new shout ends the one before, so it takes the box from it too
static func cuts_in(sp: String, shown_sp: String) -> bool: return on() and sp == "crew chief" and shown_sp == sp

## a1085: subs322's clock (`until` is on it), which stands still under the pause menu. Read off the computer's own clock, a shout's line
## was over before it began once the player had spent two seconds in that menu, for the rest of the session.
static var A1085 := not OS.get_cmdline_user_args().has("--no-a1085")
static func _now() -> float:
	return preload("res://scripts/level/f939/f939.gd").menu_sec() if A1085 else Time.get_ticks_msec() / 1000.0

## a1085: a cast line takes the box from a shout that is still being said or has not been read yet: it moves up to the small line
static func carry(sp: String, line: String, end: float, now: float) -> void:
	if not A1085 or not on() or line.length() > MAX_CHARS or end - now < 0.2: return
	text = line; who = sp; _y = -1.0; until = end

## t1095: cut off in its first moments it still had over a second of voice left, so it was sent to wait for the box instead, and was
## over long before the box was free: heard, never written again. true = its voice ends too soon for that, it moves up as well
static func moves_up(sp: String, line: String, end: float, free_at: float) -> bool:
	return A1085 and on() and sp == "crew chief" and line.length() <= MAX_CHARS and end - free_at < 1.0

static func alpha(now: float) -> float: return clampf((until - now) / 0.25, 0.0, 1.0) if text != "" else 0.0

## what hud500 watches to know the subtitles need drawing again
static func key() -> Array:
	var a := alpha(_now())
	return [text, a] if a > 0.0 else []

## hud._draw_subs, before the box: `h` is the HUD, `top` the top of the box with its name tag (or the box's floor when none is up)
static func draw(h, top: float) -> void:
	var a := alpha(_now())
	if a <= 0.0 or not h.subtitles or h._cut_on: return
	if _y < 0.0 or h.sub_a > 0.5: _y = top - 8.0
	var fs: int = 26 if h.sub_large else 19
	var name: String = h.S322.name_of(who, h.SPEAKER_NAMES) + "  "
	var nw: float = h.head.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tw: float = h.body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ht: float = fs * 1.2 + 10.0
	var r := Rect2(520.0 - (nw + tw) * 0.5 - 14.0, _y - ht, nw + tw + 28.0, ht)
	h.subs.draw_colored_polygon(HD.rrect(r, 10), Color(0.03, 0.05, 0.11, (0.97 if h.sub_solid else 0.72) * a))
	var y := r.position.y + 5.0 + fs * 0.95
	HD.text(h.subs, h.head, Vector2(r.position.x + 14.0, y), name, fs, h.SPEAKER_COLORS.get(who, Color(1.0, 0.8, 0.45)), 0, 4, a)
	HD.text(h.subs, h.body, Vector2(r.position.x + 14.0 + nw, y), text, fs, Color.WHITE, 0, 4, a)
