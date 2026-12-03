extends Node
## Globalny stan rozgrywki (autoload "GameState"): pociąg, ludzie, promieniowanie, mapa aktów,
## skrzynia, ulepszenia, radio i przejścia między scenami.
##
## Trasa: Nowy Jork -> (akt 1) Chicago -> (akt 2) Denver -> (akt 3) Reno -> Eureka.
## Każdy akt to CHOICES_PER_ACT rozjazdów (po 3 odnogi, losowane według zasad), a na końcu
## duże miasto z bossem. Przegrana = HP pociągu 0 (wszyscy giną) i gra od nowa.

const RAIL_Y := 290.0          # wysokość szyny na ekranie (640x360)
const TRAIN_X := 206.0         # gdzie stoi lokomotywa (lewy dół)
const TRAIN_SPEED := 110.0     # prędkość przewijania tła (px/s)
const CHOICES_PER_ACT := 10    # rozjazdy w jednym akcie (potem boss)
const FORK_WAYS := 3           # ile odnóg ma rozjazd
const START_HP := 40
const START_SCRAP := 30
const REPAIR_COST := 10
const REPAIR_AMOUNT := 10
const SEATS_PER_WAGON := 5     # tyle okien ma wagon pasażerski
const MAX_WAGONS := 3
const CRATE_SLOTS := 30
const PASSENGER_HP := 10

## Promieniowanie (licznik w powietrzu): progi i wpływ.
const RAD_MEDIUM := 15
const RAD_HIGH := 30
const RAD_PER_FORK := 1
const RAD_CITY := 2            # dodatkowo za radioaktywne miasto / bazę
const RAD_BOSS := 3
const RAD_SETTLEMENT := -5
const RAD_SICK_DMG := 2        # przy wysokim: co 2 etapy tyle HP traci pasażer bez stroju

const START_CITY := "Nowy Jork"
const GOAL_CITY := "Eureka"
const ACTS := [
	{"city": "Chicago", "boss": "Rzeźnik z Chicago", "boss_hp": 80, "tint": Color(1.0, 0.85, 0.85)},
	{"city": "Denver", "boss": "Olbrzym z Gór Skalistych", "boss_hp": 120, "tint": Color(0.85, 0.9, 1.1)},
	{"city": "Reno", "boss": "Król Kasyna", "boss_hp": 165, "tint": Color(1.1, 0.95, 0.6)},
]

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

## Przedmioty w skrzyni. Działka trafiają do skrzyni jako {"kind": "gun", "id": ...}.
const ITEMS := {
	"suit": {"name": "Strój przeciwradiacyjny", "desc": "Przeciągnij na pasażera: chroni przed promieniowaniem.",
		"texture": "res://assets/sprites/item_suit.png", "price": 0},
	"medkit": {"name": "Apteczka", "desc": "Przeciągnij na pasażera: +5 HP.", "heal": 5,
		"texture": "res://assets/sprites/item_medkit.png", "price": 8},
	"repair": {"name": "Zestaw naprawczy", "desc": "Przeciągnij na pociąg: +10 HP pociągu.", "repair": 10,
		"texture": "res://assets/sprites/item_repair.png", "price": 12},
}

const PLACES := {
	"workshop": {"name": "Warsztat", "desc": "Działka, apteczki, naprawy.",
		"icon": "res://assets/sprites/icon_workshop.png", "landmark": "res://assets/sprites/place_workshop.png",
		"scene": "res://scenes/workshop.tscn"},
	"city": {"name": "Radioaktywne miasto", "desc": "Ghule! Walka i skażenie.",
		"icon": "res://assets/sprites/icon_city.png", "landmark": "res://assets/sprites/place_city.png",
		"scene": "res://scenes/combat.tscn"},
	"station": {"name": "Stacja", "desc": "Ktoś czeka na peronie.",
		"icon": "res://assets/sprites/icon_station.png", "landmark": "res://assets/sprites/place_station.png",
		"scene": "res://scenes/station.tscn"},
	"settlement": {"name": "Bezpieczne osiedle", "desc": "Odpoczynek i czyste powietrze.",
		"icon": "res://assets/sprites/icon_settlement.png", "landmark": "res://assets/sprites/place_settlement.png",
		"scene": "res://scenes/settlement.tscn"},
	"base": {"name": "Stara baza wojskowa", "desc": "Ghule w mundurach. 2 stroje.",
		"icon": "res://assets/sprites/icon_base.png", "landmark": "res://assets/sprites/place_base.png",
		"scene": "res://scenes/combat.tscn"},
	"siding": {"name": "Bocznica", "desc": "Porzucony wagon do podpięcia.",
		"icon": "res://assets/sprites/icon_siding.png", "landmark": "res://assets/sprites/place_siding.png",
		"scene": "res://scenes/siding.tscn"},
	"boss": {"name": "Wielkie miasto", "desc": "Zmutowany potwór.",
		"icon": "res://assets/sprites/icon_boss.png", "landmark": "res://assets/sprites/place_boss.png",
		"scene": "res://scenes/combat.tscn"},
}

