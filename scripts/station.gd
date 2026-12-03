extends "res://scripts/stop_scene.gd"
## Stacja: można zabrać pasażera. Wsiadający idzie wzdłuż pociągu do wagonu i pojawia się w oknie.
## Każdy pasażer ma stałą rolę (strzelec, mechanik, lekarz, zwiadowca...).

const Train := preload("res://scripts/train.gd")
const WALK_SPEED := 70.0
const GROUND_Y := 300.0        # pasażer idzie po ziemi przed torami, żeby było go widać

var _passenger: Dictionary
var _buttons: Array[Button] = []
var _panel_wrap: Control


func _default_type() -> String:
	return "station"


func _setup() -> void:
	_passenger = GameState.current.get("passenger", GameState.make_passenger())
	var role: Dictionary = GameState.ROLES[_passenger["role"]]
	var panel := PanelContainer.new()
	var box := UI.vbox(4)
	panel.add_child(box)
	box.add_child(UI.label("Stacja", 15, Color("f0c75e")))
	var who := UI.hbox(8)
	box.add_child(who)
	who.add_child(UI.texture(Train.person_texture(int(_passenger["look"])), 2.0))
	var info := UI.vbox(1)
	who.add_child(info)
	info.add_child(UI.label("%s (%s) czeka na peronie." % [_passenger["name"], role["name"]], 12))
	info.add_child(UI.wrapped("\"%s\"" % _passenger["note"], 230, 10, Color("c9b38a")))
	info.add_child(UI.label("Rola: %s" % role["desc"], 10, Color("8fe06a")))
	var row := UI.hbox(10)
	box.add_child(row)
	var take := UI.button("Zabierz pasażera", _take, Vector2(130, 20))
	if GameState.wagon_full():
		take.disabled = true
		take.text = "Wagon pełny"
	_buttons.append(take)
	_buttons.append(UI.button("Odjedź bez niego", _leave, Vector2(130, 20)))
	for b in _buttons:
		b.add_theme_font_size_override("font_size", 10)
		row.add_child(b)
	_panel_wrap = UI.place_center(root, panel, 50)


func _take() -> void:
	_disable()
	create_tween().tween_property(_panel_wrap, "modulate:a", 0.0, 0.25)
	await _walk_to_car()
	GameState.add_passenger(_passenger)
	Audio.play("repair")
	train.rebuild()
	train.pop_in_rider(GameState.passengers.size() - 1)
	refresh_hud()
	UI.float_text(root, "%s wsiada do pociągu!" % _passenger["name"],
		train.window_global(GameState.passengers.size() - 1) + Vector2(0, -22), Color("f0c75e"))
	await get_tree().create_timer(1.1).timeout
	leave()


## Pasażer wychodzi spod stacji, idzie wzdłuż pociągu (przed nim) i wchodzi do wagonu.
func _walk_to_car() -> void:
	var tex: Texture2D = Train.person_texture(int(_passenger["look"]))
	var p := Sprite2D.new()
	p.texture = tex
	p.centered = false
	p.flip_h = true # idzie w lewo
	p.scale = Vector2(Train.SCALE, Train.SCALE) # tej samej wielkości co pasażerowie w pociągu
	var door_x: float = landscape.landmark.position.x + 60.0
	p.position = Vector2(door_x, GROUND_Y - tex.get_height() * Train.SCALE)
	p.modulate.a = 0.0
	add_child(p) # dodany po pociągu = rysowany przed nim
	var fade := create_tween()
	fade.tween_property(p, "modulate:a", 1.0, 0.2)
	await fade.finished

	var target_x: float = maxf(10.0, train.car_door_global(GameState.passengers.size()).x - 7.0 * Train.SCALE)
	var dur := minf(3.0, absf(p.position.x - target_x) / WALK_SPEED)
	var base_y := p.position.y
	var walk := create_tween()
	walk.tween_property(p, "position:x", target_x, dur)
	var t := 0.0
	while walk.is_running():
		t += get_process_delta_time()
		p.position.y = base_y - (1.0 if fmod(t * 8.0, 2.0) < 1.0 else 0.0)
		await get_tree().process_frame
	var out := create_tween()
	out.tween_property(p, "modulate:a", 0.0, 0.2)
	await out.finished
	p.queue_free()


func _leave() -> void:
	_disable()
	leave()


func _disable() -> void:
	for b in _buttons:
		b.disabled = true
