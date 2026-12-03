extends "res://scripts/stop_scene.gd"
## Stacja: można zabrać pasażera. Na razie pasażerowie tylko jadą (umiejętności dojdą później).

var _passenger: Dictionary
var _buttons: Array[Button] = []


func _landmark_path() -> String:
	return GameState.PLACES["station"]["landmark"]


func _setup() -> void:
	_passenger = GameState.make_passenger()
	var panel := PanelContainer.new()
	var box := UI.vbox(6)
	panel.add_child(box)
	box.add_child(UI.label("Stacja", 18, Color("f0c75e")))
	box.add_child(UI.texture(load("res://assets/sprites/passenger_%d.png" % _passenger["look"]), 6.0))
	box.add_child(UI.label("%s czeka na peronie." % _passenger["name"], 13))
	box.add_child(UI.wrapped("\"%s\"" % _passenger["note"], 220, 11, Color("c9b38a")))
	var row := UI.hbox(10)
	box.add_child(row)
	_buttons.append(UI.button("Zabierz pasażera", _take, Vector2(130, 24)))
	_buttons.append(UI.button("Odjedź bez niego", _leave, Vector2(130, 24)))
	for b in _buttons:
		row.add_child(b)
	UI.place_center(root, panel, 34)


func _take() -> void:
	_disable()
	GameState.passengers.append(_passenger)
	Audio.play("repair")
	train.rebuild()
	refresh_hud()
	UI.float_text(root, "%s wsiada do pociągu!" % _passenger["name"], Vector2(train.position.x, 220), Color("f0c75e"))
	await get_tree().create_timer(0.9).timeout
	leave()


func _leave() -> void:
	_disable()
	leave()


func _disable() -> void:
	for b in _buttons:
		b.disabled = true
