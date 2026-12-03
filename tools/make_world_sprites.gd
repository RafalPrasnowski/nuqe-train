extends SceneTree
## Generuje grafiki do aktów, nowych miejsc, rodzajów ghuli, wagonów i przedmiotów (piksel-art):
##   ghoul_runner/spitter/fat/jumper/soldier/boss, icon_settlement/base/siding/boss,
##   place_settlement/base/siding/boss, car_combat, car_armored, person_suit,
##   item_suit/medkit/repair, icon_radio.
## Uruchom: Godot --headless --path . --script res://tools/make_world_sprites.gd
## Paleta taka sama jak w art/generate_sprites.lua i tools/make_train_sprites.gd.

const OUT := "res://assets/sprites/"

var C := {
	"outline": Color("1a1620"), "dark": Color("2a2630"), "black": Color("16131a"),
	"metalD": Color("3b3f4a"), "metal": Color("5d6472"), "metalL": Color("8d95a3"), "shine": Color("c3cad4"),
	"rustD": Color("5e2f1e"), "rust": Color("8b4a2b"), "rustL": Color("b8693a"),
	"wood": Color("4a3426"), "woodL": Color("6b4c34"), "plank": Color("7a5a3a"), "plankD": Color("5f452c"),
	"glass": Color("f0c75e"), "glassL": Color("fff0b0"), "glassD": Color("2c3442"),
	"ghoul": Color("8ea36a"), "ghoulD": Color("5e6f45"), "ghoulL": Color("b4c98a"),
	"glow": Color("b8ff4a"), "glowD": Color("7fd43a"),
	"red": Color("c23b3b"), "redD": Color("8a2626"), "yellow": Color("e8c83a"), "yellowD": Color("b0921e"),
	"white": Color("e8e0d0"), "skin": Color("d9a57a"),
	"concrete": Color("6a6470"), "concreteD": Color("4a4550"), "concreteL": Color("8a8490"),
	"wall": Color("c9b38a"), "wallD": Color("b09a74"), "roof": Color("a83a32"), "roofD": Color("7a2a26"),
	"olive": Color("5a6a3a"), "oliveD": Color("3e4a28"), "oliveL": Color("7a8a4a"),
	"green": Color("4f7a3a"), "greenL": Color("6f9a4a"), "sand": Color("b09a6a"), "sandD": Color("8a7650"),
	"purple": Color("7a5a8a"), "purpleD": Color("54406a"),
}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 4242
	_ghouls()
	_icons()
	_places()
	_cars()
	_items()
	print("Gotowe!")
	quit()


# ---------- pomocnicze ----------

