extends Control
## Ekran końca gry (dojechanie do końca trasy albo zniszczenie pociągu).

const UI := preload("res://scripts/ui.gd")


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := UI.vbox(8)
	panel.add_child(box)

	if GameState.result == "victory":
		box.add_child(UI.label("Dojechaliście do końca trasy!", 22, Color("f0c75e")))
	else:
		box.add_child(UI.label("Pociąg został rozbity...", 22, Color("ff5a5a")))

	box.add_child(UI.label("HP pociągu: %d/%d" % [GameState.hp, GameState.max_hp]))
	box.add_child(UI.label("Złom: %d" % GameState.scrap))
	var gun_names: Array[String] = []
	for id in GameState.guns:
		if id != "":
			gun_names.append(GameState.GUNS[id]["name"])
	box.add_child(UI.label("Działka: %s" % ", ".join(gun_names)))
	box.add_child(UI.label("Pokonane ghule: %d" % GameState.ghouls_killed))
	var names: Array[String] = []
	for p in GameState.passengers:
		names.append(p["name"])
	box.add_child(UI.label("Pasażerowie: %s" % (", ".join(names) if not names.is_empty() else "brak")))

	var row := UI.hbox(10)
	box.add_child(row)
	var again := UI.button("Zagraj ponownie", _play_again, Vector2(140, 28))
	row.add_child(again)
	row.add_child(UI.button("Menu główne", func(): GameState.change_scene(GameState.MENU_SCENE), Vector2(140, 28)))
	again.grab_focus()


func _play_again() -> void:
	GameState.new_game()
	GameState.change_scene(GameState.JOURNEY_SCENE)
