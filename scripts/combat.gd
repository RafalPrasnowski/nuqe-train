extends "res://scripts/stop_scene.gd"
## Radioaktywne miasto: walka turowa pociąg vs ghul (w stylu Slay the Spire).
## Twoja tura: Strzał albo Pancerz. Potem ghul wykonuje zapowiedziany zamiar.
## Pancerz (osłona) znika na początku twojej kolejnej tury.

const GHOUL_TEX := preload("res://assets/sprites/ghoul.png")
const GHOUL_X := 440.0
const LUNGE_X := 300.0
const BLOCK_GAIN := 6
const INTENTS := [
	{"kind": "attack", "name": "Drapnięcie", "dmg": 5},
	{"kind": "attack", "name": "Ugryzienie", "dmg": 8},
	{"kind": "buff", "name": "Wrzask", "str": 2},
]

var ghoul: Sprite2D
var ghoul_hp := 0
var ghoul_max := 0
var ghoul_str := 0
var block := 0
var intent: Dictionary = {}

var _train_bar: ProgressBar
var _ghoul_bar: ProgressBar
var _intent_label: Label
var _block_label: Label
var _turn_label: Label
var _actions: Control
var _shoot_btn: Button
var _armor_btn: Button


func _landmark_path() -> String:
	return GameState.PLACES["city"]["landmark"]


func _setup() -> void:
	ghoul_max = 20 + 5 * maxi(0, GameState.choices_made - 1)
	ghoul_hp = ghoul_max
	ghoul = Sprite2D.new()
	ghoul.texture = GHOUL_TEX
	ghoul.centered = false
	ghoul.position = Vector2(GHOUL_X, GameState.RAIL_Y + 2.0 - GHOUL_TEX.get_height())
	add_child(ghoul)
	_build_ui()

	# ghul wyłania się z ruin
	ghoul.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(ghoul, "modulate:a", 1.0, 0.6)
	await tw.finished
	_roll_intent()
	_start_player_turn()


func _build_ui() -> void:
	var train_top: float = GameState.RAIL_Y - 40.0
	_train_bar = UI.bar(76, Color("c23b3b"))
	_train_bar.position = Vector2(train.position.x, train_top - 16)
	root.add_child(_train_bar)
	_block_label = UI.label("", 11, Color("7ab8ff"))
	_block_label.position = Vector2(train.position.x, train_top - 32)
	root.add_child(_block_label)

	var ghoul_top: float = ghoul.position.y
	_ghoul_bar = UI.bar(60, Color("7fb43a"))
	_ghoul_bar.position = Vector2(GHOUL_X - 8, ghoul_top - 14)
	root.add_child(_ghoul_bar)
	_intent_label = UI.label("", 11, Color("ff9a7a"))
	_intent_label.position = Vector2(GHOUL_X - 40, ghoul_top - 32)
	_intent_label.custom_minimum_size = Vector2(124, 0)
	root.add_child(_intent_label)

	var box := UI.vbox(4)
	_turn_label = UI.label("", 13, Color("f0c75e"))
	box.add_child(_turn_label)
	var row := UI.hbox(10)
	box.add_child(row)
	var gun := GameState.get_gun()
	var dmg_txt := "%d obr." % gun["damage"] if int(gun["shots"]) == 1 else "%d x %d obr." % [gun["damage"], gun["shots"]]
	_shoot_btn = UI.button("Strzał (%s)" % dmg_txt, _on_shoot, Vector2(140, 26))
	_armor_btn = UI.button("Pancerz (+%d osłony)" % BLOCK_GAIN, _on_armor, Vector2(140, 26))
	row.add_child(_shoot_btn)
	row.add_child(_armor_btn)
	_actions = UI.place_center(root, box, 8, true)
	_set_buttons(false)
	_refresh()


func _refresh() -> void:
	UI.set_bar(_train_bar, GameState.hp, GameState.max_hp)
	UI.set_bar(_ghoul_bar, ghoul_hp, ghoul_max)
	_block_label.text = "Osłona: %d" % block if block > 0 else ""
	if intent.is_empty():
		_intent_label.text = ""
	elif intent["kind"] == "attack":
		_intent_label.text = "Zamiar: %s (%d)" % [intent["name"], int(intent["dmg"]) + ghoul_str]
	else:
		_intent_label.text = "Zamiar: %s (+%d siły)" % [intent["name"], intent["str"]]
	refresh_hud()


func _set_buttons(enabled: bool) -> void:
	_shoot_btn.disabled = not enabled
	_armor_btn.disabled = not enabled


func _roll_intent() -> void:
	intent = INTENTS.pick_random()
	_refresh()


func _start_player_turn() -> void:
	block = 0
	_turn_label.text = "Twoja tura"
	_set_buttons(true)
	_refresh()


# ---------- akcje gracza ----------

