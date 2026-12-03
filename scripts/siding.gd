extends "res://scripts/stop_scene.gd"
## Bocznica: porzucony wagon. Gracz wybiera, czym ma być (pasażerski / bojowy / pancerny),
## i doczepia go na koniec. Przy pełnym składzie (MAX_WAGONS) może zamienić wagon 2 lub 3.
## Pierwszy wagon (pasażerski) zostaje zawsze. Działka z zamienionego wagonu trafiają do skrzyni.

var _buttons: Array[Button] = []
var _replace := 1              # który wagon zamienić przy pełnym składzie
var _replace_label: Label


func _default_type() -> String:
	return "siding"


func _setup() -> void:
	var full := GameState.wagons.size() >= GameState.MAX_WAGONS
	var panel := PanelContainer.new()
	var box := UI.vbox(4)
	panel.add_child(box)
	box.add_child(UI.label("Bocznica - porzucony wagon", 14, Color("f0c75e")))
	if full:
		var r := UI.hbox(6)
		box.add_child(r)
		r.add_child(UI.label("Skład pełny (%d wagony). Zamień:" % GameState.MAX_WAGONS, 10))
		for k in range(1, GameState.wagons.size()):
			var b := UI.button("wagon %d" % (k + 1), _set_replace.bind(k), Vector2(60, 16))
			b.add_theme_font_size_override("font_size", 9)
			r.add_child(b)
		_replace_label = UI.label("", 9, Color("c9b38a"))
		box.add_child(_replace_label)
	else:
		box.add_child(UI.label("Podepnij go jako:", 10))
	var row := UI.hbox(6)
	box.add_child(row)
	for type in GameState.WAGON_TYPES:
		var t: Dictionary = GameState.WAGON_TYPES[type]
		var card := UI.dark_panel()
		var v := UI.vbox(2)
		card.add_child(v)
		v.add_child(UI.texture(load(t["texture"]), 0.5))
		v.add_child(UI.label(t["name"], 11, Color("f0c75e")))
		v.add_child(UI.wrapped(t["desc"], 130, 9))
		var b := UI.button("Ten!", _pick.bind(type), Vector2(80, 18))
		b.add_theme_font_size_override("font_size", 10)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
		b.set_meta("type", type)
		_buttons.append(b)
		row.add_child(card)
	var go := UI.button("Zostaw wagon i jedź", _leave, Vector2(150, 18))
	go.add_theme_font_size_override("font_size", 10)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(go)
	_buttons.append(go)
	UI.place_center(root, panel, 48)
	_refresh()


func _set_replace(k: int) -> void:
	_replace = k
	_refresh()


## Czy zamiana zostawi dość miejsc dla obecnych pasażerów.
func _allowed(type: String) -> bool:
	if GameState.wagons.size() < GameState.MAX_WAGONS:
		return true
	if GameState.wagons[_replace] == type:
		return false
	var seats_after := GameState.seats()
	if GameState.wagons[_replace] == "passenger":
		seats_after -= GameState.SEATS_PER_WAGON
	if type == "passenger":
		seats_after += GameState.SEATS_PER_WAGON
	return seats_after >= GameState.passengers.size()


func _refresh() -> void:
	if _replace_label:
		_replace_label.text = "Zamieniany: wagon %d (%s)" % [_replace + 1,
			GameState.WAGON_TYPES[GameState.wagons[_replace]]["name"]]
	for b in _buttons:
		if b.has_meta("type"):
			b.disabled = not _allowed(b.get_meta("type"))
	refresh_hud()


func _pick(type: String) -> void:
	if not _allowed(type):
		return
	for b in _buttons:
		b.disabled = true
	var full := GameState.wagons.size() >= GameState.MAX_WAGONS
	GameState.set_wagon(type, _replace if full else -1)
	Audio.play("buy")
	train.rebuild()
	refresh_hud()
	UI.float_text(root, "Podpięto: %s!" % GameState.WAGON_TYPES[type]["name"], Vector2(320, 200), Color("f0c75e"))
	await get_tree().create_timer(1.2).timeout
	leave()


func _leave() -> void:
	for b in _buttons:
		b.disabled = true
	leave()
