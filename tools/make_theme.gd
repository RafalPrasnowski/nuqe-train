extends SceneTree
## Generuje motyw UI: res://assets/ui_theme.tres (ustawiony w Project Settings > GUI > Theme > Custom).
## Uruchom: Godot --headless --path . --script res://tools/make_theme.gd
## Motyw można też potem edytować bezpośrednio w edytorze Godota.


func _init() -> void:
	var err := ResourceSaver.save(_build_theme(), "res://assets/ui_theme.tres")
	print("ui_theme.tres zapisany, kod: ", err)
	quit()


func _box(bg: Color, border: Color, margin := 6, border_w := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = false
	return sb


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 12
	var text := Color("f2e6c8")
	t.set_stylebox("normal", "Button", _box(Color("3b2c26"), Color("b8693a")))
	t.set_stylebox("hover", "Button", _box(Color("57402f"), Color("f0b060")))
	t.set_stylebox("pressed", "Button", _box(Color("2a1f1b"), Color("f0b060")))
	t.set_stylebox("disabled", "Button", _box(Color("2a2428"), Color("5a5058")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", text)
	t.set_color("font_focus_color", "Button", text)
	t.set_color("font_hover_color", "Button", Color("ffe9a8"))
	t.set_color("font_pressed_color", "Button", Color("ffe9a8"))
	t.set_color("font_disabled_color", "Button", Color("7a7078"))
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.1, 0.07, 0.09, 0.92), Color("8b4a2b"), 8))
	t.set_color("font_color", "Label", text)
	t.set_color("font_outline_color", "Label", Color("120c10"))
	t.set_constant("outline_size", "Label", 2)
	t.set_stylebox("background", "ProgressBar", _box(Color("1a1216"), Color("120c10"), 0, 1))
	t.set_stylebox("fill", "ProgressBar", _box(Color("c23b3b"), Color("120c10"), 0, 1))
	return t
