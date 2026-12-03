extends "res://scripts/stop_scene.gd"
## Walka (radioaktywne miasto, baza wojskowa, boss aktu). Toczy się sama (autobattler), runda po rundzie:
##   1. salwa - strzelają wszystkie działka (każde w swój cel), potem pasażerowie robią swoje
##      (strzelec, mechanik, ochroniarz, lekarz, podpalacz),
##   2. ghule wykonują zapowiedziany zamiar (widać go nad głową).
## Gracz wybiera cel każdego działka, przeciągając myszką od działka do ghula (cel trzyma się,
## aż ghul padnie). Przycisk "Tempo" przyspiesza walkę.
##
## Rodzaje ghuli: zwykły, Biegacz (2 ciosy), Pluj (kwas z daleka), Gruby (wybucha przy śmierci),
## Skoczek (wskakuje na wagon i rani ludzi), żołnierz (baza), boss (koniec aktu).

const Train := preload("res://scripts/train.gd")
const BULLET_TEX := preload("res://assets/sprites/bullet.png")
const GHOUL_SCALE := 1.5       # ghule tej samej skali co pociąg
const FAT_BLAST := 8
const FAT_BLAST_RANGE := 110.0

const INTENTS := {
	"normal": [
		{"kind": "attack", "name": "Drapnięcie", "dmg": 5},
		{"kind": "attack", "name": "Ugryzienie", "dmg": 8},
		{"kind": "buff", "name": "Wrzask", "str": 2}],
	"soldier": [
		{"kind": "attack", "name": "Kolba", "dmg": 6},
		{"kind": "attack", "name": "Bagnet", "dmg": 9},
		{"kind": "buff", "name": "Musztra", "str": 2}],
	"runner": [
		{"kind": "attack", "name": "Dwa ciosy", "dmg": 3, "hits": 2},
		{"kind": "attack", "name": "Szarża", "dmg": 6}],
	"spitter": [
		{"kind": "spit", "name": "Kwas", "dmg": 4},
		{"kind": "spit", "name": "Kwas", "dmg": 4},
		{"kind": "buff", "name": "Bulgot", "str": 2}],
	"fat": [
		{"kind": "attack", "name": "Taran", "dmg": 9},
		{"kind": "buff", "name": "Sapanie", "str": 3}],
	"jumper": [
		{"kind": "jump", "name": "Skok na wagon!"},
		{"kind": "jump", "name": "Skok na wagon!"},
		{"kind": "attack", "name": "Drapnięcie", "dmg": 4}],
	"jumper_on_train": [
		{"kind": "maul", "name": "Rani ludzi", "dmg": 3}],
	"boss": [
		{"kind": "attack", "name": "Miażdżenie", "dmg": 12},
		{"kind": "attack", "name": "Podwójny cios", "dmg": 6, "hits": 2},
		{"kind": "buff", "name": "Ryk", "str": 3}],
}
const INTENT_COLORS := {"attack": Color("ff9a7a"), "spit": Color("b8ff4a"), "buff": Color("f0c75e"),
	"jump": Color("d0a0ff"), "maul": Color("ff5a5a")}


## Linie celowania: od działek do wybranych ghuli + linia przeciągania.
class TargetLayer extends Node2D:
	var combat: Node

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		combat.draw_targets(self)


## Każdy ghul: {"kind", "sprite", "x", "hp", "max", "str", "intent", "bar", "label", "dead", "on_train", "w"}
var ghouls: Array[Dictionary] = []
var round_no := 0
var targets := {}              # miejsce działka -> ghul
var _type := "city"
var _over := false
var _drag_slot := -1

var _train_bar: ProgressBar
var _turn_label: Label
var _speed_btn: Button
var _layer: TargetLayer
var _hint: Label


func _default_type() -> String:
	return "city"


