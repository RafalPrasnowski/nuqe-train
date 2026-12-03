extends Node2D
## Pociąg: duża lokomotywa z maszynistą (główny bohater) w oknie kabiny
## + zawsze doczepiony wagon pasażerski, w którego oknach widać pasażerów.
## 3 miejsca na działka (GameState.guns), każde oznaczone białą przerywaną ramką:
## wieżyczka na czole, dach kabiny, dach wagonu.
## Cały pociąg jest powiększony (SCALE); współrzędne poniżej są w pikselach sprite'ów.
## Punkt (0,0) węzła = lewy dół lokomotywy, stojący na szynie.
##
## Tryb wnętrza (enter_interior): ściany "znikają", widać kabinę i wagon od środka,
## a maszynista (walker) może przejść się po pociągu i obejrzeć pasażerów.

const SCALE := 1.5
const LOCO_TEX := preload("res://assets/sprites/locomotive_big.png")
const CAR_TEX := preload("res://assets/sprites/car_passenger.png")
const DRIVER_TEX := preload("res://assets/sprites/driver.png")
## Miejsca na działka: [czy na wagonie, punkt w sprite'cie, na którym stoi spód działka].
const GUN_MOUNTS := [[false, Vector2(106, 14)], [false, Vector2(10, 5)], [true, Vector2(46, 3)]]
const SLOT_FRAME := Rect2(-2, -17, 36, 19)  # ramka względem punktu montażu (mieści największe działko)
const DRIVER_POS := Vector2(18, 19)        # w oknie kabiny
const CAR_GAP := 4.0
const WINDOW_COUNT := 5
const PERSON_REGION := Rect2(0, 0, 14, 13) # w oknie widać głowę i ramiona
const CAR_FLOOR := 48.0                    # podłoga wagonu (y w sprite'cie)
const LOCO_FLOOR := 52.0                   # podłoga kabiny
const CABIN_SPOT := 30.0                   # gdzie maszynista stoi w kabinie (x w lokomotywie)

const C_INSIDE := Color("3a2c2a")
const C_INSIDE_L := Color("5a4234")
const C_SKY := Color("b07058")
const C_WOOD := Color("4a3426")
const C_WOOD_L := Color("6b4c34")
const C_FLOOR := Color("5f452c")


## Biała przerywana ramka miejsca na działko.
class SlotFrame extends Node2D:
	var rect: Rect2
	var color := Color(1, 1, 1, 0.9)
	const DASH := 3
	const GAP := 2

	func _draw() -> void:
		var t := 1.0 / SCALE # 1 piksel ekranu gry
		var r := rect
		var x := 0
		while x < int(r.size.x):
			var l := mini(DASH, int(r.size.x) - x)
			draw_rect(Rect2(r.position.x + x, r.position.y, l, t), color)
			draw_rect(Rect2(r.position.x + x, r.end.y - t, l, t), color)
			x += DASH + GAP
		var y := 0
		while y < int(r.size.y):
			var l := mini(DASH, int(r.size.y) - y)
			draw_rect(Rect2(r.position.x, r.position.y + y, t, l), color)
			draw_rect(Rect2(r.end.x - t, r.position.y + y, t, l), color)
			y += DASH + GAP


@export var moving := true

var loco: Sprite2D
var car: Sprite2D
var guns: Array[Sprite2D] = []             # indeks = miejsce; null = puste
var slot_frames: Array[SlotFrame] = []
var driver: Sprite2D
var riders: Array[Sprite2D] = []           # pasażerowie w oknach, w kolejności GameState.passengers
var walker: Sprite2D                       # maszynista w całości (tryb wnętrza)
var interior_on := false
var _interior: Array[CanvasItem] = []      # wszystko, co widać tylko we wnętrzu
var _cars: Array[Sprite2D] = []
var _t := 0.0
var _walk_t := 0.0
var _walker_x := 0.0                       # dokładna pozycja (sprite stoi na pełnych pikselach)


static func window_pos(i: int) -> Vector2:
	return Vector2(11 + i * 22, 17)


static func person_texture(look: int) -> Texture2D:
	return load("res://assets/sprites/person_%d.png" % look)


func _ready() -> void:
	scale = Vector2(SCALE, SCALE)
	rebuild()


