extends Node2D
## Pociąg: lokomotywa z działkiem na czole + wagony z pasażerami (po 2 na wagon).
## Punkt (0,0) węzła = lewy dół lokomotywy, stojący na szynie.

const LOCO_TEX := preload("res://assets/sprites/locomotive.png")
const WAGON_TEX := preload("res://assets/sprites/wagon.png")
const GUN_MOUNT := Vector2(60, 9)          # w pikselach sprite'a lokomotywy
const WAGON_SPACING := 60.0
const WINDOWS := [Vector2(11, 12), Vector2(39, 12)]
const PASSENGERS_PER_WAGON := 2

@export var moving := true

var loco: Sprite2D
var gun: Sprite2D
var _cars: Array[Sprite2D] = []
var _t := 0.0


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_cars.clear()
	var count := GameState.passengers.size()
	var wagons := ceili(count / float(PASSENGERS_PER_WAGON))
	for i in wagons:
		var w := _add_car(WAGON_TEX, -WAGON_SPACING * (i + 1))
		for j in PASSENGERS_PER_WAGON:
			var idx := i * PASSENGERS_PER_WAGON + j
			if idx >= count:
				break
			var p := Sprite2D.new()
			p.texture = load("res://assets/sprites/passenger_%d.png" % int(GameState.passengers[idx]["look"]))
			p.centered = false
			p.position = WINDOWS[j]
			w.add_child(p)
	loco = _add_car(LOCO_TEX, 0.0)
	gun = Sprite2D.new()
	gun.texture = load(GameState.get_gun()["texture"])
	gun.centered = false
	gun.offset = Vector2(0, -floorf(gun.texture.get_height() / 2.0))
	gun.position = GUN_MOUNT
	loco.add_child(gun)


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


## Globalna pozycja wylotu lufy.
func muzzle_global() -> Vector2:
	return gun.global_position + Vector2(gun.texture.get_width(), 0)


## Prawa krawędź lokomotywy (globalnie).
func front_x() -> float:
	return global_position.x + LOCO_TEX.get_width()


func recoil() -> void:
	var tw := create_tween()
	tw.tween_property(gun, "position:x", GUN_MOUNT.x - 4, 0.05)
	tw.tween_property(gun, "position:x", GUN_MOUNT.x, 0.15)


func hit_flash() -> void:
	modulate = Color(2.0, 0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.3)
	var tw2 := create_tween()
	tw2.tween_property(self, "position:x", position.x - 4, 0.05)
	tw2.tween_property(self, "position:x", position.x, 0.12)
