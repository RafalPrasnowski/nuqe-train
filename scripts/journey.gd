extends Node2D
## Jazda między przystankami: po chwili pojawia się rozjazd z dwiema odnogami.
## Wybór prowadzi do kolejnego węzła niewidzialnej mapy (GameState.MAP).

const UI := preload("res://scripts/ui.gd")
const STOP_X := 330.0          # gdzie zatrzymuje się budynek przystanku
const SPAWN_X := 700.0
const BRAKING := 70.0          # opóźnienie hamowania (px/s^2)
const TIME_TO_FORK := 2.5

@onready var _landscape: Node2D = $Landscape
@onready var _train: Node2D = $Train
@onready var _root: Control = $UI/Root

var _arriving := false
var _target_scene := ""


func _ready() -> void:
	UI.hud(_root)
	_train.moving = true
	if GameState.choices_made == 0:
		_landscape.speed = 0.0
		Audio.play("whistle")
		create_tween().tween_property(_landscape, "speed", GameState.TRAIN_SPEED, 1.5)
	else:
		_landscape.speed = GameState.TRAIN_SPEED

	if GameState.journey_finished():
		_finish()
	else:
		await get_tree().create_timer(TIME_TO_FORK).timeout
		_show_fork()


func _show_fork() -> void:
	Audio.play("fork")
	var panel := PanelContainer.new()
	var box := UI.vbox(8)
	panel.add_child(box)
	box.add_child(UI.label("Rozjazd! Którędy jedziemy?", 16, Color("f0c75e")))
	var row := UI.hbox(12)
	box.add_child(row)

	var options := GameState.next_options()
	var sides := ["<< Lewa odnoga", "Prawa odnoga >>"]
	var buttons: Array[Button] = []
	for i in options.size():
		var node_id: String = options[i]
		var place := GameState.place_of(node_id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 112)
		b.icon = load(place["icon"])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.text = "%s\n%s\n%s" % [sides[i % sides.size()], place["name"], place["desc"]]
		row.add_child(b)
		buttons.append(b)

	var wrapper := UI.place_center(_root, panel, 36)
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.3)

	for i in buttons.size():
		buttons[i].pressed.connect(func(): _choose(options[i], buttons, wrapper))


func _choose(node_id: String, buttons: Array[Button], wrapper: Control) -> void:
	for b in buttons:
		b.disabled = true
	var tw := create_tween()
	tw.tween_property(wrapper, "modulate:a", 0.0, 0.25)
	tw.tween_callback(wrapper.queue_free)

	var place := GameState.place_of(node_id)
	GameState.travel_to(node_id)
	_target_scene = place["scene"]
	_landscape.place_landmark(place["landmark"], SPAWN_X)
	_arriving = true


func _process(_delta: float) -> void:
	if not _arriving or _landscape.landmark == null:
		return
	var d: float = _landscape.landmark.position.x - STOP_X
	if d <= 0.0:
		_landscape.landmark.position.x = STOP_X
		_landscape.speed = 0.0
		_arriving = false
		_arrive()
		return
	# hamowanie tak, by stanąć dokładnie przy przystanku
	_landscape.speed = clampf(sqrt(2.0 * BRAKING * d), 12.0, GameState.TRAIN_SPEED)


func _arrive() -> void:
	_train.moving = false
	await get_tree().create_timer(0.4).timeout
	GameState.change_scene(_target_scene)


func _finish() -> void:
	await get_tree().create_timer(1.5).timeout
	var panel := PanelContainer.new()
	panel.add_child(UI.label("Koniec torów... dojechaliśmy!", 16, Color("f0c75e")))
	UI.place_center(_root, panel, 60)
	Audio.play("win")
	await get_tree().create_timer(2.5).timeout
	GameState.result = "victory"
	GameState.change_scene(GameState.END_SCENE)
