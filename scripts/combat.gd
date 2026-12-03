extends "res://scripts/stop_scene.gd"
## Radioaktywne miasto: walka toczy się sama (autobattler), runda po rundzie:
##   1. salwa - strzelają po kolei wszystkie działka pociągu (do 3 miejsc), potem strzelcy z okien,
##      a mechanicy łatają pociąg,
##   2. ghule wykonują zapowiedziany zamiar (atak albo wrzask = +siła).
## Gracz tylko patrzy; może przyspieszyć walkę przyciskiem "Tempo".

const GHOUL_TEX := preload("res://assets/sprites/ghoul.png")
const BULLET_TEX := preload("res://assets/sprites/bullet.png")
const GHOUL_SCALE := 1.5       # ghule tej samej skali co pociąg
const INTENTS := [
	{"kind": "attack", "name": "Drapnięcie", "dmg": 5},
	{"kind": "attack", "name": "Ugryzienie", "dmg": 8},
	{"kind": "buff", "name": "Wrzask", "str": 2},
]

## Każdy ghul: {"sprite", "x", "hp", "max", "str", "intent", "bar", "label", "dead"}
var ghouls: Array[Dictionary] = []
var round_no := 0
var _over := false

var _train_bar: ProgressBar
var _turn_label: Label
var _speed_btn: Button


func _landmark_path() -> String:
	return GameState.PLACES["city"]["landmark"]


func _setup() -> void:
	var stage := maxi(0, GameState.choices_made - 1)
	var xs := [480.0] if GameState.choices_made <= 1 else [450.0, 545.0]
	for x in xs:
		var hp: int = 20 + 5 * stage if xs.size() == 1 else 13 + 4 * stage
		_spawn_ghoul(x, hp)
	_build_ui()

	# ghule wyłaniają się z ruin
	var tw := create_tween().set_parallel(true)
	for g in ghouls:
		g["sprite"].modulate.a = 0.0
		tw.tween_property(g["sprite"], "modulate:a", 1.0, 0.6)
	await tw.finished
	for g in ghouls:
		_roll_intent(g)
	await _wait(0.5)
	_battle()


func _spawn_ghoul(x: float, hp: int) -> void:
	var s := Sprite2D.new()
	s.texture = GHOUL_TEX
	s.centered = false
	s.scale = Vector2(GHOUL_SCALE, GHOUL_SCALE)
	s.position = Vector2(x, GameState.RAIL_Y + 2.0 - GHOUL_TEX.get_height() * GHOUL_SCALE)
	add_child(s)
	var top := s.position.y
	var bar := UI.bar(56, Color("7fb43a"))
	bar.position = Vector2(x + 5, top - 14)
	root.add_child(bar)
	var label := UI.label("", 10, Color("ff9a7a"))
	label.custom_minimum_size = Vector2(90, 0)
	label.position = Vector2(x + 33 - 45, top - 30)
	root.add_child(label)
	ghouls.append({"sprite": s, "x": x, "hp": hp, "max": hp, "str": 0, "intent": {},
		"bar": bar, "label": label, "dead": false})


func _build_ui() -> void:
	_train_bar = UI.bar(80, Color("c23b3b"))
	_train_bar.position = Vector2(train.position.x + 60, train.top_y() - 14)
	root.add_child(_train_bar)

	_turn_label = UI.label("", 13, Color("f0c75e"))
	_turn_label.add_theme_constant_override("outline_size", 4)
	UI.place_center(root, _turn_label, 28)

	_speed_btn = UI.button("Tempo x1", _toggle_speed, Vector2(74, 20))
	_speed_btn.add_theme_font_size_override("font_size", 10)
	_speed_btn.position = Vector2(640 - 78, 4)
	root.add_child(_speed_btn)
	_refresh()


func _toggle_speed() -> void:
	Engine.time_scale = 2.0 if Engine.time_scale < 1.5 else 1.0
	_speed_btn.text = "Tempo x%d" % int(Engine.time_scale)


func _refresh() -> void:
	UI.set_bar(_train_bar, GameState.hp, GameState.max_hp)
	for g in ghouls:
		UI.set_bar(g["bar"], g["hp"], g["max"])
		var it: Dictionary = g["intent"]
		var l: Label = g["label"]
		if g["dead"] or it.is_empty():
			l.text = ""
		elif it["kind"] == "attack":
			l.text = "%s %d" % [it["name"], int(it["dmg"]) + int(g["str"])]
		else:
			l.text = "%s +%d siły" % [it["name"], it["str"]]
	refresh_hud()


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


# ---------- przebieg walki ----------

func _battle() -> void:
	while not _over:
		round_no += 1
		await _train_volley()
		if _alive().is_empty():
			_win()
			return
		await _ghouls_turn()


