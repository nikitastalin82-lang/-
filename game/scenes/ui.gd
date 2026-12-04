extends CanvasLayer

## HUD: заголовок локации, шестерёнка настроек справа сверху и окно
## «Обучение» со списком управления. Крест и полоса подсказок убраны.

const ACCENT := Color(0.28, 0.86, 1.0)
const TEXT := Color(0.93, 0.96, 1.0)
const MUTED := Color(0.62, 0.69, 0.78)

const CONTROLS := [
	["WASD", "движение"],
	["Shift", "бег"],
	["Space", "прыжок"],
	["ЛКМ", "атака"],
	["Мышь", "обзор камерой"],
	["Esc", "выход"],
]

var _hud: Control
var _menu: PanelContainer
var _training: Control
var _gear: Button


func _ready() -> void:
	if OS.get_environment("UI_OFF") == "1":
		return
	_hud = Control.new()
	_hud.name = "HUD"
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_vignette()
	_build_title()
	_build_gear()
	_build_menu()
	_build_training()
	_fade_in()


# --------------------------------------------------------------- background

func _build_vignette() -> void:
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.5;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv * vec2(1.12, 1.0));
	float v = smoothstep(0.32, 0.74, d);
	COLOR = vec4(0.0, 0.01, 0.03, v * strength);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	_hud.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_title() -> void:
	var panel := PanelContainer.new()
	panel.name = "TitlePanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel(Color(0.03, 0.05, 0.09, 0.55), 12, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.32)))
	panel.position = Vector2(24, 20)
	_hud.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var bar := ColorRect.new()
	bar.color = ACCENT
	bar.custom_minimum_size = Vector2(3, 32)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(_label("СРЕДНЕВЕКОВЫЙ ГОРОД", 18, TEXT))
	col.add_child(_label("центральная площадь  ·  гильдия на западе", 11, MUTED))


# ------------------------------------------------------------------- gear

func _build_gear() -> void:
	_gear = Button.new()
	_gear.name = "GearButton"
	_gear.flat = true
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.custom_minimum_size = Vector2(46, 46)
	_gear.add_theme_stylebox_override("normal", _panel(Color(0.03, 0.05, 0.09, 0.55), 10, Color(1, 1, 1, 0.10)))
	_gear.add_theme_stylebox_override("hover", _panel(Color(0.06, 0.10, 0.16, 0.75), 10, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.55)))
	_gear.add_theme_stylebox_override("pressed", _panel(Color(0.02, 0.04, 0.07, 0.85), 10, ACCENT))
	_gear.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_hud.add_child(_gear)
	_gear.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_gear.offset_left = -70
	_gear.offset_top = 20
	_gear.offset_right = -24
	_gear.offset_bottom = 66
	_gear.pressed.connect(_toggle_menu)

	var icon := GearIcon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gear.add_child(icon)


func _build_menu() -> void:
	_menu = PanelContainer.new()
	_menu.name = "Menu"
	_menu.visible = false
	_menu.add_theme_stylebox_override("panel", _panel(Color(0.04, 0.06, 0.11, 0.92), 12, Color(1, 1, 1, 0.12)))
	_hud.add_child(_menu)
	_menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_menu.offset_left = -196
	_menu.offset_top = 74
	_menu.offset_right = -24
	_menu.offset_bottom = 74

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_menu.add_child(col)

	var learn := Button.new()
	learn.text = "Обучение"
	learn.focus_mode = Control.FOCUS_NONE
	learn.custom_minimum_size = Vector2(150, 34)
	learn.add_theme_font_size_override("font_size", 14)
	learn.add_theme_color_override("font_color", TEXT)
	learn.add_theme_stylebox_override("normal", _panel(Color(0.06, 0.10, 0.16, 0.9), 8, Color(1, 1, 1, 0.10)))
	learn.add_theme_stylebox_override("hover", _panel(Color(0.10, 0.18, 0.28, 0.95), 8, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.6)))
	learn.add_theme_stylebox_override("pressed", _panel(Color(0.03, 0.05, 0.09, 0.95), 8, ACCENT))
	col.add_child(learn)
	learn.pressed.connect(_show_training)


func _toggle_menu() -> void:
	_menu.visible = not _menu.visible


# --------------------------------------------------------------- training

func _build_training() -> void:
	_training = Control.new()
	_training.name = "Training"
	_training.visible = false
	_training.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud.add_child(_training)
	_training.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.03, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_training.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_training.visible = false)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel(Color(0.05, 0.07, 0.12, 0.97), 16, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.45)))
	_training.add_child(panel)
	panel.custom_minimum_size = Vector2(400, 0)
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -200
	panel.offset_right = 200
	panel.offset_top = -175
	panel.offset_bottom = 175
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(_label("ОБУЧЕНИЕ", 20, ACCENT))
	col.add_child(_label("Управление в игре:", 12, MUTED))

	for row_data in CONTROLS:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		col.add_child(r)
		var key := _label(row_data[0], 14, ACCENT)
		key.custom_minimum_size = Vector2(90, 0)
		r.add_child(key)
		r.add_child(_label(row_data[1], 14, TEXT))

	var close := Button.new()
	close.text = "Закрыть"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(0, 34)
	close.add_theme_font_size_override("font_size", 14)
	close.add_theme_color_override("font_color", TEXT)
	close.add_theme_stylebox_override("normal", _panel(Color(0.06, 0.10, 0.16, 0.9), 8, Color(1, 1, 1, 0.10)))
	close.add_theme_stylebox_override("hover", _panel(Color(0.10, 0.18, 0.28, 0.95), 8, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.6)))
	close.add_theme_stylebox_override("pressed", _panel(Color(0.03, 0.05, 0.09, 0.95), 8, ACCENT))
	col.add_child(close)
	close.pressed.connect(func(): _training.visible = false)


func _show_training() -> void:
	_menu.visible = false
	_training.visible = true


# --------------------------------------------------------------- helpers

func _panel(bg: Color, radius: int, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _fade_in() -> void:
	_hud.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_hud, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)


## Шестерёнка рисуется кодом — не зависит от наличия символа в шрифте.
class GearIcon extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.85, 0.90, 0.97)
		var teeth := 8
		var r_out := minf(size.x, size.y) * 0.30
		var r_in := r_out * 0.74
		var tooth_w := r_out * 0.30
		for i in teeth:
			var a := TAU * float(i) / float(teeth)
			var dir := Vector2(cos(a), sin(a))
			var perp := Vector2(-dir.y, dir.x)
			var base := c + dir * (r_out * 0.80)
			var p0 := base + perp * tooth_w
			var p1 := base - perp * tooth_w
			var p2 := c + dir * (r_out * 1.32) - perp * tooth_w * 0.7
			var p3 := c + dir * (r_out * 1.32) + perp * tooth_w * 0.7
			draw_colored_polygon(PackedVector2Array([p0, p3, p2, p1]), col)
		draw_circle(c, r_out, col)
		draw_circle(c, r_in, Color(0.06, 0.09, 0.14))