const WAGON_TYPES := {
	"passenger": {"name": "Wagon pasażerski", "desc": "+5 miejsc dla ludzi, 1 miejsce na działko.",
		"texture": "res://assets/sprites/car_passenger.png"},
	"combat": {"name": "Wagon bojowy", "desc": "+2 miejsca na działka.",
		"texture": "res://assets/sprites/car_combat.png"},
	"armored": {"name": "Wagon pancerny", "desc": "+10 maks. HP, ghule częściej biją w niego.",
		"texture": "res://assets/sprites/car_armored.png"},
}
const ARMORED_HP := 10

## Ulepszenia po bossie (każde raz).
const UPGRADES := {
	"armor": {"name": "Pancerne blachy", "desc": "+15 maks. HP pociągu."},
	"mount": {"name": "Dodatkowe miejsce na działko", "desc": "Drugie miejsce na dachu pierwszego wagonu."},
	"boiler": {"name": "Lepszy kocioł", "desc": "+1 obrażeń każdego działka."},
	"filters": {"name": "Filtry powietrza", "desc": "Promieniowanie rośnie o połowę wolniej."},
	"ram": {"name": "Taran", "desc": "Na początku walki pierwszy ghul dostaje 8 obrażeń."},
	"windows": {"name": "Wzmocnione okna", "desc": "Skoczki zadają ludziom 1 obrażenie mniej."},
}
const ARMOR_HP := 15
const RAM_DAMAGE := 8

## Rola pasażera (stała). Wartości liczbowe słabną o 1 przy średnim promieniowaniu (bez stroju).
const ROLES := {
	"shooter": {"name": "Strzelec", "desc": "strzela z okna (4 obr.)", "damage": 4},
	"mechanic": {"name": "Mechanik", "desc": "łata pociąg (+2 HP na rundę)", "heal": 2},
	"stoker": {"name": "Palacz", "desc": "dokłada do pieca (+1 obr. dla każdego działka)", "gun_bonus": 1},
	"guard": {"name": "Ochroniarz", "desc": "bije Skoczki na wagonie (5 obr.)", "guard": 5},
	"medic": {"name": "Lekarz", "desc": "leczy najbardziej rannego pasażera (+2 HP na rundę)", "medic": 2},
	"scrapper": {"name": "Złomiarz", "desc": "po wygranej walce +3 złomu", "scrap": 3},
	"scout": {"name": "Zwiadowca", "desc": "na rozjeździe zdradza, co czeka na odnogach"},
	"arsonist": {"name": "Podpalacz", "desc": "co 2 rundy Mołotow: 3 obr. wszystkim ghulom", "fire": 3},
	"radiologist": {"name": "Radiolog", "desc": "co 5 rozjazdów zbija promieniowanie o 2", "rad_cut": 2},
}

const PASSENGER_NAMES := ["Zenek", "Halina", "Bronek", "Wiesia", "Mietek", "Jadzia", "Stefan", "Krysia", "Gienek",
	"Zocha", "Waldek", "Grażyna", "Heniek", "Bożena", "Rysiek", "Danuta"]
const PASSENGER_NOTES := [
	"Milczy i gapi się w okno.",
	"Twierdzi, że zna skrót przez pustkowia.",
	"Ma przy sobie licznik Geigera.",
	"Kaszle podejrzanie na zielono.",
	"Obiecuje, że się przyda.",
	"Podobno kiedyś był maszynistą.",
	"Też słyszał w radiu o Eurece.",
	"Nosi zdjęcie rodziny z Nowego Jorku.",
]

