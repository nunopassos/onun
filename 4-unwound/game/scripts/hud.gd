extends CanvasLayer
## Everything on screen: objective, prompts, the wind meter, spotted meter,
## toasts, speech, controls card, restart button, fades and the ending.

signal restart_pressed

const KeyMeter := preload("res://scripts/key_meter.gd")
const C_TEXT := Color(0.95, 0.9, 0.8)
const C_AMBER := Color(1.0, 0.72, 0.35)
const C_OUTLINE := Color(0.03, 0.03, 0.06)

var objective: Label
var prompt: Label
var speech: Label
var toast: Label
var meter: Control
var spotted_box: Control
var spotted_bar: ProgressBar
var spotted_label: Label
var controls: PanelContainer
var flash_rect: ColorRect
var fade_rect: ColorRect
var end_panel: PanelContainer
var end_msg: Label
var restart_btn: Button
var _toast_t := 0.0
var _speech_t := 0.0
var _meter_hold := 0.0
var _controls_t := -1.0


func _ready() -> void:
	layer = 5
	flash_rect = _rect(Color(1.0, 0.82, 0.3, 0.0))
	fade_rect = _rect(Color(0, 0, 0, 0))

	objective = _label(19, C_TEXT)
	objective.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	objective.offset_top = 14
	objective.offset_left = 200
	objective.offset_right = -200
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	restart_btn = Button.new()
	restart_btn.text = "Restart (R)"
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	restart_btn.offset_left = -150
	restart_btn.offset_right = -14
	restart_btn.offset_top = 12
	restart_btn.offset_bottom = 48
	restart_btn.add_theme_font_size_override("font_size", 16)
	_style_button(restart_btn)
	restart_btn.pressed.connect(func() -> void: restart_pressed.emit())
	add_child(restart_btn)

	# spotted meter (top centre, under the objective)
	spotted_box = VBoxContainer.new()
	spotted_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	spotted_box.offset_left = -130
	spotted_box.offset_right = 130
	spotted_box.offset_top = 52
	spotted_box.offset_bottom = 100
	add_child(spotted_box)
	spotted_label = _label(18, Color(1.0, 0.5, 0.35), spotted_box)
	spotted_label.text = "SPOTTED!"
	spotted_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spotted_bar = ProgressBar.new()
	spotted_bar.max_value = 1.0
	spotted_bar.show_percentage = false
	spotted_bar.custom_minimum_size = Vector2(260, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.08, 0.8)
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(1.0, 0.35, 0.2)
	fg.set_corner_radius_all(6)
	spotted_bar.add_theme_stylebox_override("background", bg)
	spotted_bar.add_theme_stylebox_override("fill", fg)
	spotted_box.add_child(spotted_bar)
	spotted_box.visible = false

	meter = KeyMeter.new()
	meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	meter.offset_left = 150
	meter.offset_right = 350
	meter.offset_top = -120
	meter.offset_bottom = 120
	meter.visible = false
	add_child(meter)

	speech = _label(22, Color(1.0, 0.92, 0.75))
	speech.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	speech.offset_left = -420
	speech.offset_right = 420
	speech.offset_top = -170
	speech.offset_bottom = -130
	speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	prompt = _label(26, C_AMBER)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_left = -420
	prompt.offset_right = 420
	prompt.offset_top = -110
	prompt.offset_bottom = -70
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	toast = _label(44, Color(1.0, 0.86, 0.35))
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	toast.offset_left = -400
	toast.offset_right = 400
	toast.offset_top = -190
	toast.offset_bottom = -130
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_constant_override("outline_size", 12)

	_build_controls_card()
	_build_end_panel()


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(r)
	return r


func _label(size: int, color: Color, parent: Node = self) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", C_OUTLINE)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.1, 0.86)
	sb.border_color = Color(1.0, 0.62, 0.18, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	return sb


func _style_button(b: Button) -> void:
	var n := _panel_style()
	n.set_content_margin_all(6)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.25, 0.16, 0.06, 0.95)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_color", C_AMBER)


