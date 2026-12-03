extends Node2D
## Przewijane tło z paralaksą. "speed" = prędkość pociągu (px/s), 0 = pociąg stoi.
## Obiekt "landmark" (budynek przystanku) jedzie razem z ziemią.

const VIEW_W := 640.0

@export var speed := 110.0

var landmark: Sprite2D = null
var _layers: Array[Dictionary] = []
var _landmark_layer: Node2D


func _ready() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color("2a2140"))
	grad.set_color(1, Color("d08a5a"))
	grad.add_point(0.65, Color("7a4a5a"))
	var sky_tex := GradientTexture2D.new()
	sky_tex.gradient = grad
	sky_tex.width = 4
	sky_tex.height = 64
	sky_tex.fill_from = Vector2(0, 0)
	sky_tex.fill_to = Vector2(0, 1)
	var sky := Sprite2D.new()
	sky.texture = sky_tex
	sky.centered = false
	sky.scale = Vector2(VIEW_W / 4.0, 290.0 / 64.0)
	add_child(sky)

	var r: float = GameState.RAIL_Y
	_add_layer("res://assets/sprites/bg_mountains.png", r - 110.0, 0.15)
	_add_layer("res://assets/sprites/bg_ruins.png", r - 62.0, 0.4)
	_add_layer("res://assets/sprites/tile_ground.png", r - 4.0, 1.0)
	_landmark_layer = Node2D.new()
	add_child(_landmark_layer)
	_add_layer("res://assets/sprites/tile_rails.png", r - 2.0, 1.0)


func _add_layer(path: String, top_y: float, factor: float) -> void:
	var tex: Texture2D = load(path)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(0, top_y)
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, VIEW_W + tex.get_width(), tex.get_height())
	add_child(s)
	_layers.append({"sprite": s, "factor": factor, "w": float(tex.get_width()), "offset": 0.0})


## Stawia budynek przystanku (lewa krawędź na x), stojący na ziemi za torami.
func place_landmark(tex_path: String, x: float) -> Sprite2D:
	if landmark:
		landmark.queue_free()
	var tex: Texture2D = load(tex_path)
	landmark = Sprite2D.new()
	landmark.texture = tex
	landmark.centered = false
	landmark.position = Vector2(x, GameState.RAIL_Y + 1.0 - tex.get_height())
	_landmark_layer.add_child(landmark)
	return landmark


func _process(delta: float) -> void:
	var dx := speed * delta
	for l in _layers:
		l["offset"] = fposmod(l["offset"] + dx * l["factor"], l["w"])
		var s: Sprite2D = l["sprite"]
		var rr := s.region_rect
		rr.position.x = roundf(l["offset"])
		s.region_rect = rr
	if landmark:
		landmark.position.x -= dx
		if landmark.position.x < -landmark.texture.get_width() - 20.0:
			landmark.queue_free()
			landmark = null
