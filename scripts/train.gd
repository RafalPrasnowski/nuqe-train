extends Node2D
## Pociąg: duża lokomotywa z maszynistą (główny bohater) w oknie kabiny
## + zawsze doczepiony wagon pasażerski, w którego oknach widać pasażerów.
## 3 miejsca na działka (GameState.guns): wieżyczka na czole, dach kabiny, dach wagonu.
## Punkt (0,0) węzła = lewy dół lokomotywy, stojący na szynie.

const LOCO_TEX := preload("res://assets/sprites/locomotive_big.png")
const CAR_TEX := preload("res://assets/sprites/car_passenger.png")
const DRIVER_TEX := preload("res://assets/sprites/driver.png")
## Miejsca na działka: [czy na wagonie, punkt w sprite'cie, na którym stoi spód działka].
const GUN_MOUNTS := [[false, Vector2(116, 23)], [false, Vector2(12, 5)], [true, Vector2(66, 3)]]
const DRIVER_POS := Vector2(18, 19)        # w oknie kabiny
const CAR_GAP := 4.0
const WINDOW_COUNT := 5
const PERSON_REGION := Rect2(0, 0, 14, 13) # w oknie widać głowę i ramiona

@export var moving := true

var loco: Sprite2D
var car: Sprite2D
var guns: Array[Sprite2D] = []             # indeks = miejsce; null = puste
var driver: Sprite2D
var riders: Array[Sprite2D] = []           # pasażerowie w oknach, w kolejności GameState.passengers
var _cars: Array[Sprite2D] = []
var _t := 0.0


static func window_pos(i: int) -> Vector2:
	return Vector2(11 + i * 22, 17)


static func person_texture(look: int) -> Texture2D:
	return load("res://assets/sprites/person_%d.png" % look)


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_cars.clear()
	riders.clear()
	guns.clear()

	car = _add_car(CAR_TEX, -CAR_TEX.get_width() - CAR_GAP)
	for i in mini(GameState.passengers.size(), WINDOW_COUNT):
		var p := _person_sprite(person_texture(int(GameState.passengers[i]["look"])))
		p.position = window_pos(i)
		car.add_child(p)
		riders.append(p)

	loco = _add_car(LOCO_TEX, 0.0)
	driver = _person_sprite(DRIVER_TEX)
	driver.position = DRIVER_POS
	loco.add_child(driver)
	for i in GUN_MOUNTS.size():
		var parent: Sprite2D = car if GUN_MOUNTS[i][0] else loco
		var mount: Vector2 = GUN_MOUNTS[i][1]
		var base := ColorRect.new() # podstawka (widać też puste miejsce)
		base.color = Color("3b3f4a")
		base.size = Vector2(10, 2)
		base.position = mount + Vector2(1, -2)
		parent.add_child(base)
		var id: String = GameState.guns[i] if i < GameState.guns.size() else ""
		if id == "":
			guns.append(null)
			continue
		var g := Sprite2D.new()
		g.texture = load(GameState.GUNS[id]["texture"])
		g.centered = false
		g.offset = Vector2(0, -g.texture.get_height() + 1)
		g.position = mount
		parent.add_child(g)
		guns.append(g)


func _person_sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = PERSON_REGION
	s.set_meta("base_y", 0.0)
	return s


func _add_car(tex: Texture2D, x: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(x, -tex.get_height())
	s.set_meta("base_y", s.position.y)
	add_child(s)
	_cars.append(s)
	return s


func _process(delta: float) -> void:
	if moving:
		_t += delta
	for i in _cars.size():
		var c := _cars[i]
		if not is_instance_valid(c):
			continue
		var base_y: float = c.get_meta("base_y")
		var bump := 1.0 if moving and fmod(_t * 5.0 + i * 0.6, 2.0) < 0.5 else 0.0
		c.position.y = base_y - bump


# ---------- pozycje ----------

## Globalna pozycja wylotu lufy działka w danym miejscu.
func muzzle_global(slot: int) -> Vector2:
	var g := guns[slot]
	return g.global_position + Vector2(g.texture.get_width(), -g.texture.get_height() / 2.0)


## Prawa krawędź lokomotywy (globalnie).
func front_x() -> float:
	return global_position.x + LOCO_TEX.get_width()


## Górna krawędź lokomotywy (globalnie).
func top_y() -> float:
	return global_position.y - LOCO_TEX.get_height()


func center_global() -> Vector2:
	return global_position + Vector2(LOCO_TEX.get_width() / 2.0, -LOCO_TEX.get_height() / 2.0)


## Środek okna wagonu (globalnie) - tu wsiadają pasażerowie i stąd strzelają.
func window_global(i: int) -> Vector2:
	return car.global_position + window_pos(i) + Vector2(7, 7)


func driver_global() -> Vector2:
	return driver.global_position + Vector2(7, 6)


## Drzwi wagonu na wysokości peronu (globalnie).
func car_door_global() -> Vector2:
	return car.global_position + Vector2(CAR_TEX.get_width() / 2.0, CAR_TEX.get_height() - 12)


# ---------- animacje ----------

func recoil(slot: int) -> void:
	var g := guns[slot]
	var x: float = GUN_MOUNTS[slot][1].x
	var tw := create_tween()
	tw.tween_property(g, "position:x", x - 4, 0.05)
	tw.tween_property(g, "position:x", x, 0.15)
	hop(g, Color(1.8, 1.5, 1.0))


func hit_flash() -> void:
	modulate = Color(2.0, 0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.3)
	var tw2 := create_tween()
	tw2.tween_property(self, "position:x", position.x - 4, 0.05)
	tw2.tween_property(self, "position:x", position.x, 0.12)


## Postać podskakuje w oknie (np. gdy zagrywa swoją kartę).
func hop(s: Sprite2D, color := Color(1.6, 1.6, 1.2)) -> void:
	if not is_instance_valid(s):
		return
	var y := s.position.y
	s.modulate = color
	var tw := create_tween()
	tw.tween_property(s, "position:y", y - 3, 0.08)
	tw.tween_property(s, "position:y", y, 0.12)
	create_tween().tween_property(s, "modulate", Color.WHITE, 0.4)


func hop_driver() -> void:
	hop(driver)


func hop_rider(i: int) -> void:
	if i >= 0 and i < riders.size():
		hop(riders[i])


## Nowy pasażer pojawia się w oknie (po wejściu do wagonu).
func pop_in_rider(i: int) -> void:
	if i < 0 or i >= riders.size():
		return
	var s := riders[i]
	var y := s.position.y
	s.position.y = y + 8
	s.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position:y", y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 1.0, 0.2)
