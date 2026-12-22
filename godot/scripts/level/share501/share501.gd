extends RefCounted
## share501 (2026-12-22): one Shader object for one shader text. `--no-share501` = a new one each time, as before.
## Materials made in code each made their own Shader with the very same text (31 of the level's 96, warm500_log.gd counts them), and the
## engine compiles each object separately. of(code) hands out one Shader a text; the materials keep their own values. A pass that rewrites
## a shader's text in place (wind225, blast393) gives every user of that text the same rewrite, as it did one by one.
static var ON := not OS.get_cmdline_user_args().has("--no-share501")
static var _by := {}      # text (as made) -> Shader

static func of(code: String) -> Shader:
	var sh: Shader = _by.get(code) if ON else null
	if sh == null:
		sh = Shader.new(); sh.code = code
		if ON: _by[code] = sh
	return sh
