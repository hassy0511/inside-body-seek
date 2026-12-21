extends "res://src/ui/flow_screen.gd"
## みちの ちず：場面と 場面の あいだに 出る（とおりみちの あと、ふつうの 場面は あとの はなしの あと）。
## 患者の からだの地図に 入口から さいごの 場所までの みち 全体を えがき、とおった ところに しるし。
## 「いま ここ」（おえた 場所）から「つぎは ここ」（つぎの 場所）へ ミクロごうが みちに そって 動く（見せるだけ）。
## 右には とおる 場所の ならび（route_line.gd）と ピコの ひとこと（EpisodeDB.hop_say）。ボタン 1 つで 進む。
## from ＝ -1 は 入口（遊びなおしで「とおりみちを とばす」を えらんだ とき：入口から さいしょの ふつうの 場面へ）。
## - ボタンは はじめから 押せて フォーカスが ある。動きの とちゅうでも よい。時間で 勝手に 進まない
## - とおる 遊びの けっか（A5）が ある 場面の あとは、おえた 場所の 点の よこに スタンプ（D1。コードで 描く まるい しるし：
##   なみ／しずく。いちばん よい tier 3 は あかるく ひかる）。ことばは 地図に 出さず、右の ならびの その 場所の 下（route_line の
##   スタンプの 段）。いま おえた けっかが はじめて・前より よい ときは 地図の しるしと ならびの ふだが いっしょに ぽんと おちて
##   音（stamp）。いま おえた けっかが 無い とき（つづきから）は のこって いる いちばん よい けっかを 音 なしで。
##   しょくどうの ふだは バリアの しるし（とった かず）と いちばん よい 点も（route_line の stamp_best）
## - 地図の 上の ふだは「つぎは ここ」だけ（いまの 場所は 船が 言う。前は「いま ここ」・スタンプの ことば・「つぎは ここ」が
##   150 px に かさなり、船が「いま ここ」の さいごの 字を かくした）。スタンプの しるしは ふだ・とまった 船・つぎの 輪・
##   ほかの 点に かからない 向きに 置く（stamp_center）。テストは tag_problems() で 見る
## - つぎの 場所が 2 だんめ いじょう：とおる 場所の ならびの つぎの 場所の 下に だんの しるし（route_line の pips）、
##   ピコの ひとことに その だんの 新しい こと（EpisodeDB.hop_say の twist）

signal finished

const BodyMap := preload("res://src/ui/body_map.gd")
const RouteLine := preload("res://src/ui/route_line.gd")
const Journey := preload("res://src/ui/journey.gd")
## ピコの ふきだしの 文：28 px、幅 430、5 行まで（テストが 本物の フォントで はかる）
const SAY_SIZE := 28
const SAY_WIDTH := 430.0
const SAY_LINES := 5
const MAP_POS := Vector2(0, 34)
const MAP_SIZE := Vector2(560, 560)
const PANEL_X := 600.0
const ROW_POS := Vector2(600, 34)
const ROW_SIZE := Vector2(580, 200)
const ROW_STAMP_H := 228.0   # スタンプの 段が ある ときの ならびの 高さ
const BUBBLE_POS := Vector2(600, 250)
const BUBBLE_GAP := 4.0      # ならびの 下から ふきだしまで（スタンプの 段が ある とき。5 行の ふきだしが 主ボタンの 上に 入る）
const BUBBLE_W := 580.0
const SPEED := 150.0        # ミクロごうの 速さ（px／秒）
const SMALL := 0.5
const YELLOW := Color(1.0, 0.86, 0.35)
const BLUE := Color(0.3, 0.62, 0.9)

