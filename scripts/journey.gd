extends Node2D
## Jazda między przystankami. Pociąg dojeżdża do rozjazdu i staje przed zwrotnicą:
## tory rozchodzą się na trzy odnogi (górną, środkową, dolną), przy każdej drogowskaz.
## Zanim gracz wybierze, maszynista może przejść się po pociągu, obejrzeć pasażerów
## i otworzyć skrzynię (w kabinie). Po wyborze pociąg wjeżdża na odnogę i jedzie do przystanku.
## Po CHOICES_PER_ACT rozjazdach nie ma wyboru - pociąg wjeżdża do wielkiego miasta (boss).
## Na początku sceny może zagrać radio (komunikat z Eureki) i pojawić się wieści (np. czyjaś śmierć).

const UI := preload("res://scripts/ui.gd")
const Track := preload("res://scripts/track.gd")
const Train := preload("res://scripts/train.gd")
const CrateUI := preload("res://scripts/crate_ui.gd")
const STOP_X := 430.0          # gdzie zatrzymuje się budynek przystanku (jak w stop_scene.gd)
const FORK_START_X := 900.0    # gdzie (na ekranie) jest rozjazd na początku sceny
const FORK_GAP := 24.0         # pociąg staje tyle przed zwrotnicą
const LANDMARK_AFTER_FORK := 520.0
const SIGN_AFTER_FORK := 40.0
const SIGN_SPACING := 46.0
const BRAKING := 60.0          # opóźnienie hamowania (px/s^2)
const MIN_SPEED := 12.0
const WALK_SPEED := 40.0       # piksele sprite'ów pociągu na sekundę
const PAN_MARGIN := 90.0       # maszynista nie podchodzi bliżej lewej krawędzi ekranu
const SIDES := ["Górny tor", "Środkowy tor", "Dolny tor"]
const SIGN_TAGS := ["górny", "prosto", "dolny"]

@onready var _landscape: Node2D = $Landscape
@onready var _train: Node2D = $Train
@onready var _root: Control = $UI/Root

var _phase := ""               # radio / approach / choose / walk / crate / depart / finish
var _cruise := 0.0             # prędkość, do której pociąg się rozpędza
var _fork_world := INF
var _branch := -1              # wybrana odnoga (0 górna, 1 środkowa, 2 dolna)
var _options: Array[Dictionary] = []
var _target_scene := ""
var _hud: Label

var _fork_wrap: Control
var _fork_buttons: Array[Button] = []
var _walk_wrap: Control
var _card_holder: Control
var _card_focus := -99
var _walk_target := NAN
var _returning := false
var _pan := 0.0                # o ile przesunięty jest widok (za maszynistą)


func _ready() -> void:
	_hud = UI.hud(_root)
	_train.moving = true
	if GameState.choices_made == 0:
		Audio.play("whistle")
		create_tween().tween_property(self, "_cruise", GameState.TRAIN_SPEED, 1.5)
	else:
		_cruise = GameState.TRAIN_SPEED
	_landscape.speed = _cruise
	_show_news()

	if not GameState.radio_queue.is_empty():
		_phase = "radio"
		_show_radio(GameState.radio_queue.pop_front())
		return
	_start_leg()


## Odcinek: rozjazd, wjazd do miasta bossa albo finał.
func _start_leg() -> void:
	if GameState.journey_finished():
		_phase = "finish"
		_finish()
		return
	if GameState.boss_due():
		_go_to_boss()
		return
	_options = GameState.next_options()
	_fork_world = _landscape.distance + FORK_START_X
	_landscape.set_fork(_fork_world)
	for b in _options.size():
		_add_sign(b, GameState.place_info(_options[b]))
	_phase = "approach"


# ---------- radio i wieści ----------

func _show_radio(text: String) -> void:
	Audio.play("fork")
	var panel := PanelContainer.new()
	var row := UI.hbox(8)
	panel.add_child(row)
	row.add_child(UI.texture(load("res://assets/sprites/icon_radio.png"), 1.5))
	var box := UI.vbox(4)
	row.add_child(box)
	var title := "Radio trzeszczy..." if GameState.act == 0 else "Radio: %s za nami" % \
		GameState.ACTS[GameState.act - 1]["city"]
	box.add_child(UI.label(title, 13, Color("f0c75e")))
	box.add_child(UI.wrapped(text, 380, 10, Color("c9e0ff")))
	var ok := UI.button("Jedziemy na zachód", func(): _close_radio(panel), Vector2(150, 20))
	ok.add_theme_font_size_override("font_size", 10)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ok)
	UI.place_center(_root, panel, 50)


func _close_radio(panel: Control) -> void:
	if _phase != "radio":
		return
	panel.get_parent().get_parent().queue_free()
	_start_leg()