func _on_shoot() -> void:
	_set_buttons(false)
	var gun := GameState.get_gun()
	var proj: Texture2D = load(gun["projectile"])
	for i in int(gun["shots"]):
		train.recoil()
		Audio.play("cannon" if GameState.gun_id == "cannon" else "shoot")
		await _fire(proj)
		_damage_ghoul(int(gun["damage"]))
		if ghoul_hp <= 0:
			break
		await get_tree().create_timer(0.12).timeout
	if ghoul_hp <= 0:
		_win()
		return
	await get_tree().create_timer(0.35).timeout
	_ghoul_turn()


func _on_armor() -> void:
	_set_buttons(false)
	block += BLOCK_GAIN
	Audio.play("block")
	UI.float_text(root, "+%d osłony" % BLOCK_GAIN, Vector2(train.position.x + 38, GameState.RAIL_Y - 50), Color("7ab8ff"))
	_refresh()
	await get_tree().create_timer(0.5).timeout
	_ghoul_turn()


func _fire(tex: Texture2D) -> void:
	var p := Sprite2D.new()
	p.texture = tex
	add_child(p)
	p.global_position = train.muzzle_global()
	var target := ghoul.position + Vector2(16, 24)
	var tw := create_tween()
	tw.tween_property(p, "position", target, 0.18)
	await tw.finished
	p.queue_free()


func _damage_ghoul(amount: int) -> void:
	ghoul_hp = maxi(0, ghoul_hp - amount)
	Audio.play("hit")
	UI.float_text(root, "-%d" % amount, ghoul.position + Vector2(22, 0), Color("ffdd66"))
	ghoul.modulate = Color(2.0, 0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(ghoul, "modulate", Color.WHITE, 0.25)
	var tw2 := create_tween()
	tw2.tween_property(ghoul, "position:x", GHOUL_X + 5, 0.05)
	tw2.tween_property(ghoul, "position:x", GHOUL_X, 0.1)
	_refresh()


# ---------- tura ghula ----------

func _ghoul_turn() -> void:
	_turn_label.text = "Tura ghula"
	await get_tree().create_timer(0.4).timeout
	if intent["kind"] == "attack":
		var tw := create_tween()
		tw.tween_property(ghoul, "position:x", LUNGE_X, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		var dmg: int = int(intent["dmg"]) + ghoul_str
		var absorbed := mini(block, dmg)
		block -= absorbed
		dmg -= absorbed
		var hit_pos := Vector2(train.position.x + 38, GameState.RAIL_Y - 50)
		if absorbed > 0:
			Audio.play("block", 0.8)
			UI.float_text(root, "Zablokowano %d" % absorbed, hit_pos + Vector2(0, -14), Color("7ab8ff"), 11)
		if dmg > 0:
			GameState.hp = maxi(0, GameState.hp - dmg)
			train.hit_flash()
			Audio.play("hurt")
			UI.float_text(root, "-%d" % dmg, hit_pos, Color("ff5a5a"))
		_refresh()
		var back := create_tween()
		back.tween_property(ghoul, "position:x", GHOUL_X, 0.3)
		await back.finished
	else:
		ghoul_str += int(intent["str"])
		Audio.play("roar")
		UI.float_text(root, "Siła +%d!" % intent["str"], ghoul.position + Vector2(22, 0), Color("ff9a7a"))
		var tw := create_tween()
		tw.tween_property(ghoul, "scale", Vector2(1.1, 1.1), 0.12)
		tw.tween_property(ghoul, "scale", Vector2.ONE, 0.2)
		await tw.finished

	if GameState.hp <= 0:
		_lose()
		return
	await get_tree().create_timer(0.3).timeout
	_roll_intent()
	_start_player_turn()


# ---------- koniec walki ----------

func _win() -> void:
	intent = {}
	_actions.queue_free()
	GameState.ghouls_killed += 1
	Audio.play("win")
	var reward := randi_range(15, 25)
	GameState.scrap += reward
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ghoul, "modulate", Color(0.4, 1.0, 0.4, 0.0), 0.7)
	tw.tween_property(ghoul, "position:y", ghoul.position.y + 8, 0.7)
	_ghoul_bar.hide()
	_refresh()

	var panel := PanelContainer.new()
	var box := UI.vbox(6)
	panel.add_child(box)
	box.add_child(UI.label("Ghul pokonany!", 18, Color("f0c75e")))
	box.add_child(UI.label("Zbierasz %d złomu z ruin." % reward, 12))
	box.add_child(UI.button("Jedziemy dalej", func(): leave(), Vector2(140, 26)))
	UI.place_center(root, panel, 40)


func _lose() -> void:
	_actions.queue_free()
	GameState.result = "defeat"
	Audio.play("lose")
	var tw := create_tween()
	tw.tween_property(train, "modulate", Color(0.3, 0.3, 0.3), 0.8)
	var panel := PanelContainer.new()
	panel.add_child(UI.label("Pociąg rozbity...", 18, Color("ff5a5a")))
	UI.place_center(root, panel, 60)
	await get_tree().create_timer(2.0).timeout
	GameState.change_scene(GameState.END_SCENE)