var ep: Dictionary
var from := -1
var to := 0
var trip: Dictionary = {}
var button: Button
var line: Control             # route_line（テストが 見る）
var say_text := ""
var _map: BodyMap
var _fx: Control
var ship_rect := Rect2()   # さいごに 描いた 船の 箱（_fx の 中の 座標。テストが 見る）
var _bubble: PanelContainer
var _all := PackedVector2Array()    # みち 全体（入れ物の 中の 座標）
var _hop := PackedVector2Array()    # いまから 動く ところ（from → to）
var _done_i := 0                    # _all の 中で ここまでは とおった
var _next_chip: PanelContainer
var _row: PanelContainer
var _t := 0.0
var _frozen := false
var _heading := 0.0
var _flip := 1.0
## スタンプ（無ければ 空）：{"kind", "tier", "value"}。stamp_fresh ＝ いま おえた けっか。stamp_loud ＝ はじめて・前より よい（音と ぽん）
var stamp: Dictionary = {}
var stamp_fresh := false
var stamp_loud := false
var stamp_label: Label = null   # スタンプの ことば（ならびの ふだの 中。テストが 見る）
var _stamp_tex: Texture2D = null   # スタンプの 絵（stamp_pass_*。無ければ コードの しるし。draw の 中で load しない）
var _stamp_rim: Texture2D = null   # スタンプの 絵の 形（白）。地図の しるしの こい ふちに 使う（RouteLine.stamp_rim。絵が 無ければ null）
var _stamp_played := false
const STAMP_R := 18.0          # 地図の 上の しるしの 半径（ふちを 入れて 約 40 px。前は 30 ＋ ことばの ふだ）
const STAMP_AT := 0.35         # ぽんと おちる 時刻（秒）


static func say_fits(text: String) -> bool:
	return lines_of(text, SAY_SIZE, SAY_WIDTH) <= SAY_LINES


func setup(e: Dictionary, from_scene: int, to_scene: int) -> void:
	ep = e
	from = from_scene
	to = to_scene
	trip = EpisodeDB.trip(ep)
	say_text = EpisodeDB.hop_say(ep, from, to)
	var lp: Dictionary = Game.last_pass
	if from >= 0 and not lp.is_empty() and int(lp.get("scene", -9)) == from:
		stamp = lp["result"]
		stamp_fresh = true
		stamp_loud = bool(lp.get("better", false))
	elif from >= 0:
		stamp = SaveData.pass_best(ep.get("id", ""), from)