## Ghule: bazowe HP (rośnie z postępem) i zestaw zamiarów.
const GHOULS := {
	"normal": {"name": "Ghul", "hp": 20, "tex": "res://assets/sprites/ghoul.png"},
	"runner": {"name": "Biegacz", "hp": 12, "tex": "res://assets/sprites/ghoul_runner.png"},
	"spitter": {"name": "Pluj", "hp": 16, "tex": "res://assets/sprites/ghoul_spitter.png"},
	"fat": {"name": "Gruby", "hp": 32, "tex": "res://assets/sprites/ghoul_fat.png"},
	"jumper": {"name": "Skoczek", "hp": 14, "tex": "res://assets/sprites/ghoul_jumper.png"},
	"soldier": {"name": "Ghul-żołnierz", "hp": 22, "tex": "res://assets/sprites/ghoul_soldier.png"},
	"boss": {"name": "Boss", "hp": 80, "tex": "res://assets/sprites/ghoul_boss.png"},
}

## Radio: komunikaty na starcie i po każdym bossie.
const RADIO := [
	"...tu Eureka, Kalifornia... powtarzam: powietrze czyste, licznik milczy... każdy, kto słyszy, "
		+ "niech jedzie na zachód... tory przez Chicago, Denver i Reno wciąż stoją...",
	"...Eureka do wszystkich... w Chicago coś zjada pociągi... jeśli przejechaliście, Denver jest "
		+ "następne, góry trzymają opad... uważajcie na Skoczki, łażą po dachach...",
	"...tu Eureka... sygnał słabnie... za Denver pustynia, kasyna Reno pełne Grubych, "
		+ "wybuchają jak beczki... jeszcze tylko jedno miasto...",
	"...Eureka... widzimy dym na wschodzie... to wy? Otwieramy bramę! Jedźcie prosto do portu...",
]

# ---------- stan ----------
var max_hp := START_HP
var hp := START_HP
var scrap := START_SCRAP
var guns: Array[String] = []    # działka na miejscach z gun_mounts() ("" = puste miejsce)
var passengers: Array[Dictionary] = []
var wagons: Array[String] = []  # za lokomotywą, od najbliższego
var crate: Array[Dictionary] = []
var upgrades: Array[String] = []
var radiation := 0.0
var act := 0                    # 0..2, 3 = dojazd do Eureki
var act_step := 0               # ile rozjazdów w tym akcie już za nami
var choices_made := 0
var visited_in_act: Array[String] = []
var fork_options: Array[Dictionary] = []  # odnogi najbliższego rozjazdu (losowane raz)
var current := {}               # bieżący przystanek {"type", ...}
var ghouls_killed := 0
var taken_total := 0            # ilu ludzi w sumie zabraliśmy
var lost: Array[String] = []    # imiona tych, którzy zginęli
var news: Array[String] = []    # wiadomości do pokazania w podróży
var radio_queue: Array[String] = []
var result := ""                # "victory" / "defeat"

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
	passengers.clear()
	wagons.assign(["passenger"])
	crate.clear()
	upgrades.clear()
	guns.clear()
	sync_guns()
	guns[0] = "basic"
	radiation = 0.0
	act = 0
	act_step = 0
	choices_made = 0
	visited_in_act.clear()
	fork_options.clear()
	current = {}
	ghouls_killed = 0
	taken_total = 0
	lost.clear()
	news.clear()
	radio_queue.assign([RADIO[0]])
	result = ""


# ---------- akty i mapa ----------

func act_city() -> String:
	return ACTS[mini(act, ACTS.size() - 1)]["city"]


func boss_due() -> bool:
	return act < ACTS.size() and act_step >= CHOICES_PER_ACT


func journey_finished() -> bool:
	return act >= ACTS.size()


## Odnogi najbliższego rozjazdu: losowane raz i pamiętane (np. po spacerze po pociągu).
func next_options() -> Array[Dictionary]:
	if fork_options.is_empty():
		fork_options = _roll_fork()
	return fork_options