func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_cars.clear()
	riders.clear()
	guns.clear()
	slot_frames.clear()
	_interior.clear()
	interior_on = false

	car = _add_car(CAR_TEX, -CAR_TEX.get_width() - CAR_GAP)
	_build_car_interior()
	for i in mini(GameState.passengers.size(), WINDOW_COUNT):
		var p := _person_sprite(person_texture(int(GameState.passengers[i]["look"])))
		p.position = window_pos(i)
		car.add_child(p)
		riders.append(p)
		var seated := _full_person(person_texture(int(GameState.passengers[i]["look"])))
		seated.position = Vector2(window_pos(i).x, CAR_FLOOR - 24)
		car.add_child(seated)
		_interior.append(seated)

	loco = _add_car(LOCO_TEX, 0.0)
	_build_cabin_interior()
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
		var frame := SlotFrame.new()
		frame.rect = Rect2(mount + SLOT_FRAME.position, SLOT_FRAME.size)
		parent.add_child(frame)
		slot_frames.append(frame)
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

	# kładka między wagonem a lokomotywą (widać ją we wnętrzu)
	var plank := ColorRect.new()
	plank.color = Color("5d6472")
	plank.position = Vector2(-CAR_GAP - 3, -LOCO_TEX.get_height() + LOCO_FLOOR - 1)
	plank.size = Vector2(CAR_GAP + 6, 2)
	add_child(plank)
	_interior.append(plank)

	walker = _full_person(DRIVER_TEX)
	add_child(walker)
	_interior.append(walker)
	for n in _interior:
		n.visible = false


func _person_sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = PERSON_REGION
	s.set_meta("base_y", 0.0)
	return s