func _ready() -> void:
	var box := make_stage(Color(0.93, 0.95, 1.0))
	add_heading("みちの ちず")
	_map = BodyMap.new()
	_map.setup(ep["patient"], MAP_SIZE)
	_map.position = MAP_POS
	box.add_child(_map)
	_build_paths()
	if not stamp.is_empty():
		_stamp_tex = RouteLine.stamp_art(String(stamp.get("kind", "")), int(stamp.get("tier", 1)))
		_stamp_rim = RouteLine.stamp_rim(_stamp_tex)
	_fx = Control.new()
	_fx.position = MAP_POS
	_fx.size = MAP_SIZE
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	box.add_child(_fx)
	# 地図の 上の ふだ：「つぎは ここ」だけ。点の みぎ（とまった 船は 点の 上に うかぶ）
	_next_chip = _chip("つぎは ここ", BLUE, BLUE.darkened(0.3), Color.WHITE)
	box.add_child(_next_chip)
	# 船（_fx）は「つぎは ここ」の ふだより 上に 描く
	box.move_child(_fx, _next_chip.get_index())
	_place_chips()
	if not stamp.is_empty() and not stamp_loud:
		_stamp_played = true
	# 右上：とおる 場所の ならび
	var row := PanelContainer.new()
	_row = row
	row.position = ROW_POS
	row.size = Vector2(ROW_SIZE.x, ROW_STAMP_H if not stamp.is_empty() else ROW_SIZE.y)
	row.add_theme_stylebox_override("panel", T.rounded(Color.WHITE, 26, 5, (EpisodeDB.speaker(ep["patient"])["color"] as Color)))
	box.add_child(row)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	row.add_child(rv)
	var who: String = EpisodeDB.speaker(ep["patient"])["name"]
	rv.add_child(T.label("%sの からだの なかの みち" % who, 20, (EpisodeDB.speaker(ep["patient"])["color"] as Color).darkened(0.5)))
	line = RouteLine.new()
	# とばした ときは 入口が「いま ここ」（地図の ふだと そろえる。入口が さいしょの 場所の ときだけ ならびに ある）
	var stops := EpisodeDB.stops(ep)
	var cur := from
	if from < 0 and not stops.is_empty() and stops[0] == trip.get("entry", ""):
		cur = 0
	line.pips = EpisodeDB.hop_step(ep, to)
	if not stamp.is_empty() and from >= 0:
		# おえた 場所の 下に スタンプの ふだ（ことばは ここ）
		line.stamp_row = true
		line.stamp = stamp
		line.stamp_at = from
		# しょくどう：いちばん よい 点（いま おえた けっかが いちばんで なくても、のこって いる いちばんを 出す）
		if String(stamp.get("kind", "")) == "wave":
			var best := SaveData.pass_best(ep.get("id", ""), from)
			line.stamp_best = maxi(int(stamp.get("value", 0)), int(best.get("value", 0)))
	line.setup(stops, cur, to, ROW_SIZE.x - 44.0)
	rv.add_child(line)
	stamp_label = line.stamp_word
	if line.stamp_box != null and stamp_loud:
		line.stamp_box.visible = false   # 地図の しるしと いっしょに ぽんと 出る（_process）
	# 右なか：ピコの ひとこと
	_bubble = PanelContainer.new()
	_bubble.position = bubble_pos()
	_bubble.size = Vector2(BUBBLE_W, 0)
	_bubble.add_theme_stylebox_override("panel", T.slice("bubble_talk_pico_9", T.rounded(Color.WHITE, 30, 6, EpisodeDB.PICO["color"])))
	box.add_child(_bubble)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	_bubble.add_child(bh)
	var pico := T.portrait("pico", "happy", Vector2(90, 90), EpisodeDB.PICO["color"])
	pico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(pico)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 2)
	bh.add_child(tv)
	tv.add_child(T.label(EpisodeDB.PICO["name"], 18, Color(0.3, 0.5, 0.75)))
	var say := T.body(say_text, SAY_SIZE)
	say.custom_minimum_size = Vector2(SAY_WIDTH, 0)
	tv.add_child(say)
	# 右下：ボタン（はじめから 押せる）
	button = T.button("しゅっぱつ！ ▶", 32)
	button.position = Vector2(810, 548)
	button.size = Vector2(370, 82)
	T.colored_button(button, T.YELLOW, T.YELLOW_DARK)
	for side in ["left", "right", "top", "bottom"]:
		button.set("focus_neighbor_" + side, NodePath("."))
	button.pressed.connect(func():
		if not locked():
			Sfx.play("click")
			finished.emit())
	box.add_child(button)
	set_focus(button)
	lock()


## 地図の 上の みち（入れ物の 中の 座標）
func _build_paths() -> void:
	var pts: PackedVector2Array = trip.get("points", PackedVector2Array())
	var at: Dictionary = trip.get("at", {})
	for p in pts:
		_all.append(_map.to_local_pos(p))
	if _all.is_empty():
		_all.append(MAP_SIZE * 0.5)   # データの まちがい（validate() が 止める）。それでも 画面は 出す
	var a: int = clampi(at.get(from, 0), 0, _all.size() - 1)
	var b: int = clampi(at.get(to, _all.size() - 1), a, _all.size() - 1)
	_done_i = a
	_hop = _all.slice(a, b + 1)
	if _hop.size() < 1:
		_hop.append(_all[a])


## いまの 点（おえた 場所 か 入口）と つぎの 点
func now_point() -> Vector2:
	return _hop[0]


func next_point() -> Vector2:
	return _hop[_hop.size() - 1]


## ミクロごうの 動く みち（テストが 見る）
func hop_points() -> PackedVector2Array:
	return _hop


## ふきだしの 位置：ならびの 下（スタンプの 段が ある ときは その ぶん 下）
func bubble_pos() -> Vector2:
	return Vector2(BUBBLE_POS.x, maxf(BUBBLE_POS.y, ROW_POS.y + _row.size.y + BUBBLE_GAP))