func _show_news() -> void:
	if GameState.news.is_empty():
		return
	var panel := UI.dark_panel()
	var box := UI.vbox(2)
	panel.add_child(box)
	for n in GameState.news:
		box.add_child(UI.wrapped(n, 420, 10, Color("ff9a7a")))
	GameState.news.clear()
	var wrap := UI.place_center(_root, panel, 8, true)
	Audio.play("hurt")
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(wrap, "modulate:a", 0.0, 0.6)
	tw.tween_callback(wrap.queue_free)


# ---------- jazda ----------

func _fork_screen_x() -> float:
	return _fork_world - _landscape.distance


## Prędkość, przy której pociąg zdąży wyhamować na odcinku d.
func _brake_speed(d: float) -> float:
	return minf(_cruise, maxf(MIN_SPEED, sqrt(2.0 * BRAKING * maxf(d, 0.0))))


func _process(delta: float) -> void:
	match _phase:
		"radio":
			_landscape.speed = _cruise
		"approach":
			var d: float = _fork_screen_x() - (_train.front_x() + FORK_GAP)
			if d <= 0.0:
				_landscape.speed = 0.0
				_train.moving = false
				_phase = "choose"
				_show_fork()
			else:
				_landscape.speed = _brake_speed(d)
		"depart":
			if _landscape.landmark:
				var d: float = _landscape.landmark.position.x - STOP_X
				if d <= 0.0:
					_landscape.landmark.position.x = STOP_X
					_landscape.speed = 0.0
					_phase = "arrived"
					_arrive()
				else:
					_landscape.speed = _brake_speed(d)
		"walk":
			_walk_process(delta)
		"finish":
			_landscape.speed = _cruise
	if _phase != "walk" and _phase != "crate":
		_update_pan(delta)
	# pociąg jedzie po wybranej odnodze
	for i in _train.car_count():
		var cx: float = _train.car_center_global(i).x
		_train.set_rail_dy(i, _landscape.rail_offset(cx, _branch))


## Drogowskaz przy rozjeździe: tabliczka z ikoną przystanku i podpisem odnogi.
func _add_sign(branch: int, place: Dictionary) -> void:
	var s := Node2D.new()
	var post_h := 12.0
	var foot_y: float = GameState.RAIL_Y + Track.BRANCH_DY[0] - 3.0
	var post := ColorRect.new()
	post.color = Color("4a3426")
	post.size = Vector2(3, post_h)
	post.position = Vector2(13, -post_h)
	s.add_child(post)
	var board := ColorRect.new()
	board.color = Color("1a1620")
	board.size = Vector2(30, 30)
	board.position = Vector2(0, -post_h - 30)
	s.add_child(board)
	var inner := ColorRect.new()
	inner.color = Color("5e2f1e")
	inner.size = Vector2(28, 28)
	inner.position = board.position + Vector2(1, 1)
	s.add_child(inner)
	var icon := Sprite2D.new()
	icon.texture = load(place["icon"])
	icon.centered = false
	icon.scale = Vector2(0.75, 0.75)
	icon.position = board.position + Vector2(3, 3)
	s.add_child(icon)
	var tag := UI.label(SIGN_TAGS[branch], 8, Color("f2e6c8"))
	tag.add_theme_constant_override("outline_size", 3)
	tag.position = Vector2(-6, board.position.y - 12)
	tag.custom_minimum_size = Vector2(42, 0)
	s.add_child(tag)
	s.position = Vector2(roundf(_fork_screen_x() + SIGN_AFTER_FORK + branch * SIGN_SPACING), foot_y)
	_landscape.add_prop(s, false)


# ---------- wybór odnogi ----------

func _show_fork() -> void:
	Audio.play("fork")
	var panel := PanelContainer.new()
	var box := UI.vbox(5)
	panel.add_child(box)
	box.add_child(UI.label("Rozjazd %d/%d przed %s. Którędy jedziemy?" % [
		GameState.act_step + 1, GameState.CHOICES_PER_ACT, GameState.act_city()], 13, Color("f0c75e")))
	var row := UI.hbox(6)
	box.add_child(row)
	_fork_buttons.clear()
	var scout := GameState.has_role("scout")
	for i in _options.size():
		var place := GameState.place_info(_options[i])
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 58 if scout else 48)
		b.clip_text = true
		b.icon = load(place["icon"])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 9)
		b.text = "%s\n%s\n%s" % [SIDES[i], place["name"], place["desc"]]
		if scout:
			var t := GameState.scout_text(_options[i])
			b.text += "\nZwiadowca: " + (t if t != "" else "spokojnie")
		b.pressed.connect(_pick.bind(i))
		row.add_child(b)
		_fork_buttons.append(b)
	var walk := UI.button("Przejdź się po pociągu (skrzynia w kabinie)", _start_walk, Vector2(250, 20))
	walk.add_theme_font_size_override("font_size", 10)
	box.add_child(walk)
	walk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fork_buttons.append(walk)

	_fork_wrap = UI.place_center(_root, panel, 50)
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.3)


