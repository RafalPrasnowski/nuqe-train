extends Node2D
## Jazda między przystankami. Pociąg dojeżdża do rozjazdu i staje przed zwrotnicą:
## tory rozchodzą się na górną (lewą) i dolną (prawą) odnogę, przy każdej drogowskaz.
## Zanim gracz wybierze, maszynista może przejść się po pociągu i obejrzeć pasażerów.
## Po wyborze pociąg wjeżdża na odnogę i jedzie po niej do przystanku
## (kolejny węzeł niewidzialnej mapy GameState.MAP).

const UI := preload("res://scripts/ui.gd")
const Track := preload("res://scripts/track.gd")
const Train := preload("res://scripts/train.gd")
const STOP_X := 430.0          # gdzie zatrzymuje się budynek przystanku (jak w stop_scene.gd)
const FORK_START_X := 900.0    # gdzie (na ekranie) jest rozjazd na początku sceny
const FORK_GAP := 24.0         # pociąg staje tyle przed zwrotnicą
const LANDMARK_AFTER_FORK := 520.0
const SIGN_AFTER_FORK := 110.0
const BRAKING := 60.0          # opóźnienie hamowania (px/s^2)
const MIN_SPEED := 12.0
const WALK_SPEED := 40.0       # piksele sprite'ów pociągu na sekundę
const SIDES := ["Lewa odnoga (górny tor)", "Prawa odnoga (dolny tor)"]

@onready var _landscape: Node2D = $Landscape
@onready var _train: Node2D = $Train
@onready var _root: Control = $UI/Root

var _phase := ""               # approach / choose / walk / depart / finish
var _cruise := 0.0             # prędkość, do której pociąg się rozpędza
var _fork_world := INF
var _branch := -1              # wybrana odnoga (0 górna, 1 dolna)
var _options: Array = []
var _target_scene := ""

var _fork_wrap: Control
var _fork_buttons: Array[Button] = []
var _walk_wrap: Control
var _card_holder: Control
var _card_focus := -99
var _walk_target := NAN
var _returning := false


func _ready() -> void:
	UI.hud(_root)
	_train.moving = true
	if GameState.choices_made == 0:
		Audio.play("whistle")
		create_tween().tween_property(self, "_cruise", GameState.TRAIN_SPEED, 1.5)
	else:
		_cruise = GameState.TRAIN_SPEED
	_landscape.speed = _cruise

	if GameState.journey_finished():
		_phase = "finish"
		_finish()
		return
	_options = GameState.next_options()
	_fork_world = _landscape.distance + FORK_START_X
	_landscape.set_fork(_fork_world)
	for b in _options.size():
		_add_sign(b, GameState.place_of(_options[b]))
	_phase = "approach"


# ---------- jazda ----------

func _fork_screen_x() -> float:
	return _fork_world - _landscape.distance


## Prędkość, przy której pociąg zdąży wyhamować na odcinku d.
func _brake_speed(d: float) -> float:
	return minf(_cruise, maxf(MIN_SPEED, sqrt(2.0 * BRAKING * maxf(d, 0.0))))


func _process(delta: float) -> void:
	match _phase:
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
	# pociąg jedzie po wybranej odnodze
	for i in 2:
		var cx: float = _train.car_center_global(i).x
		_train.set_rail_dy(i, _landscape.rail_offset(cx, _branch))


## Drogowskaz przy odnodze: tabliczka z ikoną przystanku.
func _add_sign(branch: int, place: Dictionary) -> void:
	var s := Node2D.new()
	var dy: float = Track.BRANCH_DY[branch]
	var upper := branch == 0
	var post_h := 14.0 if upper else 6.0
	var foot_y: float = GameState.RAIL_Y + dy + (-3.0 if upper else 48.0)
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
	s.position = Vector2(roundf(_fork_screen_x() + SIGN_AFTER_FORK + (0.0 if upper else 20.0)), foot_y)
	_landscape.add_prop(s, not upper)


# ---------- wybór odnogi ----------

