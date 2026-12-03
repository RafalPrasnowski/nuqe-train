extends Node2D
## Przewijane tło z paralaksą. "speed" = prędkość pociągu (px/s), 0 = pociąg stoi.
## Obiekt "landmark" (budynek przystanku) i rekwizyty (add_prop) jadą razem z ziemią.
## Z forked_track = true tory rysuje Track (można na nich zrobić rozjazd - set_fork).

const Track := preload("res://scripts/track.gd")
const VIEW_W := 640.0
const GROUND_TOP := 26.0      # tyle pikseli ziemi widać nad szyną (miejsce na górną odnogę)

@export var speed := 110.0
@export var forked_track := false

var landmark: Sprite2D = null
var distance := 0.0           # ile pociąg przejechał (piksele świata)
var track_back: Node2D        # pień + górna i środkowa odnoga
var track_front: Node2D       # dolna odnoga
var _layers: Array[Dictionary] = []
var _landmark_layer: Node2D
var _front_layer: Node2D
var _props: Array[Node2D] = []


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
	_add_layer("res://assets/sprites/bg_mountains.png", r - GROUND_TOP - 106.0, 0.15)
	_add_layer("res://assets/sprites/bg_ruins.png", r - GROUND_TOP - 58.0, 0.4)
	var below := ColorRect.new() # ziemia pod teksturą (do dołu ekranu)
	below.color = Color(90 / 255.0, 70 / 255.0, 54 / 255.0)
	below.position = Vector2(0, r - GROUND_TOP + 70.0)
	below.size = Vector2(VIEW_W, 60.0)
	add_child(below)
	_add_layer("res://assets/sprites/tile_ground.png", r - GROUND_TOP, 1.0)
	if forked_track:
		track_back = _add_track(true, [0, 1])
	_landmark_layer = Node2D.new()
	add_child(_landmark_layer)
	if forked_track:
		track_front = _add_track(false, [2])
	else:
		_add_layer("res://assets/sprites/tile_rails.png", r - 2.0, 1.0)
	_front_layer = Node2D.new()
	add_child(_front_layer)


func _add_track(trunk: bool, branches: Array[int]) -> Node2D:
	var t := Track.new()
	t.land = self
	t.draw_trunk = trunk
	t.branches = branches
	add_child(t)
	return t


## Rozjazd w punkcie świata wx (od niego tory rozchodzą się na dwie odnogi).
func set_fork(wx: float) -> void:
	track_back.fork_x = wx
	track_front.fork_x = wx


## Przesunięcie toru w danym miejscu ekranu: branch = wybrana odnoga (-1 = pień).
func rail_offset(screen_x: float, branch: int) -> float:
	if not forked_track:
		return 0.0
	return Track.branch_offset(screen_x + distance, track_back.fork_x, branch)


## Rekwizyt jadący z ziemią (np. drogowskaz). front = rysowany przed torami.
func add_prop(node: Node2D, front := false) -> void:
	(_front_layer if front else _landmark_layer).add_child(node)
	_props.append(node)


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
func place_landmark(tex_path: String, x: float, dy := 0.0) -> Sprite2D:
	if landmark:
		landmark.queue_free()
	var tex: Texture2D = load(tex_path)
	landmark = Sprite2D.new()
	landmark.texture = tex
	landmark.centered = false
	landmark.position = Vector2(x, GameState.RAIL_Y + 1.0 + dy - tex.get_height())
	_landmark_layer.add_child(landmark)
	return landmark


func _process(delta: float) -> void:
	shift(speed * delta)


## Przesuwa świat o dx (jak jazda pociągu; ujemne = widok cofa się w lewo, np. za maszynistą).
func shift(dx: float) -> void:
	distance += dx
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
	for p in _props.duplicate():
		if not is_instance_valid(p):
			_props.erase(p)
			continue
		p.position.x -= dx
		if p.position.x < -120.0:
			_props.erase(p)
			p.queue_free()