func _travel() -> float:
	return maxf(0.8, Journey._length(_hop) / SPEED)


## 動きが おわる 時刻（0.4 秒 まって から 動く）
func rest_time() -> float:
	return 0.4 + _travel() + 0.3


## 撮影用：動きを frac（0〜1）の 所で 止める
func freeze_at(frac: float) -> void:
	_frozen = true
	_t = clampf(frac, 0.0, 1.0) * rest_time()
	_fx.queue_redraw()


func _process(delta: float) -> void:
	super(delta)
	if not _frozen:
		_t += delta
	if not _stamp_played and _t >= STAMP_AT:
		_stamp_played = true
		Sfx.play("stamp")
	if stamp_loud and line != null and line.stamp_box != null:
		var k := stamp_pop()
		line.stamp_box.visible = k > 0.0
		line.stamp_box.scale = Vector2.ONE * maxf(k, 0.01)
	_fx.queue_redraw()


## ぽんと おちる 大きさ（0 ＝ まだ 出ない。おおきく → すこし ちいさく → 1）
func stamp_pop() -> float:
	if not stamp_loud:
		return 1.0
	var u := clampf((_t - (STAMP_AT - 0.25)) / 0.4, 0.0, 1.0)
	if u <= 0.0:
		return 0.0
	return 1.0 + 0.7 * (1.0 - u) * (1.0 - u) - 0.12 * sin(u * PI)


## スタンプの しるしの 外の 半径（ふちの 外まで。段が 上がるほど 大きい：段 1 は 1.13 倍・段 2 は 1.27 倍・段 3 は 1.42 倍。
## 絵が あっても 無くても 同じ：RouteLine.stamp_reach）
func stamp_outer() -> float:
	return RouteLine.stamp_reach(STAMP_R, int(stamp.get("tier", 1)), true)


## スタンプの まんなか（地図の 中の 座標）：おえた 場所の 点の まわりで、「つぎは ここ」の ふだ・とまった 船・つぎの 輪・
## ほかの 場所の 点に かからず、地図の 中に 入る 向き（ひだり → みぎ → ななめ … の 順に さがす）
func stamp_center() -> Vector2:
	var p := now_point()
	var ro := stamp_outer()
	var d := 13.0 + ro + 6.0
	var keep := _stamp_obstacles()
	var area := Rect2(Vector2.ZERO, MAP_SIZE).grow(-6.0)
	# まず 体の 上（しるしの まん中が 体の 形の 中）の 場所だけ、だめなら どこでも（前は 体の 外の はいけいに おちて、
	# 2 話の 口では 耳の よこに はなれた 点に 見えた）
	for need_body in [true, false]:
		for deg: float in [180.0, 0.0, 215.0, 325.0, 145.0, 35.0, 250.0, 290.0, 110.0, 70.0]:
			for far: float in [1.0, 1.35, 1.7, 2.1]:
				var c := p + Vector2.from_angle(deg_to_rad(deg)) * d * far
				var r := Rect2(c - Vector2(ro, ro), Vector2(ro, ro) * 2.0)
				if not area.encloses(r) or (need_body and not on_body(c)):
					continue
				var ok := true
				for o in keep:
					if r.grow(4.0).intersects(o):
						ok = false
						break
				if ok:
					return c
	return p + Vector2(-d, 0)


## 地図の 中の 点が 体の 形の 中か（からだの地図の 体の 配置は 4 人 同じ：body_map.gd の draw_body の 頭・首・服・足。
## 絵の 地図も 同じ 配置で 描く 約束）。うでは 細いので 入れない
func on_body(local: Vector2) -> bool:
	var ir := _map.image_rect()
	var n := (local - ir.position) / ir.size   # 地図の 中の 座標（_map の 中）→ 体の 絵の 0〜1
	var head := Vector2(0.5, 0.153)
	var rad := 0.164 * 0.9   # 頭の 半径（幅の わり。ふちの 線の 内がわ）
	var dv := Vector2(n.x - head.x, (n.y - head.y) * ir.size.y / ir.size.x)
	if dv.length() < rad:
		return true
	for b: Rect2 in [Rect2(0.462, 0.25, 0.076, 0.058), Rect2(0.30, 0.305, 0.40, 0.41), Rect2(0.36, 0.70, 0.28, 0.25)]:
		if b.has_point(n):
			return true
	return false