func _roll_fork() -> Array[Dictionary]:
	var late := act_step >= 6
	var weights := {"city": 4 if late else 3, "workshop": 2, "station": 2, "settlement": 1}
	if not visited_in_act.has("base"):
		weights["base"] = 1
	if not visited_in_act.has("siding"):
		weights["siding"] = 1
	if choices_made == 0: # pierwszy rozjazd bez walki: trzeba się najpierw rozejrzeć
		weights.erase("city")
		weights.erase("base")
	var types: Array[String] = []
	for k in FORK_WAYS:
		var pool := weights.duplicate()
		for t in types:
			pool.erase(t)
		if pool.is_empty():
			pool = weights.duplicate()
		types.append(_weighted(pool))
	# w każdym akcie musi dać się odpocząć: osiedle wymuszone pod koniec aktu
	if act_step >= 7 and not visited_in_act.has("settlement") and not types.has("settlement"):
		types[randi() % types.size()] = "settlement"
	var out: Array[Dictionary] = []
	for t in types:
		out.append(make_place(t))
	return out


func _weighted(pool: Dictionary) -> String:
	var total := 0
	for k in pool:
		total += int(pool[k])
	var r := randi() % total
	for k in pool:
		r -= int(pool[k])
		if r < 0:
			return k
	return pool.keys()[0]


## Przystanek z zawartością ustaloną z góry (żeby zwiadowca mógł ją zdradzić).
func make_place(type: String) -> Dictionary:
	var p := {"type": type}
	match type:
		"city":
			p["enemies"] = _city_enemies()
		"base":
			p["enemies"] = ["soldier", "soldier"] + (["soldier"] if act >= 1 else [])
		"boss":
			p["enemies"] = ["boss", _random_kind(), _random_kind()]
		"workshop":
			var pool: Array = GUNS.keys().filter(func(k): return k != "basic")
			pool.shuffle()
			p["stock"] = pool.slice(0, 2)
		"station":
			p["passenger"] = make_passenger()
	return p


func _kinds_for_act() -> Array:
	var kinds := ["normal", "runner"]
	if act >= 1:
		kinds += ["spitter", "jumper"]
	if act >= 2:
		kinds += ["fat"]
	return kinds


func _random_kind() -> String:
	return _kinds_for_act().pick_random()


func _city_enemies() -> Array:
	var n := 1 if act == 0 and act_step < 3 else 2
	if act >= 1 and act_step >= 5:
		n = 3
	var out := []
	for i in n:
		out.append(_random_kind())
	# nowy rodzaj danego aktu pojawia się na pewno
	if act >= 1 and n >= 2 and not out.has("jumper") and not out.has("spitter"):
		out[n - 1] = ["jumper", "spitter"][act_step % 2]
	if act >= 2 and n >= 3 and not out.has("fat"):
		out[0] = "fat"
	return out


## HP ghula danego rodzaju przy obecnym postępie.
func ghoul_hp(kind: String) -> int:
	if kind == "boss":
		return int(ACTS[mini(act, ACTS.size() - 1)]["boss_hp"])
	return int(round(GHOULS[kind]["hp"] * (1.0 + 0.035 * choices_made)))


func place_info(p: Dictionary) -> Dictionary:
	return PLACES[p["type"]]


## Krótki opis zawartości odnogi (pokazywany, gdy w pociągu jest zwiadowca).
func scout_text(p: Dictionary) -> String:
	match p["type"]:
		"city", "base", "boss":
			var names: Array[String] = []
			for k in p["enemies"]:
				names.append(GHOULS[k]["name"])
			return "Ghule: " + ", ".join(names)
		"workshop":
			return "Działka: %s, %s" % [GUNS[p["stock"][0]]["name"], GUNS[p["stock"][1]]["name"]]
		"station":
			var who: Dictionary = p["passenger"]
			return "%s (%s)" % [who["name"], ROLES[who["role"]]["name"]]
	return ""


## Wjazd na wybraną odnogę (albo do miasta bossa).
func travel_to(p: Dictionary) -> void:
	current = p
	fork_options.clear()
	choices_made += 1
	act_step += 1
	visited_in_act.append(p["type"])
	add_radiation(RAD_PER_FORK + (RAD_CITY if p["type"] in ["city", "base"] else 0)
		+ (RAD_BOSS if p["type"] == "boss" else 0))
	# radiolog co 5 rozjazdów zbija promieniowanie
	if choices_made % 5 == 0:
		for ps in passengers:
			if ps["role"] == "radiologist":
				radiation = maxf(0.0, radiation - ROLES["radiologist"]["rad_cut"])
				news.append("%s mierzy powietrze i uszczelnia wagon: -%d promieniowania." % [
					ps["name"], ROLES["radiologist"]["rad_cut"]])
	# choroba popromienna przy wysokim promieniowaniu, co 2 etapy
	if rad_level() >= 2 and choices_made % 2 == 0:
		for ps in passengers.duplicate():
			if not ps["suit"]:
				hurt_passenger(ps, RAD_SICK_DMG, "choroby popromiennej")


