extends Control
## Okno skrzyni (30 miejsc). Wszystko przeciąga się myszką:
##   strój / apteczka -> na pasażera, działko -> na miejsce na działko (stare wraca do skrzyni),
##   działko z miejsca -> do skrzyni, zestaw naprawczy -> na kartę pociągu.
## Strój zdejmuje się przyciskiem na karcie pasażera.

signal closed

const UI := preload("res://scripts/ui.gd")
const Train := preload("res://scripts/train.gd")
const COLS := 10
const SLOT := 26

var train: Node2D
var _panel: PanelContainer
var _info: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_build()


func _build() -> void:
	if _panel:
		_panel.queue_free()
	_panel = PanelContainer.new()
	add_child(_panel)
	var box := UI.vbox(4)
	_panel.add_child(box)

	var head := UI.hbox(10)
	box.add_child(head)
	head.add_child(UI.label("Skrzynia %d/%d" % [GameState.crate.size(), GameState.CRATE_SLOTS], 14, Color("f0c75e")))
	var close := UI.button("Zamknij", _close, Vector2(80, 18))
	close.add_theme_font_size_override("font_size", 10)
	head.add_child(close)

	# siatka skrzyni
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for i in GameState.CRATE_SLOTS:
		var item: Dictionary = GameState.crate[i] if i < GameState.crate.size() else {}
		var cell := _cell(item, Vector2(SLOT, SLOT))
		cell.set_drag_forwarding(_drag_crate.bind(i, cell), _can_drop_crate, _drop_crate)
		if not item.is_empty():
			cell.tooltip_text = GameState.item_desc(item)
			cell.mouse_entered.connect(func(): _info.text = GameState.item_desc(item))
		grid.add_child(cell)

	_info = UI.label("Przeciągnij rzecz ze skrzyni na pasażera, działko albo pociąg.", 9, Color("c9b38a"))
	box.add_child(_info)

	# działka + pociąg
	var row := UI.hbox(4)
	box.add_child(row)
	row.add_child(UI.label("Działka:", 10))
	for s in GameState.guns.size():
		var id: String = GameState.guns[s]
		var item := {} if id == "" else {"kind": "gun", "id": id}
		var cell := _cell(item, Vector2(38, SLOT), true)
		cell.set_drag_forwarding(_drag_slot.bind(s, cell), _can_drop_slot, _drop_slot.bind(s))
		cell.tooltip_text = "Miejsce %d: %s" % [s + 1, "puste" if id == "" else GameState.GUNS[id]["name"]]
		row.add_child(cell)
	var hp_card := UI.dark_panel()
	hp_card.add_child(UI.label("Pociąg\nHP %d/%d" % [GameState.hp, GameState.max_hp], 9, Color("ff9a7a")))
	hp_card.set_drag_forwarding(Callable(), _can_drop_train, _drop_train)
	row.add_child(hp_card)

	# pasażerowie
	box.add_child(UI.label("Pasażerowie (strój chroni przed promieniowaniem, apteczka leczy):", 9))
	var pgrid := GridContainer.new()
	pgrid.columns = 5
	pgrid.add_theme_constant_override("h_separation", 3)
	pgrid.add_theme_constant_override("v_separation", 3)
	pgrid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pgrid)
	if GameState.passengers.is_empty():
		box.add_child(UI.label("Nikt jeszcze nie wsiadł.", 9, Color("c9b38a")))
	for i in GameState.passengers.size():
		pgrid.add_child(_passenger_card(i))

	_panel.reset_size()
	_panel.position = ((Vector2(640, 360) - _panel.size) / 2.0).round()


## Pole z przedmiotem (albo puste).
func _cell(item: Dictionary, size: Vector2, slot_frame := false) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.09, 0.95)
	sb.border_color = Color(1, 1, 1, 0.7) if slot_frame else Color("5e2f1e")
	sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	if not item.is_empty():
		var t := TextureRect.new()
		t.texture = GameState.item_texture(item)
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.custom_minimum_size = size - Vector2(4, 4)
		p.add_child(t)
	return p