## スタンプが よける もの（地図の 中の 座標）：「つぎは ここ」の ふだ・とまった 船・つぎの 輪・場面の 点（おえた 点 ふくむ）
func _stamp_obstacles() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _next_chip != null:
		out.append(Rect2(_next_chip.position - MAP_POS, _next_chip.get_combined_minimum_size()))
	out.append(rest_ship_rect())
	out.append(Rect2(next_point() - Vector2(30, 30), Vector2(60, 60)))
	var at: Dictionary = trip.get("at", {})
	for i in ep["scenes"].size():
		if at.has(i) and at[i] < _all.size():
			out.append(Rect2(_all[at[i]] - Vector2(14, 14), Vector2(28, 28)))
	if from < 0:
		out.append(Rect2(now_point() - Vector2(20, 20), Vector2(40, 40)))
	return out


## とまった 船の 箱（地図の 中の 座標。ゆれの ぶん 上下に 2 px ひろい）
func rest_ship_rect() -> Rect2:
	var side := Journey.SHIP_PIC * SMALL
	var pos := next_point() + ship_off()
	return Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)).grow_individual(0, 2, 0, 2)


## スタンプの 四角（地図の しるし。画面の 座標。テストが はみ出し・重なりを 見る）
func stamp_rect() -> Rect2:
	if stamp.is_empty():
		return Rect2()
	var c := stamp_center() + MAP_POS
	var ro := stamp_outer()
	return Rect2(c - Vector2(ro, ro), Vector2(ro, ro) * 2.0)


func _draw_stamp() -> void:
	if stamp.is_empty():
		return
	var k := stamp_pop()
	if k <= 0.0:
		return
	RouteLine.draw_stamp_mark(_fx, stamp_center(), STAMP_R * k, String(stamp.get("kind", "")), int(stamp["tier"]), _t, true, _stamp_tex, _stamp_rim)