func boss_place() -> Dictionary:
	return make_place("boss")


## Po pokonaniu bossa: następny akt (albo finał w Eurece).
func next_act() -> void:
	act += 1
	act_step = 0
	visited_in_act.clear()
	fork_options.clear()
	if act < RADIO.size():
		radio_queue.append(RADIO[act])


# ---------- promieniowanie ----------

func add_radiation(n: float) -> void:
	radiation = maxf(0.0, radiation + n * (0.5 if has_upgrade("filters") and n > 0 else 1.0))


func rad_level() -> int:
	if radiation >= RAD_HIGH:
		return 2
	if radiation >= RAD_MEDIUM:
		return 1
	return 0


func rad_text() -> String:
	return ["niskie", "średnie - ludzie słabną", "wysokie - choroba!"][rad_level()]


func rad_color() -> Color:
	return [Color("8fe06a"), Color("f0c75e"), Color("ff5a5a")][rad_level()]


## Czy pasażer jest osłabiony przez promieniowanie.
func weak(p: Dictionary) -> bool:
	return rad_level() >= 1 and not p["suit"]


## Wartość roli pasażera z uwzględnieniem osłabienia.
func role_value(p: Dictionary, key: String) -> int:
	var v := int(ROLES[p["role"]].get(key, 0))
	if v > 0 and key != "gun_bonus" and weak(p):
		v = maxi(0, v - 1)
	return v


# ---------- pociąg ----------

func has_upgrade(id: String) -> bool:
	return upgrades.has(id)


func add_upgrade(id: String) -> void:
	var old := mount_keys()
	upgrades.append(id)
	recalc_max_hp()
	sync_guns(old)


func recalc_max_hp() -> void:
	var m := START_HP + ARMORED_HP * wagons.count("armored") + (ARMOR_HP if has_upgrade("armor") else 0)
	if m > max_hp:
		hp += m - max_hp
	max_hp = m
	hp = mini(hp, max_hp)


## Miejsca na działka: [nr wagonu (-1 = lokomotywa), punkt montażu w sprite'cie].
func gun_mounts() -> Array:
	var out := [[-1, Vector2(106, 14)], [-1, Vector2(10, 5)]]
	for k in wagons.size():
		match wagons[k]:
			"passenger":
				out.append([k, Vector2(46, 3)])
				if k == 0 and has_upgrade("mount"):
					out.append([k, Vector2(88, 3)])
			"combat":
				out.append([k, Vector2(8, 18)])
				out.append([k, Vector2(88, 18)])
	return out


static func _mount_key(m: Array) -> String:
	return "%d:%d,%d" % [m[0], m[1].x, m[1].y]


## Dopasowuje działka do miejsc po zmianie składu; działka bez miejsca trafiają do skrzyni.
## old_keys = klucze miejsc sprzed zmiany (w kolejności starej tablicy guns).
func sync_guns(old_keys: Array = []) -> void:
	var by_key := {}
	if old_keys.is_empty():
		old_keys = _keys_of(gun_mounts().slice(0, guns.size()))
	for i in mini(old_keys.size(), guns.size()):
		by_key[old_keys[i]] = guns[i]
	var mounts := gun_mounts()
	var new_guns: Array[String] = []
	for m in mounts:
		var k := _mount_key(m)
		new_guns.append(by_key.get(k, ""))
		by_key.erase(k)
	for k in by_key:
		if by_key[k] != "":
			add_to_crate({"kind": "gun", "id": by_key[k]})
	guns = new_guns


func _keys_of(mounts: Array) -> Array:
	return mounts.map(func(m): return _mount_key(m))


func mount_keys() -> Array:
	return _keys_of(gun_mounts())


func gun_count() -> int:
	return guns.filter(func(g): return g != "").size()


## Montuje działko w pierwszym wolnym miejscu, a jak nie ma miejsca - do skrzyni.
## Zwraca "mounted", "crate" albo "" (brak miejsca nigdzie).
func install_gun(id: String) -> String:
	var slot := guns.find("")
	if slot >= 0:
		guns[slot] = id
		return "mounted"
	if add_to_crate({"kind": "gun", "id": id}):
		return "crate"
	return ""