func _setup() -> void:
	_type = GameState.current.get("type", "city")
	var enemies: Array = GameState.current.get("enemies", [])
	if enemies.is_empty():
		enemies = GameState.make_place(_type)["enemies"]
	_spawn_all(enemies)
	_build_ui()
	_layer = TargetLayer.new()
	_layer.combat = self
	add_child(_layer)

	# ghule wyłaniają się z ruin
	var tw := create_tween().set_parallel(true)
	for g in ghouls:
		g["sprite"].modulate.a = 0.0
		tw.tween_property(g["sprite"], "modulate:a", 1.0, 0.6)
	await tw.finished
	if _type == "boss":
		var a: Dictionary = GameState.ACTS[GameState.act]
		Audio.play("roar")
		_turn_label.text = "%s: %s!" % [a["city"], a["boss"]]
		await _wait(1.4)
	if GameState.has_upgrade("ram") and not ghouls.is_empty():
		Audio.play("cannon")
		UI.float_text(root, "Taran!", train.center_global() + Vector2(60, -30), Color("f0c75e"))
		_damage_ghoul(ghouls[0], GameState.RAM_DAMAGE)
		await _wait(0.5)
	for g in _alive():
		_roll_intent(g)
	await _wait(0.5)
	_battle()


## Rozstawia ghule między lokomotywą a prawą krawędzią (boss z tyłu, bliżsi rysowani z przodu).
func _spawn_all(enemies: Array) -> void:
	var list := enemies.duplicate()
	if list.has("boss"):
		list.erase("boss")
		list.append("boss")
	var widths: Array[float] = []
	var total := 0.0
	for k in list:
		var w: float = (load(GameState.GHOULS[k]["tex"]) as Texture2D).get_width() * GHOUL_SCALE
		widths.append(w)
		total += w
	var left := 436.0
	var right := 634.0
	var xs: Array[float] = []
	var tight := false
	if total + 8.0 * (list.size() - 1) <= right - left:
		var gap := (right - left - total) / float(list.size() + 1)
		var x := left + gap
		for w in widths:
			xs.append(roundf(x))
			x += w + gap
	else: # nie mieszczą się - zachodzą na siebie
		tight = true
		var step := (right - left - widths[-1]) / maxf(1.0, float(list.size() - 1))
		for i in list.size():
			xs.append(roundf(left + step * i))
	for i in range(list.size() - 1, -1, -1):
		_spawn_ghoul(list[i], xs[i], 26.0 if tight and i % 2 == 1 else 0.0)
	ghouls.reverse()


func _spawn_ghoul(kind: String, x: float, lift := 0.0) -> void:
	var tex: Texture2D = load(GameState.GHOULS[kind]["tex"])
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.scale = Vector2(GHOUL_SCALE, GHOUL_SCALE)
	s.position = Vector2(x, GameState.RAIL_Y + 2.0 - tex.get_height() * GHOUL_SCALE)
	if kind == "boss":
		s.modulate = GameState.ACTS[GameState.act]["tint"]
		s.set_meta("tint", s.modulate)
	add_child(s)
	var w := tex.get_width() * GHOUL_SCALE
	var hp := GameState.ghoul_hp(kind)
	var bar := UI.bar(90.0 if kind == "boss" else 56.0, Color("7fb43a"))
	root.add_child(bar)
	var label := UI.label("", 10, Color("ff9a7a"))
	label.custom_minimum_size = Vector2(110, 0)
	label.add_theme_constant_override("outline_size", 3)
	root.add_child(label)
	var g := {"kind": kind, "sprite": s, "x": x, "hp": hp, "max": hp, "str": 0, "intent": {},
		"bar": bar, "label": label, "dead": false, "on_train": false, "w": w, "lift": lift}
	ghouls.append(g)
	_place_ui(g)


## Pasek życia i zamiar nad ghulem.
func _place_ui(g: Dictionary) -> void:
	var s: Sprite2D = g["sprite"]
	var bar: ProgressBar = g["bar"]
	var top: float = s.position.y - float(g.get("lift", 0.0))
	bar.position = Vector2(s.position.x + g["w"] / 2.0 - bar.size.x / 2.0, top - 14)
	var l: Label = g["label"]
	l.position = Vector2(s.position.x + g["w"] / 2.0 - 55, top - 30)