func _show_fork() -> void:
	Audio.play("fork")
	var panel := PanelContainer.new()
	var box := UI.vbox(5)
	panel.add_child(box)
	box.add_child(UI.label("Rozjazd %d/%d! Którędy jedziemy?" % [GameState.choices_made + 1, GameState.TOTAL_CHOICES],
		14, Color("f0c75e")))
	var row := UI.hbox(10)
	box.add_child(row)
	_fork_buttons.clear()
	for i in _options.size():
		var place := GameState.place_of(_options[i])
		var b := Button.new()
		b.custom_minimum_size = Vector2(196, 48)
		b.icon = load(place["icon"])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 10)
		b.text = "%s\n%s\n%s" % [SIDES[i % SIDES.size()], place["name"], place["desc"]]
		b.pressed.connect(_pick.bind(i))
		row.add_child(b)
		_fork_buttons.append(b)
	var walk := UI.button("Przejdź się po pociągu", _start_walk, Vector2(170, 20))
	walk.add_theme_font_size_override("font_size", 10)
	box.add_child(walk)
	walk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fork_buttons.append(walk)

	_fork_wrap = UI.place_center(_root, panel, 28)
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.3)


func _pick_upper() -> void:
	_pick(0)


func _pick_lower() -> void:
	_pick(1)


func _pick(i: int) -> void:
	if _phase != "choose" or i >= _options.size():
		return
	for b in _fork_buttons:
		b.disabled = true
	var tw := create_tween()
	tw.tween_property(_fork_wrap, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_fork_wrap.queue_free)

	var node_id: String = _options[i]
	var place := GameState.place_of(node_id)
	GameState.travel_to(node_id)
	_branch = i
	_target_scene = place["scene"]
	_landscape.place_landmark(place["landmark"], _fork_screen_x() + LANDMARK_AFTER_FORK, Track.BRANCH_DY[i])
	Audio.play("whistle")
	_train.moving = true
	_cruise = 0.0
	create_tween().tween_property(self, "_cruise", GameState.TRAIN_SPEED, 1.2)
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
	_card_holder = UI.vbox(0)
	_card_holder.custom_minimum_size = Vector2(300, 0)
	box.add_child(_card_holder)
	box.add_child(UI.label("A/D lub strzałki - chodzenie, klik w pociąg - idź tam", 9, Color("c9b38a")))
	var back := UI.button("Wróć do kabiny", _go_back, Vector2(130, 20))
	back.add_theme_font_size_override("font_size", 10)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)
	_walk_wrap = UI.place_center(_root, panel, 28)


func _go_back() -> void:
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
	_update_card()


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


## Karta z tym, przy kim stoi maszynista (pasażer / pusty wagon / kabina).
func _update_card() -> void:
	var x: float = _train.walker_x()
	var focus := -1 # -1 kabina, -2 wagon bez nikogo obok
	if _train.in_car(x):
		focus = -2
		for i in mini(GameState.passengers.size(), Train.WINDOW_COUNT):
			if absf(_train.seat_x(i) - x) <= 10.0:
				focus = i
				break
	if focus == _card_focus:
		return
	_card_focus = focus
	for c in _card_holder.get_children():
		c.queue_free()
	if focus == -1:
		_card_holder.add_child(UI.label("Kabina maszynisty", 14, Color("f0c75e")))
		_card_holder.add_child(UI.label("Piec grzeje, manometr drży. Wagon jest z tyłu.", 10))
	elif focus == -2:
		var n := GameState.passengers.size()
		_card_holder.add_child(UI.label("Wagon pasażerski", 14, Color("f0c75e")))
		var t := "Pusto - nikt jeszcze nie wsiadł." if n == 0 else \
			"Zajęte miejsca: %d/%d. Podejdź do kogoś." % [n, GameState.WAGON_SEATS]
		_card_holder.add_child(UI.label(t, 10))
	else:
		var p: Dictionary = GameState.passengers[focus]
		var role: Dictionary = GameState.ROLES[p["role"]]
		var row := UI.hbox(8)
		row.add_child(UI.texture(Train.person_texture(int(p["look"])), 2.0))
		var info := UI.vbox(1)
		info.add_child(UI.label("%s - %s" % [p["name"], role["name"]], 14, Color("f0c75e")))
		info.add_child(UI.label("W walce: %s" % role["desc"], 10, Color("8fe06a")))
		info.add_child(UI.wrapped("\"%s\"" % p["note"], 220, 10, Color("c9b38a")))
		row.add_child(info)
		_card_holder.add_child(row)


# ---------- koniec trasy ----------

func _finish() -> void:
	await get_tree().create_timer(1.5).timeout
	var panel := PanelContainer.new()
	panel.add_child(UI.label("Koniec torów... dojechaliśmy!", 16, Color("f0c75e")))
	UI.place_center(_root, panel, 60)
	Audio.play("win")
	await get_tree().create_timer(2.5).timeout
	GameState.result = "victory"
	GameState.change_scene(GameState.END_SCENE)
