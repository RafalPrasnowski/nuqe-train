extends SceneTree
## Robi zrzuty ekranu sceny po kilku sekundach (do sprawdzania wyglądu bez klikania).
## Uruchom (z oknem, nie --headless):
##   Godot --path . --script res://tools/screenshot.gd -- res://scenes/combat.tscn wyjscie.png 2 4.5 7
## Argumenty: scena, plik wyjściowy (do nazwy dopisywany jest numer), czasy zrzutów w sekundach.
## Argument z "@" woła metodę sceny w tym momencie, np. @_take (stacja: zabierz pasażera).
## Dokłada dwóch przykładowych pasażerów i drugie działko.
## Zabezpieczenie: jeśli test się zatnie, po WATCHDOG_EXTRA s ponad ostatni zrzut gra sama się wyłącza
## (kod wyjścia 2). Na wypadek całkowitego zawieszenia uruchamiaj też z poleceniem `timeout`.

const WATCHDOG_EXTRA := 15.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene: String = args[0]
	var out: String = args[1]
	var steps := args.slice(2)
	var last := 0.0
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
	gs.choices_made = 2
	gs.guns.assign(["basic", "gatling", ""])
	for role in ["shooter", "mechanic"]:
		var p: Dictionary = gs.make_passenger()
		p["role"] = role
		gs.passengers.append(p)
	change_scene_to_file(scene)
	await process_frame
	await process_frame
	var elapsed := 0.0
	var n := 0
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
		img.save_png(out.get_basename() + "_%d.png" % n)
		print("zrzut ", n)
		n += 1
	quit(0)