func _build_ui() -> void:
	_train_bar = UI.bar(80, Color("c23b3b"))
	_train_bar.position = Vector2(train.position.x + 60, train.top_y() - 14)
	root.add_child(_train_bar)

	_turn_label = UI.label("", 13, Color("f0c75e"))
	_turn_label.add_theme_constant_override("outline_size", 4)
	UI.place_center(root, _turn_label, 44)

	_speed_btn = UI.button("Tempo x1", _toggle_speed, Vector2(74, 20))
	_speed_btn.add_theme_font_size_override("font_size", 10)
	_speed_btn.position = Vector2(640 - 78, 52)
	root.add_child(_speed_btn)

	_hint = UI.label("Przeciągnij myszką od działka do ghula, żeby wybrać mu cel", 9, Color("c9b38a"))
	_hint.add_theme_constant_override("outline_size", 3)
	UI.place_center(root, _hint, 4, true)
	_refresh()


func _toggle_speed() -> void:
	Engine.time_scale = 2.0 if Engine.time_scale < 1.5 else 1.0
	_speed_btn.text = "Tempo x%d" % int(Engine.time_scale)


func _intent_text(g: Dictionary) -> String:
	var it: Dictionary = g["intent"]
	var dmg := int(it.get("dmg", 0)) + int(g["str"])
	match it["kind"]:
		"attack":
			return "%s %s" % [it["name"], ("%dx %d" % [it["hits"], dmg]) if it.has("hits") else str(dmg)]
		"spit":
			return "%s %d" % [it["name"], dmg]
		"buff":
			return "%s +%d siły" % [it["name"], it["str"]]
		"jump":
			return it["name"]
		"maul":
			return "%s %d" % [it["name"], maxi(0, dmg - (1 if GameState.has_upgrade("windows") else 0))]
	return ""


func _refresh() -> void:
	UI.set_bar(_train_bar, GameState.hp, GameState.max_hp)
	for g in ghouls:
		UI.set_bar(g["bar"], g["hp"], g["max"])
		var l: Label = g["label"]
		if g["dead"] or g["intent"].is_empty():
			l.text = ""
		else:
			l.text = _intent_text(g)
			l.add_theme_color_override("font_color", INTENT_COLORS[g["intent"]["kind"]])
	refresh_hud()


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


# ---------- celowanie myszką ----------

func _unhandled_input(event: InputEvent) -> void:
	if _over:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var m := get_global_mouse_position()
		if event.pressed:
			for s in train.guns.size():
				if train.guns[s] != null and train.slot_rect_global(s).grow(4).has_point(m):
					_drag_slot = s
					Audio.play("click")
					return
		elif _drag_slot >= 0:
			var g := _ghoul_at(m)
			if not g.is_empty():
				targets[_drag_slot] = g
				Audio.play("block")
			_drag_slot = -1


func _ghoul_at(p: Vector2) -> Dictionary:
	for g in _alive():
		var s: Sprite2D = g["sprite"]
		if Rect2(s.position, s.texture.get_size() * GHOUL_SCALE).grow(4).has_point(p):
			return g
	return {}


func _ghoul_center(g: Dictionary) -> Vector2:
	var s: Sprite2D = g["sprite"]
	return s.position + s.texture.get_size() * GHOUL_SCALE * Vector2(0.45, 0.45)


## Rysuje linie celowania (wołane przez TargetLayer).
func draw_targets(c: CanvasItem) -> void:
	for s in targets:
		var g: Dictionary = targets[s]
		if g["dead"] or s >= train.guns.size() or train.guns[s] == null:
			continue
		var from: Vector2 = train.muzzle_global(s)
		var to := _ghoul_center(g)
		_dotted(c, from, to, Color(1, 0.4, 0.3, 0.55))
		c.draw_arc(to, 7, 0, TAU, 16, Color(1, 0.35, 0.3, 0.9), 1.0)
		c.draw_line(to - Vector2(10, 0), to + Vector2(10, 0), Color(1, 0.35, 0.3, 0.9), 1.0)
		c.draw_line(to - Vector2(0, 10), to + Vector2(0, 10), Color(1, 0.35, 0.3, 0.9), 1.0)
	if _drag_slot >= 0 and train.guns[_drag_slot] != null:
		var m := get_global_mouse_position()
		_dotted(c, train.muzzle_global(_drag_slot), m, Color(1, 1, 1, 0.9))
		var over := _ghoul_at(m)
		if not over.is_empty():
			c.draw_arc(_ghoul_center(over), 9, 0, TAU, 16, Color(1, 1, 1, 0.9), 1.0)


