extends RefCounted
## Pomocnicze funkcje do budowania prostego UI z kodu.
## Użycie: const UI := preload("res://scripts/ui.gd")

const TEXT_COLOR := Color("f2e6c8")


static func label(text: String, size := 12, color := TEXT_COLOR) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func wrapped(text: String, width: float, size := 11, color := TEXT_COLOR) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


static func button(text: String, callback: Callable, min_size := Vector2(120, 26)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.pressed.connect(callback)
	return b


static func vbox(separation := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h


static func texture(tex: Texture2D, scale := 2.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(tex.get_width(), tex.get_height()) * scale
	return t


static func dark_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.05, 0.9)
	sb.border_color = Color("5e2f1e")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", sb)
	return p


## Wstawia node wyśrodkowany poziomo, przy górnej (lub dolnej) krawędzi ekranu.
## Zwraca kontener-otoczkę (żeby łatwo usunąć całość).
static func place_center(root: Control, node: Control, margin: int, at_bottom := false) -> Control:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_bottom" if at_bottom else "margin_top", margin)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_END if at_bottom else BoxContainer.ALIGNMENT_BEGIN
	m.add_child(v)
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(node)
	root.add_child(m)
	return m


## Pasek informacji w lewym górnym rogu + licznik promieniowania (Geiger) w prawym.
## Odświeżanie: UI.update_hud(label).
static func hud(root: Control) -> Label:
	var p := dark_panel()
	p.position = Vector2(4, 4)
	var l := label("", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	p.add_child(l)
	root.add_child(p)

	var rp := dark_panel()
	rp.name = "Geiger"
	var row := hbox(4)
	rp.add_child(row)
	row.add_child(texture(load("res://assets/sprites/icon_city.png"), 0.4))
	var rl := label("", 10)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(rl)
	root.add_child(rp)
	rp.position = Vector2(640 - 4 - 150, 4)
	l.set_meta("rad", rl)
	l.set_meta("rad_panel", rp)
	update_hud(l)
	return l


static func update_hud(l: Label) -> void:
	l.text = GameState.hud_text()
	var rl: Label = l.get_meta("rad")
	rl.text = "Promieniowanie: %d mSv\n%s" % [int(GameState.radiation), GameState.rad_text()]
	rl.add_theme_color_override("font_color", GameState.rad_color())
	var rp: Control = l.get_meta("rad_panel")
	rp.reset_size()
	rp.position = Vector2(640 - 4 - rp.size.x, 4)


## Wyskakujący tekst (obrażenia itp.), który unosi się i znika.
static func float_text(root: Control, text: String, pos: Vector2, color := Color.WHITE, size := 14) -> void:
	var l := label(text, size, color)
	l.add_theme_constant_override("outline_size", 4)
	root.add_child(l)
	l.reset_size()
	l.position = pos - Vector2(l.size.x / 2.0, l.size.y / 2.0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 26, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


## Pasek życia z napisem.
static func bar(width: float, fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(width, 10)
	b.size = Vector2(width, 10)
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = Color("120c10")
	sb.set_border_width_all(1)
	b.add_theme_stylebox_override("fill", sb)
	var l := label("", 8)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.name = "Text"
	b.add_child(l)
	return b


static func set_bar(b: ProgressBar, value: int, max_value: int) -> void:
	b.max_value = max_value
	b.value = value
	(b.get_node("Text") as Label).text = "%d / %d" % [value, max_value]
