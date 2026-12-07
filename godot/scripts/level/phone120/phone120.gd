extends Node
## phone120 live part (see areas/zzzzzzzzzzzzzz_phone120.gd). Two instances: `pre` (runs first each frame) takes
## last frame's grade lift back out of the environment, `post` (runs last) puts it back on, so the area mood and
## light75 blends always work on their own values.
const EXPO := 0.06
const CONTRAST := 0.05
const SAT := 0.03

var pre := false
var off := false          # lock-only instance (--no-phone120 with --p120-lock)
var lock := 0.0
var peer: Node
var _on := false          # lift currently applied to env
var _env: Environment
var _t := 0.0
var _mq: Node
var _bias_scale := -1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	if _env == null:
		var m = Game.main
		if m != null: _env = m.get("env")
		if _env == null: return
	if pre:
		if lock > 0.0:
			if _mq == null: _mq = Game.main.get_node_or_null("MobileQuality")
			if _mq != null: _mq.fps_t = -1.0e9
			get_viewport().scaling_3d_scale = lock
		if not off and peer != null and peer._on:
			_env.tonemap_exposure -= EXPO
			_env.adjustment_contrast -= CONTRAST
			_env.adjustment_saturation -= SAT
			peer._on = false
		_mips(dt)
		return
	if off: return
	if not _on:
		_env.tonemap_exposure += EXPO
		_env.adjustment_contrast += CONTRAST
		_env.adjustment_saturation += SAT
		_on = true

## texture mip bias follows the render scale: -log2(1/scale), so a 0.5 scale reads textures one mip sharper
func _mips(dt: float) -> void:
	_t += dt
	if _t < 0.5: return
	_t = 0.0
	var s := get_viewport().scaling_3d_scale
	if absf(s - _bias_scale) < 0.001: return
	_bias_scale = s
	get_viewport().texture_mipmap_bias = clampf(log(s) / log(2.0), -1.0, 0.0) if s < 1.0 else 0.0