func _new(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(y, y + h):
		for i in range(x, x + w):
			_px(img, i, j, c)


func _hline(img: Image, x: int, y: int, l: int, c: Color) -> void:
	_rect(img, x, y, l, 1, c)


func _vline(img: Image, x: int, y: int, l: int, c: Color) -> void:
	_rect(img, x, y, 1, l, c)


func _circle(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			if i * i + j * j <= r * r + r:
				_px(img, cx + i, cy + j, c)


func _ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, c: Color) -> void:
	for j in range(-ry, ry + 1):
		for i in range(-rx, rx + 1):
			if float(i * i) / float(rx * rx) + float(j * j) / float(ry * ry) <= 1.05:
				_px(img, cx + i, cy + j, c)


func _outline(img: Image, c: Color) -> void:
	var src := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	var a := func(x: int, y: int) -> float:
		if x < 0 or y < 0 or x >= w or y >= h:
			return 0.0
		return src.get_pixel(x, y).a
	for y in h:
		for x in w:
			if a.call(x, y) == 0.0 and (a.call(x - 1, y) > 0.0 or a.call(x + 1, y) > 0.0 \
					or a.call(x, y - 1) > 0.0 or a.call(x, y + 1) > 0.0):
				img.set_pixel(x, y, c)


func _save(name: String, img: Image) -> void:
	var err := img.save_png(OUT + name + ".png")
	print("ok ", name, " ", err)


# ---------- GHULE (patrzą w lewo, stopy na dole obrazka) ----------

## Ciało ghula jak w oryginale (44x54), przesunięte o (ox, oy); col = kolory skóry.
func _ghoul_body(img: Image, ox: int, oy: int, skin: Color, skinD: Color, skinL: Color, rags: Color,
		leg_len := 11, arm_long := false) -> void:
	for i in 16:
		_rect(img, ox + 30 + i / 5, oy + 22 + i, 4, 1, skinD) # tylna ręka
	_rect(img, ox + 19, oy + 40, 4, leg_len, skinD)
	_rect(img, ox + 27, oy + 40, 4, leg_len, skinD)
	_rect(img, ox + 15, oy + 39 + leg_len, 8, 2, skinD)
	_rect(img, ox + 24, oy + 39 + leg_len, 8, 2, skinD)
	_rect(img, ox + 17, oy + 22, 16, 16, skin) # tułów
	_circle(img, ox + 26, oy + 23, 7, skin)
	_hline(img, ox + 22, oy + 16, 7, skinL)
	for y in [26, 29, 32]:
		_hline(img, ox + 20, oy + y, 9, skinD)
	_rect(img, ox + 17, oy + 36, 16, 6, rags)
	for x in range(17, 33, 2):
		_px(img, ox + x, oy + 42, rags)
	_circle(img, ox + 15, oy + 17, 6, skin) # głowa
	_hline(img, ox + 12, oy + 11, 6, skinL)
	_rect(img, ox + 9, oy + 19, 8, 4, skinD)
	for x in range(10, 17, 2):
		_px(img, ox + x, oy + 20, C.white)
	for x in [11, 12, 16, 17]:
		_px(img, ox + x, oy + 15, C.glow)
	var arm := 24 if arm_long else 16
	for i in arm + 1:
		_rect(img, ox + 19 - i / 2, oy + 22 + i, 4, 1, skin) # przednia ręka
	var ay := oy + 22 + arm
	_px(img, ox + 19 - arm / 2 - 1, ay + 1, C.white)
	_px(img, ox + 19 - arm / 2 + 1, ay + 2, C.white)
	_px(img, ox + 19 - arm / 2 + 3, ay + 1, C.white)


func _ghouls() -> void:
	# Biegacz: chudy, czerwonawy, długie ręce, pochylony
	var img := _new(44, 54)
	_ghoul_body(img, 0, 0, Color("b08a6a"), Color("7a5a44"), Color("d0b08a"), C.redD, 11, true)
	_rect(img, 21, 22, 10, 14, Color(0, 0, 0, 0)) # wychudzony tułów
	_rect(img, 22, 22, 8, 14, Color("b08a6a"))
	for y in [25, 28, 31, 34]:
		_hline(img, 22, y, 8, Color("7a5a44"))
	_outline(img, C.outline)
	_save("ghoul_runner", img)

	# Pluj: zielone wole z kwasem
	img = _new(44, 54)
	_ghoul_body(img, 0, 0, C.ghoul, C.ghoulD, C.ghoulL, C.wood)
	_circle(img, 13, 24, 5, C.glowD)
	_circle(img, 12, 23, 3, C.glow)
	_px(img, 11, 22, C.white)
	for p in [[7, 21], [6, 23], [8, 27]]:
		_px(img, p[0], p[1], C.glow)
	_outline(img, C.outline)
	_save("ghoul_spitter", img)

	# Gruby: szeroki, nabrzmiały, świecące bąble
	img = _new(60, 58)
	for i in 16:
		_rect(img, 44 + i / 5, 26 + i, 4, 1, C.ghoulD)
	_rect(img, 22, 46, 6, 9, C.ghoulD)
	_rect(img, 34, 46, 6, 9, C.ghoulD)
	_rect(img, 18, 55, 11, 2, C.ghoulD)
	_rect(img, 32, 55, 11, 2, C.ghoulD)
	_ellipse(img, 31, 34, 17, 15, Color("9aa86a"))
	_ellipse(img, 33, 30, 12, 9, Color("aab87a"))
	for b in [[22, 30, 3], [38, 38, 4], [30, 42, 2], [42, 26, 2]]:
		_circle(img, b[0], b[1], b[2], C.glowD)
		_px(img, b[0] - 1, b[1] - 1, C.glow)
	_rect(img, 18, 42, 26, 5, C.wood)
	_circle(img, 16, 20, 7, Color("9aa86a"))
	_rect(img, 9, 23, 9, 4, C.ghoulD)
	for x in range(10, 18, 2):
		_px(img, x, 24, C.white)
	for x in [12, 13, 17, 18]:
		_px(img, x, 18, C.glow)
	for i in 14:
		_rect(img, 19 - i / 2, 30 + i, 5, 1, Color("9aa86a"))
	_outline(img, C.outline)
	_save("ghoul_fat", img)

	# Skoczek: fioletowy, przykucnięty na długich nogach
	img = _new(44, 54)
	_ghoul_body(img, 0, -6, C.purple, C.purpleD, Color("9a7aaa"), C.dark, 11)
	for k in 2: # ugięte nogi
		var lx: int = [19, 27][k]
		_rect(img, lx, 34, 4, 12, Color(0, 0, 0, 0))
		for i in 8:
			_rect(img, lx + i / 2, 34 + i, 4, 1, C.purpleD)
		for i in 9:
			_rect(img, lx + 4 - i / 2, 42 + i, 4, 1, C.purpleD)
		_rect(img, lx - 3, 51, 9, 2, C.purpleD)
	_outline(img, C.outline)
	_save("ghoul_jumper", img)

	# Żołnierz (baza wojskowa): hełm i mundur
	img = _new(44, 54)
	_ghoul_body(img, 0, 0, C.ghoul, C.ghoulD, C.ghoulL, C.oliveD)
	_rect(img, 17, 22, 16, 14, C.olive)
	_circle(img, 26, 23, 6, C.olive)
	for y in [26, 31]:
		_hline(img, 18, y, 14, C.oliveD)
	_rect(img, 20, 28, 3, 3, C.oliveL)
	_ellipse(img, 15, 12, 8, 4, C.oliveD) # hełm
	_hline(img, 7, 14, 17, C.oliveD)
	_hline(img, 10, 9, 10, C.oliveL)
	_outline(img, C.outline)
	_save("ghoul_soldier", img)

	# Boss: ogromny mutant 80x96, dwie głowy, kolce, świecące rany
	img = _new(80, 96)
	var sk := Color("7e8a5a")
	var skD := Color("525c38")
	var skL := Color("a4b07a")
	for i in 30:
		_rect(img, 58 + i / 4, 36 + i, 7, 1, skD) # tylna ręka
	_rect(img, 30, 70, 9, 22, skD)
	_rect(img, 48, 70, 9, 22, skD)
	_rect(img, 24, 90, 16, 4, skD)
	_rect(img, 44, 90, 16, 4, skD)
	_ellipse(img, 44, 52, 22, 22, sk)
	_ellipse(img, 47, 44, 15, 12, skL)
	for y in [50, 56, 62]:
		_hline(img, 32, y, 22, skD)
	for b in [[36, 46, 4], [54, 58, 5], [44, 66, 3], [60, 42, 3]]:
		_circle(img, b[0], b[1], b[2], C.glowD)
		_circle(img, b[0], b[1], b[2] - 2, C.glow)
	_rect(img, 26, 68, 38, 7, C.rustD)
	for x in range(26, 64, 3):
		_px(img, x, 75, C.rustD)
	for k in 6: # kolce na grzbiecie
		var sx := 50 + k * 4
		for j in 5:
			_hline(img, sx + j / 2, 30 - j + k, 2, C.white if j > 2 else C.metalL)
	_circle(img, 22, 30, 11, sk) # główna głowa
	_hline(img, 16, 19, 10, skL)
	_rect(img, 12, 34, 14, 6, skD)
	for x in range(13, 26, 2):
		_px(img, x, 35, C.white)
		_px(img, x + 1, 38, C.white)
	for x in [14, 15, 16, 22, 23, 24]:
		_px(img, x, 27, C.red)
		_px(img, x, 28, C.red)
	_circle(img, 40, 22, 6, sk) # druga, mniejsza głowa
	_px(img, 37, 21, C.glow)
	_px(img, 39, 21, C.glow)
	_hline(img, 36, 25, 5, skD)
	for i in 30:
		_rect(img, 28 - i / 2, 40 + i, 7, 1, sk) # przednia ręka
	for k in 4:
		_rect(img, 10 + k * 3, 70 + (k % 2), 2, 4, C.white)
	_outline(img, C.outline)
	_save("ghoul_boss", img)


# ---------- IKONY (32x32) ----------

func _icons() -> void:
	# osiedle: dwa domki i drzewo
	var img := _new(32, 32)
	_rect(img, 3, 16, 12, 11, C.wall)
	for r in 6:
		_rect(img, 8 - r, 10 + r, 2 + 2 * r, 1, C.roof)
	_rect(img, 7, 21, 4, 6, C.wood)
	_rect(img, 17, 18, 11, 9, C.wallD)
	for r in 5:
		_rect(img, 22 - r, 13 + r, 2 + 2 * r, 1, C.roofD)
	_rect(img, 19, 20, 3, 3, C.glass)
	_rect(img, 24, 20, 3, 3, C.glass)
	_circle(img, 27, 9, 4, C.greenL)
	_vline(img, 27, 12, 6, C.wood)
	_hline(img, 1, 27, 30, C.green)
	_hline(img, 1, 28, 30, C.green)
	_outline(img, C.outline)
	_save("icon_settlement", img)

	# baza wojskowa: hełm z gwiazdą
	img = _new(32, 32)
	_ellipse(img, 16, 16, 12, 9, C.olive)
	_rect(img, 3, 17, 26, 9, Color(0, 0, 0, 0))
	_rect(img, 2, 17, 28, 3, C.oliveD)
	_hline(img, 7, 9, 18, C.oliveL)
	for p in [[16, 9], [15, 10], [16, 10], [17, 10], [13, 11], [14, 11], [15, 11], [16, 11], [17, 11],
			[18, 11], [19, 11], [15, 12], [16, 12], [17, 12], [14, 13], [18, 13]]:
		_px(img, p[0], p[1] + 1, C.white)
	_rect(img, 8, 22, 16, 5, C.yellow) # znak radiacji na tabliczce
	_rect(img, 10, 23, 2, 3, C.black)
	_rect(img, 15, 23, 2, 3, C.black)
	_rect(img, 20, 23, 2, 3, C.black)
	_outline(img, C.outline)
	_save("icon_base", img)

	# bocznica: wagon na torze
	img = _new(32, 32)
	_rect(img, 3, 9, 26, 13, C.plank)
	for y in range(11, 22, 3):
		_hline(img, 3, y, 26, C.plankD)
	_rect(img, 3, 7, 26, 3, C.metalD)
	_rect(img, 6, 12, 5, 4, C.glassD)
	_rect(img, 21, 12, 5, 4, C.glassD)
	_rect(img, 3, 22, 26, 2, C.dark)
	_circle(img, 8, 25, 3, C.metal)
	_circle(img, 24, 25, 3, C.metal)
	_hline(img, 0, 29, 32, C.metalL)
	_outline(img, C.outline)
	_save("icon_siding", img)

	# boss: czaszka z czerwonymi oczami
	img = _new(32, 32)
	_circle(img, 16, 13, 10, C.white)
	_rect(img, 10, 20, 12, 7, C.white)
	_circle(img, 12, 13, 3, C.black)
	_circle(img, 20, 13, 3, C.black)
	_px(img, 12, 13, C.red)
	_px(img, 20, 13, C.red)
	_rect(img, 15, 17, 2, 3, C.black)
	for x in range(11, 22, 2):
		_vline(img, x, 23, 4, C.black)
	_outline(img, C.outline)
	_save("icon_boss", img)

	# radio
	img = _new(32, 32)
	_rect(img, 3, 10, 26, 18, C.wood)
	_rect(img, 4, 11, 24, 16, C.woodL)
	_circle(img, 11, 19, 5, C.dark)
	for k in range(-4, 5, 2):
		_hline(img, 7, 19 + k, 9, C.wood)
	_rect(img, 19, 14, 7, 4, C.glass)
	_vline(img, 22, 14, 4, C.red)
	_circle(img, 20, 23, 1, C.metalL)
	_circle(img, 25, 23, 1, C.metalL)
	_vline(img, 24, 1, 9, C.metalL)
	_px(img, 24, 0, C.red)
	_outline(img, C.outline)
	_save("icon_radio", img)


# ---------- MIEJSCA ----------

func _places() -> void:
	# osiedle 150x80: płot, domki, ogródki, wiatrak
	var img := _new(150, 80)
	for hx in [[8, 40, 34], [56, 30, 40], [106, 38, 30]]:
		var x: int = hx[0]
		var top: int = hx[1]
		var w: int = hx[2]
		_rect(img, x, top, w, 72 - top, C.wall if x != 56 else C.wallD)
		for y in range(top + 4, 72, 4):
			_hline(img, x, y, w, C.wallD if x != 56 else C.sandD)
		for r in 10:
			_rect(img, x + w / 2 - r * w / 20 - 2, top - 10 + r, r * w / 10 + 4, 1, C.roof if r % 3 else C.roofD)
		_rect(img, x + w / 2 - 3, 60, 7, 12, C.wood)
		_rect(img, x + 4, top + 8, 6, 6, C.glass)
		_rect(img, x + w - 10, top + 8, 6, 6, C.glass)
		_px(img, x + 5, top + 9, C.glassL)
	# wiatrak
	_vline(img, 98, 12, 50, C.metalD)
	_vline(img, 99, 12, 50, C.metal)
	for k in 4:
		var ang := k * PI / 2.0 + 0.4
		for d in 14:
			_px(img, 99 + int(round(cos(ang) * d)), 12 + int(round(sin(ang) * d)), C.metalL)
	# ogródek i płot
	_rect(img, 0, 72, 150, 8, C.green)
	for x in range(2, 150, 6):
		_circle(img, x, 72, 2, C.greenL)
	for x in range(0, 150, 5):
		_vline(img, x, 66, 10, C.woodL)
	_hline(img, 0, 69, 150, C.wood)
	_hline(img, 0, 73, 150, C.wood)
	_outline(img, C.outline)
	_save("place_settlement", img)

	# baza wojskowa 190x96: bunkier, wieża strażnicza, siatka, szlaban
	img = _new(190, 96)
	_rect(img, 20, 50, 110, 46, C.concreteD) # bunkier
	_rect(img, 14, 44, 122, 8, C.concrete)
	_hline(img, 14, 44, 122, C.concreteL)
	for x in range(24, 128, 14):
		_rect(img, x, 58, 8, 3, C.black)
	_rect(img, 62, 66, 26, 30, C.oliveD)
	_rect(img, 64, 68, 22, 28, C.olive)
	_vline(img, 75, 68, 28, C.oliveD)
	_rect(img, 66, 54, 18, 8, C.yellow)
	for x in [69, 74, 79]:
		_rect(img, x, 55, 2, 6, C.black)
	_rect(img, 150, 10, 26, 10, C.olive) # wieża
	_rect(img, 148, 6, 30, 4, C.oliveD)
	_rect(img, 154, 12, 18, 5, C.black)
	for lx in [152, 172]:
		_vline(img, lx, 20, 76, C.metalD)
	for y in range(26, 96, 14):
		for i in 20:
			_px(img, 152 + i, y + i / 3, C.metal)
	_vline(img, 140, 30, 66, C.metal) # siatka
	_vline(img, 188, 30, 66, C.metal)
	for x in range(140, 190, 4):
		for y in range(34, 96, 4):
			_px(img, x + (y / 4) % 2 * 2, y, C.metalL)
	for x in range(0, 14, 3):
		_vline(img, x, 60, 36, C.metalD)
	_rect(img, 2, 84, 16, 3, C.red) # zapory
	_rect(img, 6, 84, 4, 3, C.white)
	_outline(img, C.outline)
	_save("place_base", img)

	# bocznica 130x70: porzucony wagon na krótkim torze, kozioł oporowy
	img = _new(130, 70)
	_rect(img, 0, 64, 130, 3, C.metal)
	_hline(img, 0, 64, 130, C.shine)
	for x in range(2, 130, 10):
		_rect(img, x, 67, 6, 3, C.wood)
	_rect(img, 10, 18, 96, 34, C.rust)
	for y in range(22, 52, 5):
		_hline(img, 10, y, 96, C.rustD)
	for i in 50:
		_px(img, rng.randi_range(10, 105), rng.randi_range(18, 51), C.rustL)
	_rect(img, 8, 14, 100, 5, C.metalD)
	_rect(img, 44, 26, 26, 24, C.dark)
	_rect(img, 46, 28, 22, 22, C.black)
	_rect(img, 10, 52, 96, 4, C.dark)
	for wx in [24, 40, 76, 92]:
		_circle(img, wx, 59, 5, C.metalD)
		_circle(img, wx, 59, 2, C.metal)
	_rect(img, 114, 46, 10, 18, C.wood) # kozioł oporowy
	_rect(img, 112, 46, 14, 4, C.red)
	_hline(img, 112, 47, 14, C.white)
	_outline(img, C.outline)
	_save("place_siding", img)

	# miasto bossa 230x130: wieżowce, czerwona łuna, krzyż ostrzegawczy
	img = _new(230, 130)
	var towers := [[6, 44, 34], [44, 8, 40], [90, 30, 30], [124, 0, 46], [176, 36, 26], [204, 56, 24]]
	for t in towers:
		var x: int = t[0]
		var top: int = t[1]
		var w: int = t[2]
		_rect(img, x, top, w, 130 - top, C.concreteD)
		_vline(img, x, top, 130 - top, C.concrete)
		for wy in range(top + 8, 122, 8):
			for wx in range(x + 4, x + w - 5, 6):
				var r := rng.randf()
				if r < 0.25:
					_rect(img, wx, wy, 3, 4, C.red)
				elif r < 0.75:
					_rect(img, wx, wy, 3, 4, C.black)
		for i in w:
			var d := rng.randi_range(0, 3)
			if (i / 4) % 3 == 0:
				d += rng.randi_range(3, 10)
			if d > 0:
				_rect(img, x + i, top, 1, d, Color(0, 0, 0, 0))
	_vline(img, 146, 0, 2, C.red)
	_rect(img, 0, 122, 230, 8, C.redD)
	for x in range(0, 230, 7):
		_px(img, x, 121, C.red)
	_outline(img, C.outline)
	_save("place_boss", img)


# ---------- WAGONY (124x64 jak wagon pasażerski) ----------

func _undercarriage(img: Image) -> void:
	_rect(img, 3, 48, 118, 4, C.dark)
	_hline(img, 3, 48, 118, C.metalD)
	_rect(img, 0, 45, 3, 4, C.metalD)
	_rect(img, 121, 45, 3, 4, C.metalD)
	for bx in [16, 88]:
		_rect(img, bx, 52, 20, 3, C.metalD)
		for wx in [bx + 3, bx + 17]:
			_circle(img, wx, 57, 6, C.dark)
			_circle(img, wx, 57, 4, C.metal)
			_circle(img, wx, 57, 1, C.metalL)


func _cars() -> void:
	# wagon bojowy: platforma z workami z piaskiem i dwiema podstawami na działka
	var img := _new(124, 64)
	_rect(img, 3, 36, 118, 12, C.metalD)
	_hline(img, 3, 36, 118, C.metal)
	for x in range(6, 120, 10):
		_px(img, x, 41, C.metalL)
	for row in 3:
		var y := 30 - row * 6
		var off := (row % 2) * 6
		for x in range(4 + off, 118, 12):
			if row == 2 and x > 30 and x < 92:
				continue
			_ellipse(img, x + 5, y + 3, 5, 3, C.sand)
			_hline(img, x + 2, y + 1, 6, Color("c8b48a"))
			_hline(img, x + 2, y + 5, 6, C.sandD)
	_rect(img, 54, 4, 16, 12, C.olive) # skrzynia z amunicją
	_rect(img, 54, 4, 16, 2, C.oliveL)
	_rect(img, 59, 8, 6, 3, C.yellow)
	_undercarriage(img)
	_outline(img, C.outline)
	_save("car_combat", img)

	# wagon pancerny: stalowe blachy z nitami i szczeliny strzelnicze
	img = _new(124, 64)
	_rect(img, 2, 6, 120, 42, C.metal)
	_rect(img, 4, 4, 116, 3, C.metalL)
	_hline(img, 2, 6, 120, C.shine)
	for bx in range(2, 122, 24):
		_vline(img, bx, 6, 42, C.metalD)
		for y in range(9, 46, 6):
			_px(img, bx + 2, y, C.shine)
			_px(img, bx + 21, y, C.shine)
	for sx in [14, 50, 86]:
		_rect(img, sx, 20, 20, 3, C.black)
	_rect(img, 2, 32, 120, 4, C.rustD)
	_hline(img, 2, 32, 120, C.rust)
	for i in 40:
		_px(img, rng.randi_range(4, 118), rng.randi_range(8, 46), C.rust)
	_undercarriage(img)
	_outline(img, C.outline)
	_save("car_armored", img)


# ---------- PRZEDMIOTY (16x16) i postać w stroju ----------

func _items() -> void:
	# strój przeciwradiacyjny
	var img := _new(16, 16)
	_circle(img, 8, 4, 3, C.yellow)
	_rect(img, 6, 3, 5, 3, C.glassD)
	_px(img, 7, 3, C.glassL)
	_rect(img, 4, 7, 9, 6, C.yellow)
	_vline(img, 4, 7, 6, C.yellowD)
	_rect(img, 2, 8, 2, 5, C.yellow)
	_rect(img, 13, 8, 2, 5, C.yellow)
	_rect(img, 5, 13, 3, 3, C.yellowD)
	_rect(img, 9, 13, 3, 3, C.yellowD)
	_rect(img, 7, 9, 3, 2, C.black)
	_outline(img, C.outline)
	_save("item_suit", img)

	# apteczka
	img = _new(16, 16)
	_rect(img, 1, 4, 14, 10, C.white)
	_rect(img, 5, 2, 6, 3, C.metal)
	_rect(img, 6, 6, 4, 6, C.red)
	_rect(img, 4, 8, 8, 2, C.red)
	_hline(img, 1, 13, 14, C.wallD)
	_outline(img, C.outline)
	_save("item_medkit", img)

	# zestaw naprawczy: klucz i blacha
	img = _new(16, 16)
	_rect(img, 1, 8, 10, 7, C.metal)
	for x in [2, 9]:
		_px(img, x, 9, C.shine)
		_px(img, x, 13, C.shine)
	for i in 10:
		_rect(img, 4 + i, 11 - i, 2, 2, C.metalL)
	_circle(img, 13, 2, 2, C.metalL)
	_px(img, 13, 1, Color(0, 0, 0, 0))
	_px(img, 14, 1, Color(0, 0, 0, 0))
	_outline(img, C.outline)
	_save("item_repair", img)

	# pasażer w stroju (14x24, jak person_*.png)
	img = _new(14, 24)
	_rect(img, 3, 10, 9, 8, C.yellow)
	_vline(img, 3, 10, 8, C.yellowD)
	_rect(img, 4, 18, 3, 6, C.yellowD)
	_rect(img, 8, 18, 3, 6, C.yellowD)
	_hline(img, 3, 23, 4, C.black)
	_hline(img, 8, 23, 4, C.black)
	_rect(img, 12, 11, 2, 6, C.yellowD)
	_circle(img, 7, 5, 4, C.yellow)
	_rect(img, 7, 3, 5, 4, C.glassD)
	_px(img, 8, 3, C.glassL)
	_rect(img, 4, 13, 3, 3, C.black)
	_px(img, 5, 14, C.yellow)
	_outline(img, C.outline)
	_save("person_suit", img)