func gun_power(id: String) -> int:
	return int(GUNS[id]["damage"]) * int(GUNS[id]["shots"])


## Premia do obrażeń działek: palacze + lepszy kocioł.
func gun_bonus() -> int:
	var b := 1 if has_upgrade("boiler") else 0
	for p in passengers:
		b += role_value(p, "gun_bonus")
	return b


func seats() -> int:
	return SEATS_PER_WAGON * wagons.count("passenger")


func wagon_full() -> bool:
	return passengers.size() >= seats()


## Podpina nowy wagon albo zamienia wagon nr index (index = -1 -> doczep na końcu).
func set_wagon(type: String, index := -1) -> void:
	var old := mount_keys()
	if index < 0:
		wagons.append(type)
	else:
		wagons[index] = type
	sync_guns(old)
	recalc_max_hp()


func has_role(role: String) -> bool:
	return passengers.any(func(p): return p["role"] == role)


# ---------- ludzie ----------

func make_passenger() -> Dictionary:
	var used: Array = passengers.map(func(q): return q["name"]) + lost
	if not current.is_empty() and current.has("passenger"):
		used.append(current["passenger"]["name"])
	for o in fork_options:
		if o.has("passenger"):
			used.append(o["passenger"]["name"])
	var free: Array = PASSENGER_NAMES.filter(func(n): return not used.has(n))
	return {
		"name": (free if not free.is_empty() else PASSENGER_NAMES).pick_random(),
		"note": PASSENGER_NOTES.pick_random(),
		"look": randi_range(1, 3),
		"role": ROLES.keys().pick_random(),
		"hp": PASSENGER_HP,
		"max_hp": PASSENGER_HP,
		"suit": false,
	}


func add_passenger(p: Dictionary) -> void:
	passengers.append(p)
	taken_total += 1


## Rani pasażera; przy 0 HP umiera (strój wraca do skrzyni). Zwraca true, jeśli zginął.
func hurt_passenger(p: Dictionary, amount: int, cause: String) -> bool:
	p["hp"] = maxi(0, int(p["hp"]) - amount)
	if p["hp"] > 0:
		return false
	passengers.erase(p)
	lost.append(p["name"])
	if p["suit"]:
		add_to_crate({"kind": "suit"})
	news.append("%s nie żyje (z powodu %s)." % [p["name"], cause])
	return true


func heal_passenger(p: Dictionary, amount: int) -> int:
	var before := int(p["hp"])
	p["hp"] = mini(int(p["max_hp"]), before + amount)
	return int(p["hp"]) - before


# ---------- skrzynia ----------

func add_to_crate(item: Dictionary) -> bool:
	if crate.size() >= CRATE_SLOTS:
		return false
	crate.append(item)
	return true


func item_name(item: Dictionary) -> String:
	if item["kind"] == "gun":
		return GUNS[item["id"]]["name"]
	return ITEMS[item["kind"]]["name"]


func item_texture(item: Dictionary) -> Texture2D:
	if item["kind"] == "gun":
		return load(GUNS[item["id"]]["texture"])
	return load(ITEMS[item["kind"]]["texture"])


func item_desc(item: Dictionary) -> String:
	if item["kind"] == "gun":
		var g: Dictionary = GUNS[item["id"]]
		var dmg := "%d" % g["damage"] if int(g["shots"]) == 1 else "%d x %d" % [g["damage"], g["shots"]]
		return "%s (%s obr.) - przeciągnij na miejsce na działko." % [g["name"], dmg]
	return "%s: %s" % [ITEMS[item["kind"]]["name"], ITEMS[item["kind"]]["desc"]]


# ---------- HUD ----------

func hud_text() -> String:
	var where := "%s: rozjazd %d/%d" % [act_city(), mini(act_step + 1, CHOICES_PER_ACT), CHOICES_PER_ACT]
	if journey_finished():
		where = "Droga do Eureki"
	elif boss_due():
		where = "Wjazd do: %s" % act_city()
	return "HP %d/%d   Złom: %d   Działka: %d/%d   Ludzie: %d/%d\n%s" % [
		hp, max_hp, scrap, gun_count(), guns.size(), passengers.size(), seats(), where]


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
