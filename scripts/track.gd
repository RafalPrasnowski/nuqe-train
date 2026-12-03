extends Node2D
## Tory rysowane w "świecie" (przewijają się razem z ziemią): pień do rozjazdu,
## a za punktem rozjazdu trzy odnogi - górna (w głąb), środkowa (prosto) i dolna (ku nam).
## Krajobraz ma dwa takie węzły: tylny (pień + górna i środkowa odnoga) i przedni (dolna odnoga),
## żeby budynek przy dolnej odnodze zasłaniał pozostałe, a nie odwrotnie.

const RAILS_TEX := preload("res://assets/sprites/tile_rails.png")
const VIEW_W := 640
const STRIP := 2
## Przesunięcie odnogi względem pnia (piksele): 0 = górna, 1 = środkowa, 2 = dolna.
const BRANCH_DY := [-16.0, 0.0, 18.0]
const CURVE_LEN := 150.0

var land: Node2D                 # krajobraz (daje "distance")
var draw_trunk := true
var branches: Array[int] = []    # które odnogi rysuje ten węzeł
var fork_x := INF                # punkt rozjazdu w świecie (INF = brak rozjazdu)


## Przesunięcie pionowe odnogi b w punkcie świata wx.
static func branch_offset(wx: float, fork: float, b: int) -> float:
	if b < 0 or wx <= fork:
		return 0.0
	var t := clampf((wx - fork) / CURVE_LEN, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return roundf(BRANCH_DY[b] * t)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var dist := int(roundf(land.distance))
	var top := GameState.RAIL_Y - 2.0
	var h := RAILS_TEX.get_height()
	var tw := RAILS_TEX.get_width()
	# pień: jednym kawałkiem do punktu rozjazdu
	var trunk_end := VIEW_W if fork_x == INF else clampi(int(fork_x) - dist, 0, VIEW_W)
	if draw_trunk and trunk_end > 0:
		var x := 0
		while x < trunk_end:
			var u := posmod(x + dist, tw)
			var w := mini(tw - u, trunk_end - x)
			draw_texture_rect_region(RAILS_TEX, Rect2(x, top, w, h), Rect2(u, 0, w, h))
			x += w
	if fork_x == INF:
		return
	# odnogi: wąskimi paskami, każdy na swojej wysokości
	var x := trunk_end - posmod(trunk_end + dist, STRIP)
	while x < VIEW_W:
		var wx := x + dist
		var u := posmod(wx, tw)
		for b in branches:
			var dy := branch_offset(wx, fork_x, b)
			var src_x := mini(u, tw - STRIP)
			draw_texture_rect_region(RAILS_TEX, Rect2(x, top + dy, STRIP, h), Rect2(src_x, 0, STRIP, h))
		x += STRIP