func _passenger_card(i: int) -> Control:
	var ps: Dictionary = GameState.passengers[i]
	var card := UI.dark_panel()
	card.custom_minimum_size = Vector2(108, 0)
	var row := UI.hbox(3)
	card.add_child(row)
	row.add_child(UI.texture(Train.passenger_texture(ps), 1.0))
	var v := UI.vbox(0)
	row.add_child(v)
	var name_l := UI.label(ps["name"], 9, Color("f0c75e"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(name_l)
	var st := "%s  HP %d/%d" % [GameState.ROLES[ps["role"]]["name"], ps["hp"], ps["max_hp"]]
	var st_l := UI.label(st, 8, Color("ff9a7a") if GameState.weak(ps) else Color("8fe06a"))
	st_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(st_l)
	if ps["suit"]:
		var off := UI.button("zdejmij strój", _take_off_suit.bind(i), Vector2(70, 12))
		off.add_theme_font_size_override("font_size", 8)
		v.add_child(off)
	card.set_drag_forwarding(Callable(), _can_drop_passenger.bind(i), _drop_passenger.bind(i))
	return card


# ---------- przeciąganie ----------

func _preview(item: Dictionary) -> Control:
	var t := TextureRect.new()
	t.texture = GameState.item_texture(item)
	t.scale = Vector2(2, 2)
	t.modulate.a = 0.85
	return t


func _drag_crate(_pos: Vector2, i: int, cell: Control) -> Variant:
	if i >= GameState.crate.size():
		return null
	cell.set_drag_preview(_preview(GameState.crate[i]))
	return {"from": "crate", "index": i, "item": GameState.crate[i]}


func _drag_slot(_pos: Vector2, s: int, cell: Control) -> Variant:
	if GameState.guns[s] == "":
		return null
	var item := {"kind": "gun", "id": GameState.guns[s]}
	cell.set_drag_preview(_preview(item))
	return {"from": "slot", "index": s, "item": item}


func _can_drop_crate(_pos: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("from") == "slot" and GameState.crate.size() < GameState.CRATE_SLOTS


func _drop_crate(_pos: Vector2, data: Variant) -> void:
	var s: int = data["index"]
	if GameState.add_to_crate({"kind": "gun", "id": GameState.guns[s]}):
		GameState.guns[s] = ""
		Audio.play("click")
	_build()


func _can_drop_slot(_pos: Vector2, data: Variant) -> bool:
	return data is Dictionary and data["item"]["kind"] == "gun"


func _drop_slot(_pos: Vector2, data: Variant, s: int) -> void:
	var id: String = data["item"]["id"]
	if data["from"] == "slot": # zamiana miejsc dwóch działek
		var other: int = data["index"]
		GameState.guns[other] = GameState.guns[s]
		GameState.guns[s] = id
	else:
		var old: String = GameState.guns[s]
		GameState.crate.remove_at(data["index"])
		GameState.guns[s] = id
		if old != "":
			GameState.add_to_crate({"kind": "gun", "id": old})
	Audio.play("buy")
	_build()


func _can_drop_passenger(_pos: Vector2, data: Variant, i: int) -> bool:
	if not (data is Dictionary and data["from"] == "crate"):
		return false
	var ps: Dictionary = GameState.passengers[i]
	match data["item"]["kind"]:
		"suit":
			return not ps["suit"]
		"medkit":
			return ps["hp"] < ps["max_hp"]
	return false


func _drop_passenger(_pos: Vector2, data: Variant, i: int) -> void:
	var ps: Dictionary = GameState.passengers[i]
	GameState.crate.remove_at(data["index"])
	if data["item"]["kind"] == "suit":
		ps["suit"] = true
		_info.text = "%s zakłada strój." % ps["name"]
	else:
		GameState.heal_passenger(ps, GameState.ITEMS["medkit"]["heal"])
	Audio.play("repair")
	_build()


func _can_drop_train(_pos: Vector2, data: Variant) -> bool:
	return data is Dictionary and data["from"] == "crate" and data["item"]["kind"] == "repair" \
		and GameState.hp < GameState.max_hp


func _drop_train(_pos: Vector2, data: Variant) -> void:
	GameState.crate.remove_at(data["index"])
	GameState.hp = mini(GameState.max_hp, GameState.hp + GameState.ITEMS["repair"]["repair"])
	Audio.play("repair")
	_build()


func _take_off_suit(i: int) -> void:
	var ps: Dictionary = GameState.passengers[i]
	if not GameState.add_to_crate({"kind": "suit"}):
		_info.text = "Skrzynia pełna!"
		return
	ps["suit"] = false
	Audio.play("click")
	_build()


func _close() -> void:
	closed.emit()
	queue_free()