func _full_person(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	return s


func _rect(parent: Node, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## Przekrój wagonu: ściana od środka, okna, ławki, podłoga.
func _build_car_interior() -> void:
	var room := Node2D.new()
	car.add_child(room)
	_interior.append(room)
	_rect(room, Vector2(3, 10), Vector2(118, 38), C_INSIDE)
	_rect(room, Vector2(3, 10), Vector2(118, 3), C_INSIDE_L)
	for i in WINDOW_COUNT:
		var wx := 10 + i * 22
		_rect(room, Vector2(wx, 15), Vector2(16, 16), C_WOOD_L)
		_rect(room, Vector2(wx + 1, 16), Vector2(14, 14), C_SKY)
		_rect(room, Vector2(wx + 1, 24), Vector2(14, 6), C_SKY.darkened(0.3))
		_rect(room, Vector2(wx - 1, 36), Vector2(18, 3), C_WOOD_L) # ławka
		_rect(room, Vector2(wx - 1, 39), Vector2(2, 5), C_WOOD)
		_rect(room, Vector2(wx + 15, 39), Vector2(2, 5), C_WOOD)
	for lx in [32, 76]: # lampy
		_rect(room, Vector2(lx, 11), Vector2(4, 2), Color("f0c75e"))
	_rect(room, Vector2(3, 44), Vector2(118, 4), C_FLOOR)
	_rect(room, Vector2(3, 44), Vector2(118, 1), C_WOOD_L)


## Przekrój kabiny: wnętrze, okno, piec i manetki.
func _build_cabin_interior() -> void:
	var room := Node2D.new()
	loco.add_child(room)
	_interior.append(room)
	_rect(room, Vector2(5, 11), Vector2(40, 42), C_INSIDE)
	_rect(room, Vector2(5, 11), Vector2(40, 3), C_INSIDE_L)
	_rect(room, Vector2(13, 17), Vector2(24, 18), C_SKY)
	_rect(room, Vector2(13, 28), Vector2(24, 7), C_SKY.darkened(0.3))
	_rect(room, Vector2(36, 36), Vector2(9, 14), Color("2a2630")) # piec
	_rect(room, Vector2(38, 41), Vector2(5, 4), Color("e0913a"))
	_rect(room, Vector2(39, 42), Vector2(3, 2), Color("fff0b0"))
	_rect(room, Vector2(34, 26), Vector2(4, 4), Color("8d95a3")) # manometr
	_rect(room, Vector2(35, 27), Vector2(2, 1), Color("c23b3b"))
	_rect(room, Vector2(41, 24), Vector2(1, 10), Color("c23b3b")) # dźwignia
	_rect(room, Vector2(5, 49), Vector2(40, 4), C_FLOOR)
	_rect(room, Vector2(5, 49), Vector2(40, 1), C_WOOD_L)


func _add_car(tex: Texture2D, x: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(x, -tex.get_height())
	s.set_meta("base_y", s.position.y)
	s.set_meta("rail_dy", 0.0)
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
		c.position.y = base_y - bump + float(c.get_meta("rail_dy")) / SCALE


## Przesunięcie pionowe wagonów, gdy pociąg wjeżdża na odnogę toru (piksele ekranu).
## Kolejność: 0 = wagon pasażerski, 1 = lokomotywa.
func set_rail_dy(index: int, dy: float) -> void:
	_cars[index].set_meta("rail_dy", dy)


## Globalny środek wagonu / lokomotywy (do liczenia, gdzie jest na torze).
func car_center_global(index: int) -> Vector2:
	var c := _cars[index]
	return c.to_global(c.texture.get_size() / 2.0)


# ---------- pozycje ----------

## Globalna pozycja wylotu lufy działka w danym miejscu.
func muzzle_global(slot: int) -> Vector2:
	var g := guns[slot]
	return g.to_global(Vector2(g.texture.get_width(), -g.texture.get_height() / 2.0))


## Prawa krawędź lokomotywy (globalnie).
func front_x() -> float:
	return to_global(Vector2(LOCO_TEX.get_width(), 0)).x


## Górna krawędź pociągu razem z ramkami na działka (globalnie).
func top_y() -> float:
	return to_global(Vector2(0, -LOCO_TEX.get_height() + GUN_MOUNTS[1][1].y + SLOT_FRAME.position.y)).y


func center_global() -> Vector2:
	return to_global(Vector2(LOCO_TEX.get_width() / 2.0, -LOCO_TEX.get_height() / 2.0))


## Środek okna wagonu (globalnie) - tu wsiadają pasażerowie i stąd strzelają.
func window_global(i: int) -> Vector2:
	return car.to_global(window_pos(i) + Vector2(7, 7))


func driver_global() -> Vector2:
	return driver.to_global(Vector2(7, 6))


## Drzwi wagonu na wysokości peronu (globalnie).
func car_door_global() -> Vector2:
	return car.to_global(Vector2(CAR_TEX.get_width() / 2.0, CAR_TEX.get_height() - 12))


# ---------- wnętrze i spacer maszynisty ----------
## Pozycje spaceru to x w układzie pociągu (piksele sprite'ów, 0 = tył lokomotywy).

func enter_interior() -> void:
	interior_on = true
	for n in _interior:
		n.visible = true
		n.modulate.a = 0.0
		create_tween().tween_property(n, "modulate:a", 1.0, 0.3)
	for r in riders:
		r.hide()
	driver.hide()
	walker.flip_h = false
	set_walker_x(cabin_x())


func exit_interior() -> void:
	interior_on = false
	for n in _interior:
		var tw := create_tween()
		tw.tween_property(n, "modulate:a", 0.0, 0.3)
		tw.tween_callback(n.hide)
	for r in riders:
		r.show()
	driver.show()


func cabin_x() -> float:
	return CABIN_SPOT


## Najdalej w lewo (koniec wagonu) i w prawo (przód kabiny), dokąd może dojść maszynista.
func walk_min_x() -> float:
	return car.position.x + 6.0


func walk_max_x() -> float:
	return 34.0


## Gdzie stoi pasażer nr i (środek jego postaci).
func seat_x(i: int) -> float:
	return car.position.x + window_pos(i).x + 7.0


## Czy punkt x jest w wagonie (a nie w kabinie / na kładce).
func in_car(x: float) -> bool:
	return x < car.position.x + CAR_TEX.get_width()


func walker_x() -> float:
	return _walker_x


func set_walker_x(x: float) -> void:
	_walker_x = x
	var car_floor := -CAR_TEX.get_height() + CAR_FLOOR
	var loco_floor := -LOCO_TEX.get_height() + LOCO_FLOOR
	var car_end := car.position.x + CAR_TEX.get_width()
	var t := clampf((x - car_end + 2.0) / (CAR_GAP + 4.0), 0.0, 1.0)
	var floor_y := lerpf(car_floor, loco_floor, t)
	var bob := 1.0 if fmod(_walk_t * 8.0, 2.0) < 1.0 else 0.0
	walker.position = Vector2(roundf(x - 7.0), floor_y - 24.0 - bob)


## Krok spaceru: dir = -1 (w lewo) / 1 (w prawo) / 0 (stoi).
func walk_step(dir: float, delta: float, speed := 40.0) -> void:
	if dir == 0.0:
		_walk_t = 0.0
		set_walker_x(walker_x())
		return
	_walk_t += delta
	walker.flip_h = dir < 0.0
	set_walker_x(clampf(walker_x() + dir * speed * delta, walk_min_x(), walk_max_x()))


## Globalna pozycja nad głową maszynisty.
func walker_head_global() -> Vector2:
	return walker.to_global(Vector2(7, -2))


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
