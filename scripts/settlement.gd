extends "res://scripts/stop_scene.gd"
## Bezpieczne osiedle: odpoczynek. Pasażerowie wracają do pełni sił, a czyste powietrze
## zbija licznik promieniowania. Bez walki i bez kosztów.

var _button: Button


func _default_type() -> String:
	return "settlement"


func _setup() -> void:
	var panel := PanelContainer.new()
	var box := UI.vbox(4)
	panel.add_child(box)
	box.add_child(UI.label("Bezpieczne osiedle", 15, Color("f0c75e")))
	box.add_child(UI.wrapped("Za płotem rosną warzywa, ktoś gotuje zupę. Ludzie mogą się wyspać, "
		+ "a powietrze jest tu czystsze.", 330, 10, Color("c9b38a")))
	box.add_child(UI.label("Odpoczynek: pasażerowie do pełna HP, promieniowanie %d." % GameState.RAD_SETTLEMENT,
		10, Color("8fe06a")))
	_button = UI.button("Odpocznij i jedź dalej", _rest, Vector2(170, 20))
	_button.add_theme_font_size_override("font_size", 10)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_button)
	UI.place_center(root, panel, 50)


func _rest() -> void:
	_button.disabled = true
	Audio.play("repair")
	var healed := 0
	for i in GameState.passengers.size():
		var p: Dictionary = GameState.passengers[i]
		var h := GameState.heal_passenger(p, p["max_hp"])
		healed += h
		if h > 0:
			train.hop_rider(i)
			UI.float_text(root, "+%d" % h, train.window_global(i) + Vector2(0, -14), Color("8fe06a"), 11)
	GameState.add_radiation(GameState.RAD_SETTLEMENT)
	refresh_hud()
	UI.float_text(root, "Promieniowanie %d" % GameState.RAD_SETTLEMENT, Vector2(560, 50), Color("8fe06a"))
	await get_tree().create_timer(1.4).timeout
	leave()