func _chip(text: String, bg: Color, border: Color, ink: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := T.rounded(bg, 18, 3, border)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(T.label(text, 22, ink))
	return p


func _place_chips() -> void:
	var c := _next_chip
	var pt := next_point() + MAP_POS
	c.size = Vector2.ZERO
	var cs := c.get_combined_minimum_size()
	var gap := maxf(30.0, Journey.chip_gap())
	var x := pt.x + gap
	if x + cs.x > MAP_POS.x + MAP_SIZE.x - 8.0:
		x = pt.x - gap - cs.x   # みぎに 入らなければ ひだり
	x = clampf(x, MAP_POS.x + 8.0, MAP_POS.x + MAP_SIZE.x - cs.x - 8.0)
	c.position = Vector2(x, pt.y - cs.y * 0.5)


# ---------------------------------------------------------------- えがく
func _draw_fx() -> void:
	var dark := Color(0.35, 0.25, 0.3)
	var f := Journey._ease(clampf((_t - 0.4) / _travel(), 0.0, 1.0))
	# みち 全体（点線）、とおった ところ（きいろ）、いま 動く ところ（きいろが のびる）
	if _all.size() >= 2:
		_dotted(_all)
		var passed := _all.slice(0, _done_i + 1)
		if passed.size() >= 2:
			_fx.draw_polyline(passed, dark, 13, true)
			_fx.draw_polyline(passed, YELLOW, 8, true)
		if _hop.size() >= 2 and f > 0.0:
			var part := Journey._part(_hop, f)
			if part.size() >= 2:
				_fx.draw_polyline(part, dark, 13, true)
				_fx.draw_polyline(part, YELLOW, 8, true)
	# 場面の 場所の しるし（とおった：きいろ、いま：きいろの 二重、つぎ：あおの 輪が ひかる、まだ：しろ）
	var at: Dictionary = trip.get("at", {})
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	for i in ep["scenes"].size():
		if not at.has(i) or at[i] >= _all.size():
			continue
		var p: Vector2 = _all[at[i]]
		var col := Color(1, 1, 1, 0.95)
		if (from >= 0 and i <= from) or (from < 0 and i < to):
			col = YELLOW
		_fx.draw_circle(p, 13.0, dark)
		_fx.draw_circle(p, 9.0, col)
	if from < 0:
		# 入口の 点
		_fx.draw_arc(now_point(), 16.0, 0, TAU, 32, dark, 6, true)
		_fx.draw_arc(now_point(), 16.0, 0, TAU, 32, YELLOW, 3, true)
	# ミクロごう：みちの 少し 上を とぶ（SHIP_OFF。とまった とき「つぎは ここ」の あおい 輪と 左右の ふだを ふさがない）
	var pos := Journey._at(_hop, f) + ship_off()
	var moving := f > 0.0 and f < 1.0
	if moving and _hop.size() >= 2:
		var ahead := Journey._at(_hop, minf(f + 0.02, 1.0)) - pos
		if ahead.length() > 0.01:
			if absf(ahead.x) > 0.15:
				_flip = 1.0 if ahead.x > 0.0 else -1.0
			var target := clampf(atan2(ahead.y, absf(ahead.x)), -1.2, 1.2) * _flip
			_heading = lerp_angle(_heading, target, 0.25)
	else:
		_heading = lerp_angle(_heading, 0.0, 0.12)
		pos.y += sin(_t * 3.0) * 1.5
	_draw_stamp()
	_fx.draw_circle(pos, Journey.glow_r(SMALL), Journey.glow_color())
	Journey.draw_ship(_fx, pos, SMALL, _heading, _flip, _t, moving)
	var side := Journey.SHIP_PIC * SMALL
	ship_rect = Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side))
	# つぎの 場所の あおい 輪は 船の 上に 描く（とおる ときも かくれない）
	if at.has(to) and at[to] < _all.size():
		var np: Vector2 = _all[at[to]]
		_fx.draw_arc(np, 20.0 + 6.0 * pulse, 0, TAU, 40, dark, 7, true)
		_fx.draw_arc(np, 20.0 + 6.0 * pulse, 0, TAU, 40, BLUE, 4, true)


## 船を みちから ずらす ぶん（船の 絵の とき。上へ 船の 1 辺の 0.75 倍：点の 上に うかぶ。
## 左右の ふだは 点から Journey.chip_gap() はなれて いるので、船の はばの 中には 来ない）
const SHIP_OFF := Vector2(0.0, -0.75)
static func ship_off() -> Vector2:
	if Journey.ship_art("ship_side") == null:
		return Vector2.ZERO
	return SHIP_OFF * Journey.SHIP_PIC * SMALL


func _dotted(p: PackedVector2Array) -> void:
	var total := Journey._length(p)
	var d := 0.0
	while d <= total:
		var q := Journey._at(p, d / maxf(total, 0.001))
		_fx.draw_circle(q, 5.5, Color(0.35, 0.25, 0.3))
		_fx.draw_circle(q, 3.5, Color(1, 1, 1, 0.95))
		d += 16.0


## はみ出しの 説明（無ければ ""）：ふきだしが ボタンに かからない・ならびが 箱に 入る・道と ふだが 地図の 中
func overflow() -> String:
	var bh := _bubble.get_combined_minimum_size().y
	if bubble_pos().y + bh > button.position.y - 8.0:
		return "ふきだしが 高い（%.0f px）" % bh
	var rh: float = line.get_parent().get_parent().get_combined_minimum_size().y
	if rh > _row.size.y:
		return "とおる 場所の ならびが 高い（%.0f px）" % rh
	if not line.fits():
		return "とおる 場所の 名前が ならびに 入らない"
	var area := Rect2(Vector2.ZERO, MAP_SIZE).grow(-10.0)
	for p in _all:
		if not area.has_point(p):
			return "道の 点 %s が 地図の 外" % p
	return tag_problems()


