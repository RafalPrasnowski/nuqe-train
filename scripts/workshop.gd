extends "res://scripts/stop_scene.gd"
## Warsztat: jedno z dwóch działek (na wolne miejsce, a gdy brak - do skrzyni),
## apteczki i zestawy naprawcze (do skrzyni) oraz naprawa pociągu za złom.

var _buy_buttons: Array[Button] = []
var _item_buttons: Array[Button] = []
var _repair_button: Button
var _bought := false


func _default_type() -> String:
	return "workshop"


func _setup() -> void:
	var panel := PanelContainer.new()
	var box := UI.vbox(3)
	panel.add_child(box)
	var head := UI.hbox(8)
	box.add_child(head)
	head.add_child(UI.label("Warsztat - kup jedno z dwóch działek", 13, Color("f0c75e")))
	head.add_child(UI.label("(miejsca: %d/%d, gdy brak - do skrzyni)" % [GameState.gun_count(), GameState.guns.size()],
		9, Color("c9b38a")))

	var row := UI.hbox(10)
	box.add_child(row)
	var stock: Array = GameState.current.get("stock", [])
	if stock.is_empty():
		stock = GameState.make_place("workshop")["stock"]
	for id in stock:
		row.add_child(_gun_card(id))

	var items := UI.hbox(6)
	box.add_child(items)
	for kind in ["medkit", "repair"]:
		var it: Dictionary = GameState.ITEMS[kind]
		var b := UI.button("%s (%d złomu)" % [it["name"], it["price"]], _buy_item.bind(kind), Vector2(150, 20))
		b.icon = load(it["texture"])
		b.add_theme_font_size_override("font_size", 9)
		b.tooltip_text = it["desc"]
		b.set_meta("price", int(it["price"]))
		items.add_child(b)
		_item_buttons.append(b)

	var bottom := UI.hbox(10)
	box.add_child(bottom)
	_repair_button = UI.button("", _repair, Vector2(170, 20))
	_repair_button.add_theme_font_size_override("font_size", 10)
	bottom.add_child(_repair_button)
	var go := UI.button("Odjedź", _leave, Vector2(110, 20))
	go.add_theme_font_size_override("font_size", 10)
	bottom.add_child(go)

	UI.place_center(root, panel, 50)
	_refresh()


func _gun_card(id: String) -> Control:
	var g: Dictionary = GameState.GUNS[id]
	var card := UI.dark_panel()
	var v := UI.vbox(1)
	card.add_child(v)
	var top := UI.hbox(6)
	v.add_child(top)
	top.add_child(UI.texture(load(g["texture"]), 1.5))
	var dmg := "%d" % g["damage"] if int(g["shots"]) == 1 else "%d x %d" % [g["damage"], g["shots"]]
	top.add_child(UI.label("%s  (%s obr.)" % [g["name"], dmg], 12, Color("f0c75e")))
	v.add_child(UI.label(g["desc"], 9))
	var b := UI.button("Kup (%d złomu)" % g["price"], _buy.bind(id), Vector2(130, 18))
	b.add_theme_font_size_override("font_size", 10)
	b.set_meta("price", int(g["price"]))
	v.add_child(b)
	_buy_buttons.append(b)
	return card


func _buy(id: String) -> void:
	var g: Dictionary = GameState.GUNS[id]
	if _bought or GameState.scrap < int(g["price"]):
		return
	var where := GameState.install_gun(id)
	if where == "":
		UI.float_text(root, "Nie ma miejsca ani w skrzyni!", train.center_global() + Vector2(0, -50), Color("ff5a5a"))
		return
	GameState.scrap -= int(g["price"])
	Audio.play("buy")
	_bought = true
	train.rebuild()
	var msg := "Zamontowano: %s!" % g["name"] if where == "mounted" else "%s trafia do skrzyni." % g["name"]
	UI.float_text(root, msg, train.center_global() + Vector2(0, -50), Color("f0c75e"))
	_refresh()


func _buy_item(kind: String) -> void:
	var price: int = GameState.ITEMS[kind]["price"]
	if GameState.scrap < price:
		return
	if not GameState.add_to_crate({"kind": kind}):
		UI.float_text(root, "Skrzynia pełna!", train.center_global() + Vector2(0, -50), Color("ff5a5a"))
		return
	GameState.scrap -= price
	Audio.play("buy")
	UI.float_text(root, "%s do skrzyni" % GameState.ITEMS[kind]["name"], train.center_global() + Vector2(0, -50),
		Color("f0c75e"))
	_refresh()


func _repair() -> void:
	if GameState.scrap < GameState.REPAIR_COST or GameState.hp >= GameState.max_hp:
		return
	GameState.scrap -= GameState.REPAIR_COST
	Audio.play("repair")
	var before := GameState.hp
	GameState.hp = mini(GameState.max_hp, GameState.hp + GameState.REPAIR_AMOUNT)
	UI.float_text(root, "+%d HP" % (GameState.hp - before), Vector2(train.position.x + 38, 230), Color("8fe06a"))
	_refresh()


func _refresh() -> void:
	for b in _buy_buttons:
		b.disabled = _bought or GameState.scrap < int(b.get_meta("price"))
	for b in _item_buttons:
		b.disabled = GameState.scrap < int(b.get_meta("price"))
	_repair_button.text = "Napraw +%d HP (%d złomu)" % [GameState.REPAIR_AMOUNT, GameState.REPAIR_COST]
	_repair_button.disabled = GameState.scrap < GameState.REPAIR_COST or GameState.hp >= GameState.max_hp
	refresh_hud()


func _leave() -> void:
	for b in _buy_buttons + _item_buttons:
		b.disabled = true
	_repair_button.disabled = true
	leave()