## Salwa: każde działko strzela (od czoła do wagonu), potem pasażerowie robią swoje.
func _train_volley() -> void:
	_turn_label.text = "Runda %d - salwa pociągu" % round_no
	var bonus := GameState.gun_bonus()
	for slot in GameState.guns.size():
		var id: String = GameState.guns[slot]
		if id == "" or _alive().is_empty():
			continue
		var gun: Dictionary = GameState.GUNS[id]
		var proj: Texture2D = load(gun["projectile"])
		for k in int(gun["shots"]):
			var target := _target()
			if target.is_empty():
				break
			train.recoil(slot)
			Audio.play("cannon" if id == "cannon" else "shoot")
			await _fire(proj, train.muzzle_global(slot), target)
			_damage_ghoul(target, int(gun["damage"]) + bonus)
			await _wait(0.1)
		await _wait(0.25)

	for i in mini(GameState.passengers.size(), train.riders.size()):
		var role: Dictionary = GameState.ROLES[GameState.passengers[i]["role"]]
		if role.has("damage") and not _alive().is_empty():
			var target := _target()
			train.hop_rider(i)
			Audio.play("shoot", 1.35)
			await _fire(BULLET_TEX, train.window_global(i), target)
			_damage_ghoul(target, int(role["damage"]))
			await _wait(0.2)
		elif role.has("heal") and GameState.hp < GameState.max_hp:
			train.hop_rider(i)
			_heal(int(role["heal"]))
			await _wait(0.2)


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


func _fire(tex: Texture2D, from: Vector2, target: Dictionary) -> void:
	var p := Sprite2D.new()
	p.texture = tex
	add_child(p)
	p.global_position = from
	var s: Sprite2D = target["sprite"]
	var tw := create_tween()
	tw.tween_property(p, "global_position", s.position + Vector2(24, 36), 0.18)
	await tw.finished
	p.queue_free()


func _damage_ghoul(g: Dictionary, amount: int) -> void:
	if g["dead"]:
		return
	g["hp"] = maxi(0, int(g["hp"]) - amount)
	var s: Sprite2D = g["sprite"]
	Audio.play("hit")
	UI.float_text(root, "-%d" % amount, s.position + Vector2(33, 0), Color("ffdd66"))
	s.modulate = Color(2.0, 0.6, 0.6)
	create_tween().tween_property(s, "modulate", Color.WHITE, 0.25)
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


func _alive() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g in ghouls:
		if not g["dead"]:
			out.append(g)
	return out


## Cel: najbliższy pociągu żywy ghul.
func _target() -> Dictionary:
	var alive := _alive()
	return alive[0] if not alive.is_empty() else {}


# ---------- ghule ----------

func _roll_intent(g: Dictionary) -> void:
	g["intent"] = INTENTS.pick_random()
	_refresh()


func _ghoul_act(g: Dictionary) -> void:
	var it: Dictionary = g["intent"]
	var s: Sprite2D = g["sprite"]
	if it["kind"] == "attack":
		var tw := create_tween()
		tw.tween_property(s, "position:x", train.front_x() + 4, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		var dmg: int = int(it["dmg"]) + int(g["str"])
		GameState.hp = maxi(0, GameState.hp - dmg)
		train.hit_flash()
		Audio.play("hurt")
		UI.float_text(root, "-%d" % dmg, train.center_global(), Color("ff5a5a"))
		_refresh()
		var back := create_tween()
		back.tween_property(s, "position:x", g["x"], 0.3)
		await back.finished
	else:
		g["str"] = int(g["str"]) + int(it["str"])
		Audio.play("roar")
		UI.float_text(root, "Siła +%d!" % it["str"], s.position + Vector2(33, 0), Color("ff9a7a"))
		var tw := create_tween()
		tw.tween_property(s, "scale", Vector2.ONE * GHOUL_SCALE * 1.1, 0.12)
		tw.tween_property(s, "scale", Vector2.ONE * GHOUL_SCALE, 0.2)
		await tw.finished
	g["intent"] = {}
	_refresh()


# ---------- koniec walki ----------

func _end_battle() -> void:
	_over = true
	Engine.time_scale = 1.0
	_speed_btn.hide()
	_turn_label.text = ""


func _win() -> void:
	_end_battle()
	Audio.play("win")
	var reward := randi_range(15, 25) + 6 * (ghouls.size() - 1)
	GameState.scrap += reward
	_refresh()
	await _wait(0.6)
	var panel := PanelContainer.new()
	var box := UI.vbox(6)
	panel.add_child(box)
	box.add_child(UI.label("Ghule pokonane!" if ghouls.size() > 1 else "Ghul pokonany!", 18, Color("f0c75e")))
	box.add_child(UI.label("Zbierasz %d złomu z ruin." % reward, 12))
	box.add_child(UI.button("Jedziemy dalej", func(): leave(), Vector2(140, 26)))
	UI.place_center(root, panel, 40)


func _lose() -> void:
	_end_battle()
	GameState.result = "defeat"
	Audio.play("lose")
	var tw := create_tween()
	tw.tween_property(train, "modulate", Color(0.3, 0.3, 0.3), 0.8)
	var panel := PanelContainer.new()
	panel.add_child(UI.label("Pociąg rozbity...", 18, Color("ff5a5a")))
	UI.place_center(root, panel, 60)
	await _wait(2.0)
	GameState.change_scene(GameState.END_SCENE)