## ふだ・しるしが かさならない・わくに つかない（無ければ ""）：
## 地図：「つぎは ここ」の ふだ・スタンプの しるし・とまった 船・つぎの 輪が たがいに かさならず、地図の 中（ふちから 4 px）。
## ならび：「いま ここ」「つぎは ここ」・スタンプの ふだが たがいに かさならず（あいだ 4 px）、わくの 内がわから 12 px
## はなれ（ならびの 箱の 中）、上の ふだは 自分の 点の 上に ある。スタンプの ふだは ならびの 名前に かからない
func tag_problems() -> String:
	var map := Rect2(MAP_POS, MAP_SIZE).grow(-4.0)
	var on_map := {}
	on_map["つぎは ここ"] = Rect2(_next_chip.position, _next_chip.get_combined_minimum_size())
	on_map["とまった 船"] = Rect2(rest_ship_rect().position + MAP_POS, rest_ship_rect().size).grow(-Journey.SHIP_PIC * SMALL * 0.1)
	on_map["つぎの 輪"] = Rect2(next_point() + MAP_POS - Vector2(26, 26), Vector2(52, 52))
	if not stamp.is_empty():
		on_map["スタンプ"] = stamp_rect()
	if not stamp.is_empty() and not on_body(stamp_center()):
		return "地図の スタンプが 体の 外（はいけいの 上。%s）" % stamp_center()
	var names := on_map.keys()
	for i in names.size():
		var a: Rect2 = on_map[names[i]]
		# 船は ゆれの ぶん（とまった 船の 箱）で 見るので、ふちから 4 px で なく 地図の 中に 入れば よい
		if names[i] == "とまった 船" and not Rect2(MAP_POS, MAP_SIZE).encloses(a):
			return "地図の とまった 船が 地図の 外に 出る（%s）" % a
		if names[i] != "とまった 船" and not map.encloses(a):
			return "地図の %s が 地図の ふちに つく・外（%s）" % [names[i], a]
		for j in range(i + 1, names.size()):
			if (names[i] == "つぎの 輪" or names[j] == "つぎの 輪") and ("とまった 船" in [names[i], names[j]]):
				continue   # 船は 輪の 上に うかぶ（_check_journey_overlap が 点を ふさがない ことを 見る）
			if a.intersects(on_map[names[j]]):
				return "地図の %s と %s が かさなる" % [names[i], names[j]]
	# ならび（line の 中の 座標）：ならびの 箱の 中（ならびは わくの 内がわの ふちから 17 px 内がわ：content_margin 22 − ふち 5）
	var rects: Dictionary = line.tag_rects()
	var inner := Rect2(Vector2.ZERO, line.size)
	var keys := rects.keys()
	for i in keys.size():
		var a: Rect2 = rects[keys[i]]
		if not inner.encloses(a):
			return "ならびの %s が わくに ちかい（%s・内がわ %s）" % [keys[i], a, inner]
		for j in range(i + 1, keys.size()):
			if a.grow(2.0).intersects(rects[keys[j]].grow(2.0)):
				return "ならびの %s と %s が かさなる" % [keys[i], keys[j]]
	for pair in [["いま ここ", line.current], ["つぎは ここ", line.next]]:
		if rects.has(pair[0]):
			var a: Rect2 = rects[pair[0]]
			var x: float = line._x(pair[1])
			if x < a.position.x + 8.0 or x > a.end.x - 8.0:
				return "ならびの「%s」が 自分の 点の 上に ない" % pair[0]
	if rects.has("スタンプ"):
		for n in line.names:
			if Rect2(n.position, n.size).intersects(rects["スタンプ"]):
				return "ならびの スタンプが 名前に かかる"
	return ""


func fits() -> bool:
	return overflow() == ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()   # もどる 先は 無い
