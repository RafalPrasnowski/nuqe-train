extends Control
## Ekran końca gry: dojazd do Eureki (wynik = uratowani ludzie) albo zniszczenie pociągu.

const UI := preload("res://scripts/ui.gd")


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := UI.vbox(8)
	panel.add_child(box)

	var saved := GameState.passengers.size()
	if GameState.result == "victory":
		box.add_child(UI.label("Dojechaliście do Eureki!", 22, Color("f0c75e")))
		box.add_child(UI.label("Uratowani: %d z %d zabranych ludzi" % [saved, GameState.taken_total], 16,
			Color("8fe06a")))
	else:
		box.add_child(UI.label("Pociąg został rozbity...", 22, Color("ff5a5a")))
		box.add_child(UI.label("Zginęli wszyscy na pokładzie. Dojechaliście do: %s (rozjazd %d)." % [
			GameState.act_city(), GameState.act_step], 11))

	var names: Array[String] = []
	for p in GameState.passengers:
		names.append(p["name"])
	if GameState.result == "victory":
		box.add_child(UI.wrapped("Dowiezieni: %s" % (", ".join(names) if not names.is_empty() else "nikt..."),
			420, 11))
	if not GameState.lost.is_empty():
		box.add_child(UI.wrapped("Polegli w drodze: %s" % ", ".join(GameState.lost), 420, 10, Color("ff9a7a")))
	box.add_child(UI.label("Pokonane ghule: %d   Złom: %d   Promieniowanie: %d mSv" % [
		GameState.ghouls_killed, GameState.scrap, int(GameState.radiation)], 10, Color("c9b38a")))

	var row := UI.hbox(10)
	box.add_child(row)
	var again := UI.button("Zagraj ponownie", _play_again, Vector2(140, 28))
	row.add_child(again)
	row.add_child(UI.button("Menu główne", func(): GameState.change_scene(GameState.MENU_SCENE), Vector2(140, 28)))
	again.grab_focus()


func _play_again() -> void:
	GameState.new_game()
	GameState.change_scene(GameState.JOURNEY_SCENE)