func _pick_upper() -> void:
	_pick(0)


func _pick_middle() -> void:
	_pick(1)


func _pick_lower() -> void:
	_pick(2)


func _pick(i: int) -> void:
	if _phase != "choose" or i >= _options.size():
		return
	for b in _fork_buttons:
		b.disabled = true
	var tw := create_tween()
	tw.tween_property(_fork_wrap, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_fork_wrap.queue_free)

	var p: Dictionary = _options[i]
	var place := GameState.place_info(p)
	GameState.travel_to(p)
	UI.update_hud(_hud)
	_show_news()
	_branch = i
	_target_scene = place["scene"]
	_landscape.place_landmark(place["landmark"], _fork_screen_x() + LANDMARK_AFTER_FORK, Track.BRANCH_DY[i])
	_depart()


func _depart() -> void:
	Audio.play("whistle")
	_train.moving = true
	_cruise = 0.0
	create_tween().tween_property(self, "_cruise", GameState.TRAIN_SPEED, 1.2)
	_phase = "depart"


## Koniec aktu: bez rozjazdu, prosto do wielkiego miasta.
func _go_to_boss() -> void:
	var p := GameState.boss_place()
	var a: Dictionary = GameState.ACTS[GameState.act]
	GameState.travel_to(p)
	UI.update_hud(_hud)
	_show_news()
	_target_scene = GameState.PLACES["boss"]["scene"]
	var lm: Sprite2D = _landscape.place_landmark(GameState.PLACES["boss"]["landmark"], 900.0)
	lm.modulate = a["tint"]
	var panel := PanelContainer.new()
	var box := UI.vbox(2)
	panel.add_child(box)
	box.add_child(UI.label("Na horyzoncie: %s" % a["city"], 16, Color("ff7a5a")))
	box.add_child(UI.label("Tu nie ma rozjazdu. Coś ogromnego czeka na torach...", 10))
	var wrap := UI.place_center(_root, panel, 50)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(wrap, "modulate:a", 0.0, 0.5)
	tw.tween_callback(wrap.queue_free)
	_phase = "depart"


func _arrive() -> void:
	_train.moving = false
	await get_tree().create_timer(0.4).timeout
	GameState.change_scene(_target_scene)


# ---------- spacer po pociągu ----------

func _start_walk() -> void:
	if _phase != "choose":
		return
	_phase = "walk"
	_fork_wrap.hide()
	_train.enter_interior()
	_returning = false
	_card_focus = -99
	# na początek maszynista sam idzie do pierwszego pasażera (albo na środek pustego wagonu)
	_walk_target = _train.seat_x(0) if not GameState.passengers.is_empty() else _train.seat_x(2)

	var panel := PanelContainer.new()
	var box := UI.vbox(4)
	panel.add_child(box)
	_card_holder = UI.vbox(2)
	_card_holder.custom_minimum_size = Vector2(320, 0)
	box.add_child(_card_holder)
	box.add_child(UI.label("A/D lub strzałki - chodzenie, klik w pociąg - idź tam", 9, Color("c9b38a")))
	var back := UI.button("Wróć do kabiny", _go_back, Vector2(130, 20))
	back.add_theme_font_size_override("font_size", 10)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)
	_walk_wrap = UI.place_center(_root, panel, 50)


func _go_back() -> void:
	if _phase != "walk":
		return
	_returning = true
	_walk_target = _train.cabin_x()


func _walk_process(delta: float) -> void:
	var dir := 0.0
	if not _returning:
		if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
			dir -= 1.0
		if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
			dir += 1.0
		if dir != 0.0:
			_walk_target = NAN
	if dir == 0.0 and not is_nan(_walk_target):
		var diff: float = _walk_target - _train.walker_x()
		if absf(diff) < 1.0:
			_walk_target = NAN
			if _returning:
				_end_walk()
				return
		else:
			dir = signf(diff)
			delta = minf(delta, absf(diff) / WALK_SPEED)
	_train.walk_step(dir, delta, WALK_SPEED)
	_update_pan(delta)
	_update_card()


## Widok przesuwa się za maszynistą, gdy idzie do wagonów za lewą krawędzią ekranu.
func _update_pan(delta: float) -> void:
	var want := 0.0
	if _phase == "walk" or _phase == "crate":
		var gx: float = GameState.TRAIN_X + _train.walker_x() * Train.SCALE
		want = maxf(0.0, PAN_MARGIN - gx)
	var step := (want - _pan) * minf(1.0, delta * 6.0)
	if absf(want - _pan) < 0.5:
		step = want - _pan
	if step == 0.0:
		return
	_pan += step
	_train.position.x = GameState.TRAIN_X + _pan
	_landscape.shift(-step)


