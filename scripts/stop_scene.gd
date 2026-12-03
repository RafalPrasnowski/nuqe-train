extends Node2D
## Wspólna baza dla przystanków (warsztat, miasto, stacja, osiedle, bocznica, baza, boss).
## Pociąg stoi, w tle budynek bieżącego przystanku (GameState.current). Klasy pochodne nadpisują _setup().

const UI := preload("res://scripts/ui.gd")
const LANDMARK_X := 430.0      # przed lokomotywą (pociąg zajmuje lewą część ekranu)

@onready var landscape: Node2D = $Landscape
@onready var train: Node2D = $Train
@onready var root: Control = $UI/Root

var hud: Label
var _leaving := false


func _ready() -> void:
	landscape.speed = 0.0
	train.moving = false
	var type: String = GameState.current.get("type", _default_type())
	var lm: Sprite2D = landscape.place_landmark(GameState.PLACES[type]["landmark"],
		LANDMARK_X - (40.0 if type == "boss" else 0.0))
	if type == "boss":
		lm.modulate = GameState.ACTS[mini(GameState.act, GameState.ACTS.size() - 1)]["tint"]
	hud = UI.hud(root)
	_setup()


## Typ przystanku, gdy scena jest uruchomiona bez podróży (np. w testach).
func _default_type() -> String:
	return "city"


func _setup() -> void:
	pass


func refresh_hud() -> void:
	UI.update_hud(hud)


## Pociąg rusza i odjeżdża z przystanku.
func leave() -> void:
	if _leaving:
		return
	_leaving = true
	train.moving = true
	Audio.play("whistle")
	create_tween().tween_property(landscape, "speed", GameState.TRAIN_SPEED, 1.5)
	await get_tree().create_timer(1.8).timeout
	GameState.change_scene(GameState.JOURNEY_SCENE)
