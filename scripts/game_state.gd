extends Node
## Globalny stan rozgrywki (autoload "GameState"): pociąg, mapa, przejścia między scenami.

const RAIL_Y := 290.0          # wysokość szyny na ekranie (640x360)
const TRAIN_X := 206.0         # gdzie stoi lokomotywa (lewy dół)
const TRAIN_SPEED := 110.0     # prędkość przewijania tła (px/s)
const TOTAL_CHOICES := 5       # ile rozjazdów ma trasa
const START_HP := 40
const START_SCRAP := 30
const REPAIR_COST := 10
const REPAIR_AMOUNT := 10
const WAGON_SEATS := 5         # tyle okien ma wagon pasażerski

const MENU_SCENE := "res://scenes/main_menu.tscn"
const JOURNEY_SCENE := "res://scenes/journey.tscn"
const END_SCENE := "res://scenes/end_screen.tscn"

const GUNS := {
	"basic": {"name": "Pukawka", "desc": "Słabe działko na start.", "damage": 5, "shots": 1, "price": 0,
		"texture": "res://assets/sprites/gun_basic.png", "projectile": "res://assets/sprites/bullet.png"},
	"long": {"name": "Długa Zośka", "desc": "Długa lufa, mocniejszy strzał.", "damage": 9, "shots": 1, "price": 15,
		"texture": "res://assets/sprites/gun_long.png", "projectile": "res://assets/sprites/bullet.png"},
	"rivet": {"name": "Nitownica", "desc": "Wbija dwa nity naraz.", "damage": 5, "shots": 2, "price": 20,
		"texture": "res://assets/sprites/gun_rivet.png", "projectile": "res://assets/sprites/bullet.png"},
	"gatling": {"name": "Siekacz", "desc": "Seria trzech pocisków.", "damage": 4, "shots": 3, "price": 25,
		"texture": "res://assets/sprites/gun_gatling.png", "projectile": "res://assets/sprites/bullet.png"},
	"cannon": {"name": "Kaliber 88", "desc": "Jeden potężny pocisk.", "damage": 14, "shots": 1, "price": 30,
		"texture": "res://assets/sprites/gun_cannon.png", "projectile": "res://assets/sprites/shell.png"},
}

const PLACES := {
	"workshop": {"name": "Warsztat", "desc": "Kupisz nowe działko.",
		"icon": "res://assets/sprites/icon_workshop.png", "landmark": "res://assets/sprites/place_workshop.png",
		"scene": "res://scenes/workshop.tscn"},
	"city": {"name": "Radioaktywne miasto", "desc": "Czai się tu ghul. Walka!",
		"icon": "res://assets/sprites/icon_city.png", "landmark": "res://assets/sprites/place_city.png",
		"scene": "res://scenes/combat.tscn"},
	"station": {"name": "Stacja", "desc": "Ktoś czeka na peronie.",
		"icon": "res://assets/sprites/icon_station.png", "landmark": "res://assets/sprites/place_station.png",
		"scene": "res://scenes/station.tscn"},
}

## Niewidzialna mapa: każdy węzeł to przystanek, "next" to dwie odnogi na najbliższym rozjeździe.
const MAP := {
	"start": {"type": "start", "next": ["a1", "a2"]},
	"a1": {"type": "workshop", "next": ["b1", "b2"]},
	"a2": {"type": "city", "next": ["b2", "b3"]},
	"b1": {"type": "city", "next": ["c1", "c2"]},
	"b2": {"type": "station", "next": ["c2", "c3"]},
	"b3": {"type": "workshop", "next": ["c3", "c1"]},
	"c1": {"type": "station", "next": ["d1", "d2"]},
	"c2": {"type": "city", "next": ["d2", "d3"]},
	"c3": {"type": "workshop", "next": ["d3", "d1"]},
	"d1": {"type": "city", "next": ["e1", "e2"]},
	"d2": {"type": "workshop", "next": ["e2", "e3"]},
	"d3": {"type": "station", "next": ["e3", "e1"]},
	"e1": {"type": "city", "next": []},
	"e2": {"type": "station", "next": []},
	"e3": {"type": "city", "next": []},
}