func _unhandled_input(event: InputEvent) -> void:
	if _phase != "walk" or _returning:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = _train.to_local(get_global_mouse_position())
		if local.y > -Train.LOCO_TEX.get_height() - 10 and local.y < 4:
			_walk_target = clampf(local.x, _train.walk_min_x(), _train.walk_max_x())


func _end_walk() -> void:
	_phase = "choose"
	_train.walk_step(0.0, 0.0)
	_train.exit_interior()
	_walk_wrap.queue_free()
	_fork_wrap.show()


func _open_crate() -> void:
	if _phase != "walk":
		return
	_phase = "crate"
	_walk_wrap.hide()
	var ui := CrateUI.new()
	ui.train = _train
	ui.closed.connect(_close_crate)
	_root.add_child(ui)


func _close_crate() -> void:
	_phase = "walk"
	_train.rebuild()
	_train.enter_interior()
	_train.set_walker_x(_train.crate_x())
	_walk_wrap.show()
	_card_focus = -99
	UI.update_hud(_hud)


## Karta z tym, przy kim / czym stoi maszynista.
func _update_card() -> void:
	var x: float = _train.walker_x()
	var focus := -1 # -1 kabina, -3 skrzynia, -10-k wagon k bez nikogo obok, i>=0 pasażer
	var k: int = _train.wagon_at(x)
	if k >= 0:
		focus = -10 - k
		for i in GameState.passengers.size():
			if absf(_train.seat_x(i) - x) <= 10.0:
				focus = i
				break
	elif absf(x - _train.crate_x()) <= 8.0:
		focus = -3
	if focus == _card_focus:
		return
	_card_focus = focus
	for c in _card_holder.get_children():
		c.queue_free()
	if focus == -1:
		_card_holder.add_child(UI.label("Kabina maszynisty", 14, Color("f0c75e")))
		_card_holder.add_child(UI.label("Piec grzeje, manometr drży. Skrzynia stoi przy ścianie.", 10))
	elif focus == -3:
		_card_holder.add_child(UI.label("Skrzynia (%d/%d)" % [GameState.crate.size(), GameState.CRATE_SLOTS],
			14, Color("f0c75e")))
		_card_holder.add_child(UI.label("Stroje, działka, apteczki i zestawy naprawcze.", 10))
		var b := UI.button("Otwórz skrzynię", _open_crate, Vector2(130, 20))
		b.add_theme_font_size_override("font_size", 10)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_card_holder.add_child(b)
	elif focus <= -10:
		var wk := -10 - focus
		var type: String = GameState.wagons[wk]
		_card_holder.add_child(UI.label("%s (wagon %d)" % [GameState.WAGON_TYPES[type]["name"], wk + 1],
			14, Color("f0c75e")))
		var t: String = GameState.WAGON_TYPES[type]["desc"]
		if type == "passenger":
			t = "Zajęte miejsca: %d/%d. Podejdź do kogoś." % [GameState.passengers.size(), GameState.seats()]
		_card_holder.add_child(UI.label(t, 10))
	else:
		var p: Dictionary = GameState.passengers[focus]
		var role: Dictionary = GameState.ROLES[p["role"]]
		var row := UI.hbox(8)
		row.add_child(UI.texture(Train.passenger_texture(p), 2.0))
		var info := UI.vbox(1)
		info.add_child(UI.label("%s - %s   HP %d/%d" % [p["name"], role["name"], p["hp"], p["max_hp"]],
			13, Color("f0c75e")))
		info.add_child(UI.label("Rola: %s" % role["desc"], 10, Color("8fe06a")))
		if p["suit"]:
			info.add_child(UI.label("W stroju przeciwradiacyjnym - promieniowanie mu nie szkodzi.", 9, Color("e8c83a")))
		elif GameState.weak(p):
			info.add_child(UI.label("Osłabiony przez promieniowanie!", 9, Color("ff9a7a")))
		info.add_child(UI.wrapped("\"%s\"" % p["note"], 230, 10, Color("c9b38a")))
		row.add_child(info)
		_card_holder.add_child(row)


# ---------- finał ----------

func _finish() -> void:
	await get_tree().create_timer(1.5).timeout
	var panel := PanelContainer.new()
	var box := UI.vbox(4)
	panel.add_child(box)
	box.add_child(UI.label("Eureka! Brama portu się otwiera...", 16, Color("f0c75e")))
	box.add_child(UI.label("Licznik Geigera wreszcie milknie.", 11, Color("8fe06a")))
	UI.place_center(_root, panel, 60)
	Audio.play("win")
	await get_tree().create_timer(3.0).timeout
	GameState.result = "victory"
	GameState.change_scene(GameState.END_SCENE)