func _dotted(c: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	var d := a.distance_to(b)
	var dir := (b - a) / maxf(d, 0.001)
	var t := 0.0
	while t < d:
		c.draw_line(a + dir * t, a + dir * minf(t + 4.0, d), col, 1.0)
		t += 7.0


# ---------- przebieg walki ----------

func _battle() -> void:
	while not _over:
		round_no += 1
		await _train_volley()
		if _alive().is_empty():
			_win()
			return
		await _ghouls_turn()


## Cel działka: wybrany przez gracza, a jak go nie ma - domyślny.
func _target_for(slot: int) -> Dictionary:
	if targets.has(slot) and not targets[slot]["dead"]:
		return targets[slot]
	return _target()


## Cel domyślny: najpierw Skoczek na wagonie, potem najbliższy pociągu żywy ghul.
func _target() -> Dictionary:
	var best := {}
	for g in _alive():
		if g["on_train"]:
			return g
		if best.is_empty() or g["x"] < best["x"]:
			best = g
	return best


func _train_volley() -> void:
	_turn_label.text = "Runda %d - salwa pociągu" % round_no
	var bonus := GameState.gun_bonus()
	for slot in GameState.guns.size():
		var id: String = GameState.guns[slot]
		if id == "" or _alive().is_empty() or slot >= train.guns.size() or train.guns[slot] == null:
			continue
		var gun: Dictionary = GameState.GUNS[id]
		var proj: Texture2D = load(gun["projectile"])
		for k in int(gun["shots"]):
			var target := _target_for(slot)
			if target.is_empty():
				break
			train.recoil(slot)
			Audio.play("cannon" if id == "cannon" else "shoot")
			await _fire(proj, train.muzzle_global(slot), target)
			_damage_ghoul(target, int(gun["damage"]) + bonus)
			await _wait(0.1)
		await _wait(0.25)
	await _passengers_act()


## Pasażerowie wg ról. Osłabieni promieniowaniem robią o 1 mniej.
func _passengers_act() -> void:
	var people := GameState.passengers.duplicate()
	for p in people:
		var i := GameState.passengers.find(p)
		if i < 0 or _alive().is_empty():
			continue
		match p["role"]:
			"shooter":
				var target := _target()
				train.hop_rider(i)
				Audio.play("shoot", 1.35)
				await _fire(BULLET_TEX, train.window_global(i), target)
				_damage_ghoul(target, GameState.role_value(p, "damage"))
				await _wait(0.2)
			"mechanic":
				if GameState.hp < GameState.max_hp:
					train.hop_rider(i)
					_heal(GameState.role_value(p, "heal"))
					await _wait(0.2)
			"guard":
				for g in _alive():
					if g["on_train"]:
						train.hop_rider(i)
						Audio.play("hit", 0.8)
						UI.float_text(root, "%s go tłucze!" % p["name"], train.window_global(i) + Vector2(0, -20),
							Color("f0c75e"), 10)
						_damage_ghoul(g, GameState.role_value(p, "guard"))
						await _wait(0.25)
						break
			"medic":
				var worst := {}
				for q in GameState.passengers:
					if q["hp"] < q["max_hp"] and (worst.is_empty() or q["hp"] < worst["hp"]):
						worst = q
				if not worst.is_empty():
					train.hop_rider(i)
					var h := GameState.heal_passenger(worst, GameState.role_value(p, "medic"))
					Audio.play("repair", 1.3)
					var wi := GameState.passengers.find(worst)
					UI.float_text(root, "+%d %s" % [h, worst["name"]], train.window_global(wi) + Vector2(0, -16),
						Color("8fe06a"), 10)
					await _wait(0.2)
			"arsonist":
				if round_no % 2 == 0:
					train.hop_rider(i)
					var dmg := GameState.role_value(p, "fire")
					Audio.play("cannon", 1.4)
					UI.float_text(root, "Mołotow!", train.window_global(i) + Vector2(0, -20), Color("e0913a"))
					for g in _alive():
						_burn(g)
						_damage_ghoul(g, dmg)
					await _wait(0.35)


func _ghouls_turn() -> void:
	_turn_label.text = "Runda %d - atak ghuli" % round_no
	await _wait(0.35)
	for g in _alive():
		await _ghoul_act(g)
		if GameState.hp <= 0:
			_lose()
			return
		await _wait(0.2)
	for g in _alive():
		_roll_intent(g)
	await _wait(0.4)


# ---------- efekty ----------

func _heal(amount: int) -> void:
	var before := GameState.hp
	GameState.hp = mini(GameState.max_hp, GameState.hp + amount)
	Audio.play("repair")
	UI.float_text(root, "+%d HP" % (GameState.hp - before), train.center_global(), Color("8fe06a"))
	_refresh()


func _fire(tex: Texture2D, from: Vector2, target: Dictionary, color := Color.WHITE) -> void:
	var p := Sprite2D.new()
	p.texture = tex
	p.modulate = color
	add_child(p)
	p.global_position = from
	var tw := create_tween()
	tw.tween_property(p, "global_position", _ghoul_center(target), 0.18)
	await tw.finished
	p.queue_free()


func _burn(g: Dictionary) -> void:
	var s: Sprite2D = g["sprite"]
	s.modulate = Color(2.0, 1.2, 0.4)
	create_tween().tween_property(s, "modulate", s.get_meta("tint", Color.WHITE), 0.5)


func _damage_ghoul(g: Dictionary, amount: int) -> void:
	if g["dead"] or amount <= 0:
		return
	g["hp"] = maxi(0, int(g["hp"]) - amount)
	var s: Sprite2D = g["sprite"]
	Audio.play("hit")
	UI.float_text(root, "-%d" % amount, s.position + Vector2(g["w"] / 2.0, 0), Color("ffdd66"))
	s.modulate = Color(2.0, 0.6, 0.6)
	create_tween().tween_property(s, "modulate", s.get_meta("tint", Color.WHITE), 0.25)
	var tw := create_tween()
	tw.tween_property(s, "position:x", g["x"] + 5, 0.05)
	tw.tween_property(s, "position:x", g["x"], 0.1)
	if g["hp"] <= 0:
		_kill(g)
	_refresh()


func _kill(g: Dictionary) -> void:
	g["dead"] = true
	GameState.ghouls_killed += 1
	var s: Sprite2D = g["sprite"]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(s, "modulate", Color(0.4, 1.0, 0.4, 0.0), 0.7).set_delay(0.15)
	tw.tween_property(s, "position:y", s.position.y + 8, 0.7).set_delay(0.15)
	(g["bar"] as Control).hide()
	(g["label"] as Label).text = ""
	if g["kind"] == "fat":
		# Gruby wybucha i rani sąsiadów
		Audio.play("cannon", 0.7)
		UI.float_text(root, "BUM!", s.position + Vector2(g["w"] / 2.0, 20), Color("b8ff4a"), 18)
		for o in _alive():
			if absf(float(o["x"]) - float(g["x"])) <= FAT_BLAST_RANGE:
				_damage_ghoul(o, FAT_BLAST)


func _alive() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g in ghouls:
		if not g["dead"]:
			out.append(g)
	return out


# ---------- ghule ----------

func _roll_intent(g: Dictionary) -> void:
	var key: String = "jumper_on_train" if g["on_train"] else g["kind"]
	g["intent"] = INTENTS[key].pick_random()
	_refresh()


func _ghoul_act(g: Dictionary) -> void:
	var it: Dictionary = g["intent"]
	var s: Sprite2D = g["sprite"]
	var dmg: int = int(it.get("dmg", 0)) + int(g["str"])
	match it["kind"]:
		"attack":
			for h in int(it.get("hits", 1)):
				var tw := create_tween()
				tw.tween_property(s, "position:x", train.front_x() + 4, 0.18).set_trans(Tween.TRANS_QUAD)\
					.set_ease(Tween.EASE_IN)
				await tw.finished
				_hurt_train(dmg)
				var back := create_tween()
				back.tween_property(s, "position:x", g["x"], 0.25)
				await back.finished
		"spit":
			Audio.play("roar", 1.6)
			await _spit(g)
			_hurt_train(dmg)
		"buff":
			g["str"] = int(g["str"]) + int(it["str"])
			Audio.play("roar")
			UI.float_text(root, "Siła +%d!" % it["str"], s.position + Vector2(g["w"] / 2.0, 0), Color("ff9a7a"))
			var tw := create_tween()
			tw.tween_property(s, "scale", Vector2.ONE * GHOUL_SCALE * 1.1, 0.12)
			tw.tween_property(s, "scale", Vector2.ONE * GHOUL_SCALE, 0.2)
			await tw.finished
		"jump":
			await _jump_on_train(g)
		"maul":
			await _maul(g, dmg)
	g["intent"] = {}
	_refresh()


func _hurt_train(dmg: int) -> void:
	GameState.hp = maxi(0, GameState.hp - dmg)
	train.hit_flash()
	Audio.play("hurt")
	UI.float_text(root, "-%d" % dmg, train.center_global(), Color("ff5a5a"))
	_refresh()


## Pluj: zielony kwas leci łukiem w pociąg.
func _spit(g: Dictionary) -> void:
	var s: Sprite2D = g["sprite"]
	var p := Sprite2D.new()
	p.texture = BULLET_TEX
	p.modulate = Color("b8ff4a")
	p.scale = Vector2(1.6, 1.6)
	add_child(p)
	var from := s.position + Vector2(10, 30)
	var to: Vector2 = train.center_global()
	var tw := create_tween()
	tw.tween_method(func(t: float):
		p.position = from.lerp(to, t) + Vector2(0, -40.0 * sin(t * PI)), 0.0, 1.0, 0.4)
	await tw.finished
	p.queue_free()


## Skoczek ląduje na dachu pierwszego wagonu.
func _jump_on_train(g: Dictionary) -> void:
	var s: Sprite2D = g["sprite"]
	var roof: Vector2 = train.roof_global(0)
	var dest := Vector2(roof.x - g["w"] / 2.0 + randf_range(-30, 30), roof.y - s.texture.get_height() * GHOUL_SCALE + 6)
	var from := s.position
	Audio.play("roar", 1.3)
	(g["bar"] as Control).hide()
	(g["label"] as Label).text = ""
	var tw := create_tween()
	tw.tween_method(func(t: float):
		s.position = from.lerp(dest, t) + Vector2(0, -60.0 * sin(t * PI)), 0.0, 1.0, 0.45)
	await tw.finished
	s.position = dest
	g["x"] = dest.x
	g["on_train"] = true
	g["lift"] = 0.0
	_place_ui(g)
	(g["bar"] as Control).show()
	UI.float_text(root, "Skoczek na wagonie!", dest + Vector2(g["w"] / 2.0, -10), Color("d0a0ff"), 11)


## Skoczek na wagonie rani pasażera (albo pociąg, gdy nikogo nie ma lub trafi na pancerz).
func _maul(g: Dictionary, dmg: int) -> void:
	var s: Sprite2D = g["sprite"]
	var tw := create_tween()
	tw.tween_property(s, "position:y", s.position.y + 6, 0.1)
	tw.tween_property(s, "position:y", s.position.y, 0.15)
	await tw.finished
	var armored := GameState.wagons.has("armored") and randf() < 0.5
	if GameState.passengers.is_empty() or armored:
		if armored:
			UI.float_text(root, "Pancerz!", s.position + Vector2(g["w"] / 2.0, 0), Color("c3cad4"), 10)
		_hurt_train(dmg)
		return
	dmg = maxi(0, dmg - (1 if GameState.has_upgrade("windows") else 0))
	var p: Dictionary = GameState.passengers.pick_random()
	var i := GameState.passengers.find(p)
	var where: Vector2 = train.window_global(i)
	Audio.play("hurt", 1.3)
	train.hop_rider(i)
	UI.float_text(root, "%s -%d" % [p["name"], dmg], where + Vector2(0, -18), Color("ff5a5a"), 11)
	if GameState.hurt_passenger(p, dmg, "ran od Skoczka"):
		UI.float_text(root, "%s ginie!" % p["name"], where + Vector2(0, -34), Color("ff5a5a"), 13)
		Audio.play("lose")
		train.rebuild()
	_refresh()


# ---------- koniec walki ----------

func _end_battle() -> void:
	_over = true
	_drag_slot = -1
	targets.clear()
	Engine.time_scale = 1.0
	_speed_btn.hide()
	_hint.hide()
	_turn_label.text = ""


func _win() -> void:
	_end_battle()
	Audio.play("win")
	await _wait(0.6)
	var scrappers := 0
	for p in GameState.passengers:
		scrappers += GameState.role_value(p, "scrap")
	var lines: Array[String] = []
	var reward := 0
	match _type:
		"boss":
			reward = 40 + 10 * GameState.act
			GameState.hp = GameState.max_hp
			lines.append("Pociąg naprawiony do pełna.")
		"base":
			reward = randi_range(10, 15)
			var suits := 0
			for k in 2:
				if GameState.add_to_crate({"kind": "suit"}):
					suits += 1
			lines.append("W magazynie bazy: %d stroje przeciwradiacyjne (w skrzyni)." % suits)
		_:
			reward = randi_range(15, 25) + 6 * (ghouls.size() - 1)
			if randf() < 0.3:
				var kind: String = ["medkit", "repair"].pick_random()
				if GameState.add_to_crate({"kind": kind}):
					lines.append("Znalezisko: %s (w skrzyni)." % GameState.ITEMS[kind]["name"])
	reward += scrappers
	GameState.scrap += reward
	lines.push_front("Zbierasz %d złomu%s." % [reward, " (w tym %d od złomiarzy)" % scrappers if scrappers > 0 else ""])
	_refresh()

	var panel := PanelContainer.new()
	var box := UI.vbox(6)
	panel.add_child(box)
	var title := "Ghule pokonane!" if ghouls.size() > 1 else "Ghul pokonany!"
	if _type == "boss":
		title = "%s pokonany! %s wolne." % [GameState.ACTS[GameState.act]["boss"], GameState.ACTS[GameState.act]["city"]]
	box.add_child(UI.label(title, 16, Color("f0c75e")))
	for l in lines:
		box.add_child(UI.label(l, 11))
	var wrap := UI.place_center(root, panel, 60)
	if _type == "boss":
		_upgrade_choice(box, wrap)
	else:
		box.add_child(UI.button("Jedziemy dalej", func(): leave(), Vector2(140, 24)))


## Po bossie: wybór 1 z 3 ulepszeń pociągu.
func _upgrade_choice(box: VBoxContainer, wrap: Control) -> void:
	var pool: Array = GameState.UPGRADES.keys().filter(func(k): return not GameState.has_upgrade(k))
	pool.shuffle()
	if pool.is_empty():
		box.add_child(UI.button("Jedziemy dalej", _after_boss, Vector2(140, 24)))
		return
	box.add_child(UI.label("Wybierz ulepszenie pociągu:", 11, Color("8fe06a")))
	var row := UI.hbox(6)
	box.add_child(row)
	for id in pool.slice(0, 3):
		var u: Dictionary = GameState.UPGRADES[id]
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 44)
		b.add_theme_font_size_override("font_size", 9)
		b.text = "%s\n%s" % [u["name"], u["desc"]]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func():
			GameState.add_upgrade(id)
			train.rebuild()
			Audio.play("buy")
			wrap.queue_free()
			_after_boss())
		row.add_child(b)


func _after_boss() -> void:
	GameState.next_act()
	leave()


func _lose() -> void:
	_end_battle()
	GameState.result = "defeat"
	Audio.play("lose")
	var tw := create_tween()
	tw.tween_property(train, "modulate", Color(0.3, 0.3, 0.3), 0.8)
	var panel := PanelContainer.new()
	panel.add_child(UI.label("Pociąg rozbity... nikt nie przeżył.", 18, Color("ff5a5a")))
	UI.place_center(root, panel, 60)
	await _wait(2.0)
	GameState.change_scene(GameState.END_SCENE)