func _build_controls_card() -> void:
	controls = PanelContainer.new()
	controls.add_theme_stylebox_override("panel", _panel_style())
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	controls.offset_left = 30
	controls.offset_top = -170
	controls.offset_right = 360
	controls.offset_bottom = 170
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	controls.add_child(vb)
	var title := _label(24, Color(1.0, 0.8, 0.45), vb)
	title.text = "UNWOUND"
	var rows := [
		["WASD", "move"], ["Shift", "sprint"], ["Space", "jump"],
		["hold E", "wind a machine: let go in the gold!"],
		["Mouse", "camera (click to capture)"], ["Z / C", "turn camera"],
		["R", "restart"], ["H", "show / hide this card"],
	]
	for r in rows:
		var hb := HBoxContainer.new()
		vb.add_child(hb)
		var k := _label(17, C_AMBER, hb)
		k.text = r[0]
		k.custom_minimum_size.x = 80
		var d := _label(17, C_TEXT, hb)
		d.text = r[1]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 210
	var tip := _label(15, Color(0.75, 0.8, 0.95), vb)
	tip.text = "Keep out of the Lamplighter's light."
	_controls_t = 12.0


func toggle_controls() -> void:
	controls.visible = not controls.visible
	_controls_t = -1.0


func hide_controls_soon() -> void:
	if _controls_t > 3.0:
		_controls_t = 3.0


func _build_end_panel() -> void:
	end_panel = PanelContainer.new()
	end_panel.add_theme_stylebox_override("panel", _panel_style())
	end_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	end_panel.offset_left = -300
	end_panel.offset_right = 300
	end_panel.offset_top = -250
	end_panel.offset_bottom = -40
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	end_panel.add_child(vb)
	var msg := _label(26, Color(1.0, 0.85, 0.55), vb)
	end_msg = msg
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := Button.new()
	btn.text = "Play again"
	btn.custom_minimum_size = Vector2(180, 44)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	_style_button(btn)
	btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(btn)
	end_panel.visible = false
	add_child(end_panel)


func show_end(text: String) -> void:
	end_msg.text = text
	end_panel.visible = true
	prompt.text = ""


func say(text: String, seconds := 5.0) -> void:
	speech.text = text
	_speech_t = seconds


func show_toast(text: String, color: Color, seconds := 1.6) -> void:
	toast.text = text
	toast.add_theme_color_override("font_color", color)
	toast.scale = Vector2.ONE * 1.25
	toast.pivot_offset = Vector2(400, 30)
	_toast_t = seconds


func gold_flash() -> void:
	flash_rect.color = Color(1.0, 0.82, 0.3, 0.35)


func set_meter(fill: float, active: bool, result := "") -> void:
	if active:
		meter.visible = true
		meter.fill = fill
		meter.result = ""
		_meter_hold = 0.0
	elif result != "":
		meter.result = result
		_meter_hold = 0.9


func meter_click() -> void:
	meter.click()


func set_spotted(v: float) -> void:
	spotted_box.visible = v > 0.01
	spotted_bar.value = v
	spotted_label.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02)


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		toast.scale = toast.scale.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))
		toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
	else:
		toast.text = ""
	if _speech_t > 0.0:
		_speech_t -= delta
		speech.modulate.a = clampf(_speech_t / 0.5, 0.0, 1.0)
	else:
		speech.text = ""
	if _meter_hold > 0.0:
		_meter_hold -= delta
		if _meter_hold <= 0.0:
			meter.visible = false
			meter.result = ""
	if _controls_t > 0.0:
		_controls_t -= delta
		controls.modulate.a = clampf(_controls_t / 0.6, 0.0, 1.0)
		if _controls_t <= 0.0:
			controls.visible = false
			controls.modulate.a = 1.0
	flash_rect.color.a = maxf(0.0, flash_rect.color.a - delta * 0.8)
