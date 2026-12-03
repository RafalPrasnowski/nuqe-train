extends SceneTree
## Test logiki GameState bez grafiki: przejazd przez 3 akty, promieniowanie i choroba,
## wagony i działka, skrzynia, ulepszenia.
## Uruchom: Godot --headless --path . --script res://tools/logic_test.gd   (kod wyjścia 0 = OK)

var _fails := 0


func _check(cond: bool, what: String) -> void:
	if cond:
		print("ok   ", what)
	else:
		print("BŁĄD ", what)
		_fails += 1


func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.new_game()
	_check(gs.guns.size() == 3 and gs.guns[0] == "basic", "start: 3 miejsca, Pukawka")
	_check(gs.radio_queue.size() == 1, "start: komunikat radiowy")

	# mapa: 3 odnogi, pierwsza bez walki, baza/bocznica raz na akt, osiedle wymuszone
	var settle_seen_each_act := true
	for a in 3:
		var seen := {}
		while not gs.boss_due():
			var opts: Array = gs.next_options()
			if opts.size() != 3:
				_check(false, "3 odnogi")
			if gs.choices_made == 0:
				_check(not opts.any(func(o): return o["type"] in ["city", "base"]), "pierwszy rozjazd bez walki")
			# wybieramy osiedle, jeśli jest, inaczej pierwszą odnogę
			var pick: Dictionary = opts[0]
			for o in opts:
				if o["type"] == "settlement" and not seen.has("settlement"):
					pick = o
			for o in opts:
				if o["type"] in ["base", "siding"] and seen.has(o["type"]):
					_check(false, "%s drugi raz w akcie %d" % [o["type"], a])
			seen[pick["type"]] = true
			gs.travel_to(pick)
		if not seen.has("settlement"):
			settle_seen_each_act = false
		_check(gs.act_step == gs.CHOICES_PER_ACT, "akt %d: 10 rozjazdów" % a)
		var boss: Dictionary = gs.boss_place()
		_check(boss["enemies"][0] == "boss", "akt %d: boss" % a)
		gs.travel_to(boss)
		gs.next_act()
	_check(settle_seen_each_act, "osiedle w każdym akcie")
	_check(gs.journey_finished(), "po 3 bossach - Eureka")
	_check(gs.radio_queue.size() == 4, "radio po każdym bossie")

	# promieniowanie i choroba
	gs.new_game()
	var p: Dictionary = gs.make_passenger()
	p["role"] = "shooter"
	gs.add_passenger(p)
	var q: Dictionary = gs.make_passenger()
	q["role"] = "mechanic"
	q["suit"] = true
	gs.add_passenger(q)
	gs.radiation = 16
	_check(gs.rad_level() == 1 and gs.role_value(p, "damage") == 3, "średnie: strzelec słabszy")
	_check(gs.role_value(q, "heal") == 2, "strój: mechanik bez osłabienia")
	gs.radiation = 31
	var sick := 0
	for i in 12:
		gs.travel_to(gs.make_place("workshop"))
	_check(p["hp"] < 10 or not gs.passengers.has(p), "wysokie: choroba zabiera HP")
	_check(q["hp"] == 10, "strój chroni przed chorobą")
	_check(not gs.passengers.has(p) and gs.lost.has(p["name"]), "pasażer umiera z choroby")
	gs.radiation = 20
	gs.add_upgrade("filters")
	gs.add_radiation(4)
	_check(is_equal_approx(gs.radiation, 22.0), "filtry: połowa promieniowania")

	# wagony i działka
	gs.new_game()
	gs.guns[2] = "cannon" # dach wagonu 1
	gs.set_wagon("combat")
	_check(gs.guns.size() == 5 and gs.guns[2] == "cannon", "wagon bojowy: +2 miejsca, działko zostaje")
	gs.guns[3] = "rivet"
	gs.set_wagon("armored")
	_check(gs.max_hp == gs.START_HP + gs.ARMORED_HP, "wagon pancerny: +10 maks. HP")
	gs.set_wagon("passenger", 1) # zamiana bojowego na pasażerski
	_check(gs.guns.size() == 4 and gs.crate.any(func(i): return i.get("id") == "rivet"), "zamiana: działko do skrzyni")
	_check(gs.seats() == 10, "2 wagony pasażerskie = 10 miejsc")
	gs.add_upgrade("mount")
	_check(gs.guns.size() == 5 and gs.guns[2] == "cannon", "ulepszenie: dodatkowe miejsce, działka zostają")
	gs.add_upgrade("armor")
	_check(gs.max_hp == gs.START_HP + gs.ARMORED_HP + gs.ARMOR_HP, "pancerne blachy")

	# skrzynia
	gs.new_game()
	for i in 30:
		gs.add_to_crate({"kind": "medkit"})
	_check(not gs.add_to_crate({"kind": "suit"}), "skrzynia: max 30")
	gs.guns.assign(["basic", "long", "rivet"])
	_check(gs.install_gun("cannon") == "", "brak miejsca nigdzie")

	print("BŁĘDÓW: ", _fails)
	quit(1 if _fails > 0 else 0)
