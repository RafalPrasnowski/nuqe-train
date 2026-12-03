extends Node2D
## Wspólna baza dla przystanków (warsztat, miasto, stacja).
## Pociąg stoi, w tle budynek. Klasy pochodne nadpisują _landmark_path() i _setup().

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
	landscape.place_landmark(_landmark_path(), LANDMARK_X)
	hud = UI.hud(root)
	_setup()


func _landmark_path() -> String:
	return ""


func _setup() -> void:
	pass


func refresh_hud() -> void:
	hud.text = GameState.hud_text()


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
