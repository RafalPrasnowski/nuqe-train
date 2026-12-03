extends SceneTree
## Robi zrzuty ekranu sceny po kilku sekundach (do sprawdzania wyglądu bez klikania).
## Uruchom (z oknem, nie --headless):
##   Godot --path . --script res://tools/screenshot.gd -- res://scenes/combat.tscn wyjscie.png 2 4.5 7
## Argumenty: scena, plik wyjściowy (do nazwy dopisywany jest numer), czasy zrzutów w sekundach.
## Argument z "@" woła metodę sceny w tym momencie, np. @_take (stacja: zabierz pasażera).
## Argument z "+" ustawia stan gry przed wczytaniem sceny, np.:
##   +act=1 +step=4 +type=boss +rad=20 +people=7 +wagons=passenger,combat,armored
##   +crate=suit,medkit,repair +suits=1 +upgrades=mount,boiler +enemies=jumper,spitter,fat
##   +radio=1 (zostaw komunikat radiowy) +walk=1 (journey: po zatrzymaniu przejdź się po pociągu)
## Domyślnie: dwóch pasażerów (strzelec, mechanik), drugie działko, bez radia.
## Zabezpieczenie: jeśli test się zatnie, po WATCHDOG_EXTRA s ponad ostatni zrzut gra sama się wyłącza
## (kod wyjścia 2). Na wypadek całkowitego zawieszenia uruchamiaj też z poleceniem `timeout`.

const WATCHDOG_EXTRA := 15.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene: String = args[0]
	var out: String = args[1]
	var steps := args.slice(2)
	var last := 0.0
	var opts := {}
	for step in steps.duplicate():
		if step.begins_with("+"):
			var kv: PackedStringArray = step.substr(1).split("=")
			opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
			steps.erase(step)
	for step in steps:
		if not step.begins_with("@"):
			last = maxf(last, float(step))
	# czas rzeczywisty (ignoruje przyspieszenie gry Engine.time_scale)
	create_timer(last + WATCHDOG_EXTRA, true, false, true).timeout.connect(func():
		printerr("TEST ZACIĘTY - przerywam po %.0f s" % (last + WATCHDOG_EXTRA))
		quit(2))
	await process_frame
	var gs := root.get_node("GameState")
	gs.new_game()
	if not opts.has("radio"):
		gs.radio_queue.clear()
	gs.act = int(opts.get("act", "0"))
	gs.act_step = int(opts.get("step", "2"))
	gs.choices_made = gs.act * gs.CHOICES_PER_ACT + gs.act_step
	gs.radiation = float(opts.get("rad", "0"))
	if opts.has("upgrades"):
		for u in opts["upgrades"].split(","):
			gs.add_upgrade(u)
	if opts.has("wagons"):
		for w in opts["wagons"].split(",").slice(1):
			gs.set_wagon(w)
	gs.guns[1] = "gatling"
	var roles := ["shooter", "mechanic", "guard", "medic", "arsonist", "stoker", "scout", "scrapper", "radiologist"]
	var n := int(opts.get("people", "2"))
	for i in mini(n, gs.seats()):
		var p: Dictionary = gs.make_passenger()
		p["role"] = roles[i % roles.size()]
		p["suit"] = i < int(opts.get("suits", "0"))
		gs.add_passenger(p)
	if opts.has("crate"):
		for k in opts["crate"].split(","):
			gs.add_to_crate({"kind": "gun", "id": k.substr(4)} if k.begins_with("gun:") else {"kind": k})
	var type: String = opts.get("type", "")
	if type != "":
		gs.current = gs.make_place(type)
		if opts.has("enemies"):
			gs.current["enemies"] = Array(opts["enemies"].split(","))
	change_scene_to_file(scene)
	await process_frame
	await process_frame
	if opts.has("walk"):
		_auto_walk()
	var elapsed := 0.0
	var shot := 0
	for step in steps:
		if step.begins_with("@"):
			if current_scene == null or not current_scene.has_method(step.substr(1)):
				printerr("Brak metody ", step, " w scenie - przerywam")
				quit(3)
				return
			current_scene.call(step.substr(1))
			continue
		await create_timer(float(step) - elapsed, true, false, true).timeout
		elapsed = float(step)
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out.get_basename() + "_%d.png" % shot)
		print("zrzut ", shot)
		shot += 1
	quit(0)


## Journey: gdy pociąg stanie na rozjeździe, maszynista idzie na spacer.
func _auto_walk() -> void:
	while current_scene == null or current_scene.get("_phase") != "choose":
		await process_frame
	current_scene.call("_start_walk")