const GUN_SLOTS := 3           # tyle miejsc na działka ma pociąg

## Rola pasażera = co robi w każdej rundzie walki (po salwie działek).
const ROLES := {
	"shooter": {"name": "Strzelec", "desc": "strzela z okna (4 obr.)", "damage": 4},
	"mechanic": {"name": "Mechanik", "desc": "łata pociąg (+2 HP na rundę)", "heal": 2},
	"stoker": {"name": "Palacz", "desc": "dokłada do pieca (+1 obr. dla każdego działka)", "gun_bonus": 1},
}

const PASSENGER_NAMES := ["Zenek", "Halina", "Bronek", "Wiesia", "Mietek", "Jadzia", "Stefan", "Krysia", "Gienek", "Zocha"]
const PASSENGER_NOTES := [
	"Milczy i gapi się w okno.",
	"Twierdzi, że zna skrót przez pustkowia.",
	"Ma przy sobie licznik Geigera.",
	"Kaszle podejrzanie na zielono.",
	"Obiecuje, że się przyda.",
	"Podobno kiedyś był maszynistą.",
]

var max_hp := START_HP
var hp := START_HP
var scrap := START_SCRAP
var guns: Array[String] = []  # działka w miejscach 0..GUN_SLOTS-1 ("" = puste miejsce)
var passengers: Array[Dictionary] = []
var current_node := "start"
var choices_made := 0
var ghouls_killed := 0
var result := ""  # "victory" / "defeat"

var _fade: ColorRect
var _changing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.03, 0.05, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	new_game()


func new_game() -> void:
	max_hp = START_HP
	hp = START_HP
	scrap = START_SCRAP
	guns.assign(["basic", "", ""])
	passengers.clear()
	current_node = "start"
	choices_made = 0
	ghouls_killed = 0
	result = ""


# ---------- mapa ----------

func next_options() -> Array:
	return MAP[current_node]["next"]


func place_of(node_id: String) -> Dictionary:
	return PLACES[MAP[node_id]["type"]]


func travel_to(node_id: String) -> void:
	current_node = node_id
	choices_made += 1


func journey_finished() -> bool:
	return choices_made >= TOTAL_CHOICES or next_options().is_empty()


# ---------- pociąg ----------

func gun_count() -> int:
	return guns.filter(func(g): return g != "").size()


## Montuje działko w pierwszym wolnym miejscu; gdy wszystkie zajęte, zastępuje najsłabsze.
## Zwraca nazwę zdjętego działka albo "".
func install_gun(id: String) -> String:
	var slot := guns.find("")
	var removed := ""
	if slot < 0:
		slot = 0
		for i in guns.size():
			if gun_power(guns[i]) < gun_power(guns[slot]):
				slot = i
		removed = GUNS[guns[slot]]["name"]
	guns[slot] = id
	return removed


func gun_power(id: String) -> int:
	return int(GUNS[id]["damage"]) * int(GUNS[id]["shots"])


## Premia do obrażeń działek od palaczy.
func gun_bonus() -> int:
	var b := 0
	for p in passengers:
		b += int(ROLES[p["role"]].get("gun_bonus", 0))
	return b


func make_passenger() -> Dictionary:
	return {
		"name": PASSENGER_NAMES.pick_random(),
		"note": PASSENGER_NOTES.pick_random(),
		"look": randi_range(1, 3),
		"role": ROLES.keys().pick_random(),
	}


func wagon_full() -> bool:
	return passengers.size() >= WAGON_SEATS


func hud_text() -> String:
	return "HP %d/%d   Złom: %d   Działka: %d/%d   Pasażerowie: %d   Rozjazd %d/%d" % [
		hp, max_hp, scrap, gun_count(), GUN_SLOTS, passengers.size(), choices_made, TOTAL_CHOICES]


# ---------- przejścia ----------

func change_scene(path: String) -> void:
	if _changing:
		return
	_changing = true
	Engine.time_scale = 1.0
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.35)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_changing = false
