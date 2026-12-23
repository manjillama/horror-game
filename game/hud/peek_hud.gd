class_name PeekHud
extends CanvasLayer
## Small bar under the crosshair area showing how much penalty-free peek time is left.

## Colored hiding cues are a TRAINING aid (F4). The real cues are sound: heartbeat + music.
var show_cues := false
var player: Player
var ghost: Ghost

var _back: ColorRect
var _fill: ColorRect
var _prompt: Label
var _breath_back: ColorRect
var _breath_fill: ColorRect
var _alert: Label          # big cue while hiding: SAFE / CLOSE / HOLD YOUR BREATH
var _alert_sub: Label
var _vignette: ColorRect
var _t := 0.0

const W := 160.0


func _ready() -> void:
	layer = 5
	_vignette = ColorRect.new()
	_vignette.color = Color(0.8, 0.0, 0.0, 0.0)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_vignette)
	_alert = _make_label(40)
	_alert_sub = _make_label(20)
	_back = ColorRect.new()
	_back.color = Color(0, 0, 0, 0.45)
	_back.size = Vector2(W + 4, 8)
	add_child(_back)
	_prompt = Label.new()
	_prompt.add_theme_color_override("font_color", Color(0.9, 0.9, 0.8))
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)
	_breath_back = ColorRect.new()
	_breath_back.color = Color(0, 0, 0, 0.45)
	_breath_back.size = Vector2(W + 4, 8)
	add_child(_breath_back)
	_breath_fill = ColorRect.new()
	_breath_fill.position = Vector2(2, 2)
	_breath_fill.size = Vector2(W, 4)
	_breath_back.add_child(_breath_fill)
	_fill = ColorRect.new()
	_fill.position = Vector2(2, 2)
	_fill.size = Vector2(W, 4)
	_back.add_child(_fill)


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(900, size + 12)
	add_child(l)
	return l


## While hiding: tell the player clearly what to do. 0 safe, 1 close, 2 listening.
func _update_hiding_cues(delta: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	_t += delta
	var level := 0
	if player.is_hidden and ghost != null:
		level = ghost.locker_threat(player.current_locker())
	var on := show_cues and player.is_hidden
	_alert.visible = on
	_alert_sub.visible = on
	if level >= 3:
		level = 2   # no separate "she saw you" cue
	_alert.position = Vector2((vp.x - 900) / 2.0, vp.y * 0.30)
	_alert_sub.position = Vector2((vp.x - 900) / 2.0, vp.y * 0.30 + 52)
	var pulse := 0.5 + 0.5 * sin(_t * 9.0)
	match level:
		2:
			if player.breath_held:
				_alert.text = "HOLDING YOUR BREATH"
				_alert.add_theme_color_override("font_color", Color(0.45, 0.75, 1.0))
				_alert_sub.text = "Stay still. She is listening."
			else:
				_alert.text = "HOLD YOUR BREATH   [Space]"
				_alert.add_theme_color_override("font_color", Color(1.0, 0.25 + 0.3 * pulse, 0.2))
				_alert_sub.text = "She is at your locker, listening."
			_vignette.color.a = 0.18 + 0.2 * pulse
		1:
			if player.breath_held:
				# She has not decided to open it. Holding now only wastes your air.
				_alert.text = "You can let go"
				_alert.add_theme_color_override("font_color", Color(0.55, 0.9, 0.6))
				_alert_sub.text = "Save your breath for when she is at the locker."
			else:
				_alert.text = "She is close..."
				_alert.add_theme_color_override("font_color", Color(1.0, 0.75, 0.25))
				_alert_sub.text = "Stay still. Hold your breath only when this turns red."
			_vignette.color.a = lerpf(_vignette.color.a, 0.07, 4.0 * delta)
		_:
			if player.breath_held:
				_alert.text = "SAFE - you can let go"
			else:
				_alert.text = "Safe to breathe"
			_alert.add_theme_color_override("font_color", Color(0.55, 0.9, 0.6, 0.85))
			_alert_sub.text = ""
			_vignette.color.a = lerpf(_vignette.color.a, 0.0, 4.0 * delta)
	if not on:
		_vignette.color.a = 0.0


func _process(delta: float) -> void:
	_update_hiding_cues(delta)
	var vp0 := get_viewport().get_visible_rect().size
	_prompt.text = player.prompt
	var bfrac := clampf(player.breath_left() / maxf(player.breath_max(), 0.01), 0.0, 1.0)
	_breath_back.visible = player.is_hidden or bfrac < 0.999
	_breath_back.position = Vector2((vp0.x - W) / 2.0, vp0.y * 0.62 + 14.0)
	_breath_fill.size.x = W * bfrac
	_breath_fill.color = Color(0.45, 0.7, 1.0) if player.breath_held else Color(0.55, 0.6, 0.7)
	_prompt.size = Vector2(400, 30)
	_prompt.position = Vector2((vp0.x - 400) / 2.0, vp0.y * 0.55)
	var mx := player.peek_grace_max()
	var frac := clampf(player.peek_grace_left() / maxf(mx, 0.01), 0.0, 1.0)
	# Show only while peeking or recharging.
	_back.visible = player.is_peeking() or frac < 0.999
	var vp := get_viewport().get_visible_rect().size
	_back.position = Vector2((vp.x - W) / 2.0, vp.y * 0.62)
	_fill.size.x = W * frac
	_fill.color = Color(0.3, 0.9, 0.4).lerp(Color(0.95, 0.2, 0.15), 1.0 - frac)
