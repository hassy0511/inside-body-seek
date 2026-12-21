extends Control
## とおる 場所の ならび（電車の 路線図の ように 左から 右へ）。みちの ちず（hop.gd）・出口の たびの 画面（journey.gd）が 使う。
## カルテの 紙の「とおった みち」は 1 行の inline()（文字 ＋ やじるしの 形）。
## やじるしや しるしは 形で えがく（ブラウザ版の フォントに 無い 字は 四角に 化ける）。
## - current ＝ いま いる 場所（-1 なら なし）、next ＝ つぎの 場所（-1 なら なし）。current より 前と、current と next の あいだは「とおった」（とばす ときに いっきに とおる 所）
## - done ＝ ぜんぶ とおった（出口の 画面）
## - 場所が 1 つで ふだ なし（1 場面の 話の 出口の 画面）は「● くち（口）」の 1 行（single）。幅は 中身の ぶんだけ
## - 上の ふだ（いま ここ／つぎは ここ）は 木の 中に 入れて から 幅を はかって 置く（木の 外では テーマの フォントが 届かず、
##   はかった 幅が 本物より せまく、右はしの「つぎは ここ」が わくに ついた）。2 つが ぶつかる ときは 左右へ はなす
##   （どちらも 自分の 点の 上から はずれない）
## - stamp_row（みちの ちず）：漢字の 下に スタンプの 段。stamp_at の 場所の 下に とおる 遊びの けっかの ふだ
##   （小さい しるし ＋ ことば。ことばは 地図の 上では なく ここに 出す）。しょくどう（kind "wave"）は しるしの つぎに とった
##   バリアの しるし（tier − 1 こ。わの 形）、ことばの あとに つぶの しるしと いちばん よい 点（stamp_best。新しい 文は 足さない）

const T := preload("res://src/ui/ui_theme.gd")
const TAG_H := 34.0           # 上の ふだ（いま ここ／つぎは ここ）の 高さ
const LINE_Y := TAG_H + 24.0  # 線の 高さ（上から）
const PASSED := Color(1.0, 0.8, 0.25)
const NOW := Color(1.0, 0.86, 0.35)
const NEXT := Color(0.3, 0.62, 0.9)
const EDGE := Color(0.35, 0.25, 0.3)
const FUTURE := Color(0.85, 0.85, 0.9)

var places: Array[String] = []
var current := -1
var next := -1
var done := false
var tags := true
var single := false   # 場所 1 つ・ふだ なし：まる と「なまえ（漢字）」を よこに 1 行
## 大きさ（ふだ なしの ときは 小さめ：出口の 画面の すきまに 入れる）
var DOT := 15.0
var NAME_SIZE := 20
var KANJI_SIZE := 18
var _t := 0.0
var names: Array[Label] = []     # 場所の 名前（テストが 見る）
## つぎの 場所の だんの しるし（D2。2〜4 の とき「つぎは ここ」の ふだの 中、字の 右に 小さい まるを その かず。0 なら 出さない。
## setup の 前に 入れる。ならびの 高さは かわらない）
var pips := 0
var pip_box: Control = null     # だんの しるし（テストが 見る）
const PIP_R := 7.5   # だんの しるしの 半径（前の 5 では 小さい しろい てんで、子どもには だんに 見えなかった）
## スタンプの 段（setup の 前に 入れる）。stamp_row ＝ 段の 高さを とる（スタンプが 無くても とる：ならびの 高さが かわらない）
var stamp_row := false
var stamp: Dictionary = {}       # {"kind", "tier", ...}（無ければ 空）
var stamp_at := -1               # スタンプを 出す 場所の 番号
var stamp_box: PanelContainer = null   # スタンプの ふだ（テストが 見る）
var stamp_word: Label = null
var stamp_best := -1             # しょくどう（wave）の いちばん よい 点（setup の 前に 入れる。0 より 小さければ 出さない）
var stamp_icons: Control = null  # バリアの しるし（tier − 1 こ。テストが 見る。メタ "n" ＝ 描く かず）
var stamp_num: Label = null      # いちばん よい 点の かず（テストが 見る）
const STAMP_ICON := 24.0         # バリアの しるし 1 つ（px。段の 高さ STAMP_ROW_H に 入る）
const STAMP_BEAD := 20.0         # つぶの しるし（px）
var tag_now: PanelContainer = null
var tag_next: PanelContainer = null
const STAMP_ROW_H := 30.0
const STAMP_ROW_GAP := 2.0
const STAMP_MARK_R := 11.0
const TAG_GAP := 10.0    # 2 つの ふだの あいだ
const TAG_HOLD := 16.0   # ふだを ずらしても、自分の 点は ふだの はしから これより 内がわ


func setup(p: Array[String], cur: int, nxt: int, width: float, all_done := false, with_tags := true) -> void:
	places = p
	current = cur
	next = nxt
	done = all_done
	tags = with_tags
	if not tags:
		DOT = 12.0
		NAME_SIZE = 18
		KANJI_SIZE = 16
	single = not tags and places.size() == 1
	if single:
		width = _single_x() + _name_w(0) + _kanji_w(0)
	custom_minimum_size = Vector2(width, height())
	size = custom_minimum_size


func height() -> float:
	if single:
		return maxf(DOT * 2.0 + 8.0, NAME_SIZE * 1.45)
	return _names_bottom() + 4.0 + (STAMP_ROW_GAP + STAMP_ROW_H if stamp_row and tags else 0.0)


## 名前と 漢字の 下の はし
func _names_bottom() -> float:
	return _line_y() + DOT + 6.0 + NAME_SIZE * 1.45 + KANJI_SIZE * 1.45


func _stage(i: int) -> Dictionary:
	return StageDB.get_stage(places[i]) if StageDB.stage_ids().has(places[i]) else {"name": places[i], "kanji": ""}


func _name_w(i: int) -> float:
	return Game.font_bold.get_string_size(_stage(i)["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x


func _kanji_w(i: int) -> float:
	var k: String = _stage(i)["kanji"]
	return 0.0 if k == "" else Game.font_regular.get_string_size("（%s）" % k, HORIZONTAL_ALIGNMENT_LEFT, -1, KANJI_SIZE).x + 2.0


## single の ときの 名前の 左はし（まるの 右）
func _single_x() -> float:
	return DOT * 2.0 + 6.0 + 10.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := _step()
	for i in places.size():
		var st: Dictionary = StageDB.get_stage(places[i]) if StageDB.stage_ids().has(places[i]) else {"name": places[i], "kanji": ""}
		var col := T.INK if (done or i <= next or (next < 0 and i <= current)) else Color(0.45, 0.42, 0.46)
		if single:
			# まるの 右に「くち（口）」を 1 行で（名前は 太字、漢字は ふつうの 字。2 行に わけない）
			var sn := T.label(st["name"], NAME_SIZE, col)
			sn.position = Vector2(_single_x(), (height() - NAME_SIZE * 1.45) * 0.5)
			sn.size = Vector2(_name_w(i) + 2.0, NAME_SIZE * 1.45)
			sn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(sn)
			names.append(sn)
			if st["kanji"] != "":
				var sk := T.label("（%s）" % st["kanji"], KANJI_SIZE, col)
				sk.add_theme_font_override("font", Game.font_regular)
				sk.position = Vector2(_single_x() + _name_w(i), (height() - KANJI_SIZE * 1.45) * 0.5 + 1.0)
				sk.size = Vector2(_kanji_w(i), KANJI_SIZE * 1.45)
				sk.mouse_filter = Control.MOUSE_FILTER_IGNORE
				add_child(sk)
			continue
		var n := T.label(st["name"], NAME_SIZE, col, HORIZONTAL_ALIGNMENT_CENTER)
		n.position = Vector2(_x(i) - w * 0.5, _line_y() + DOT + 4.0)
		n.size = Vector2(w, NAME_SIZE * 1.45)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(n)
		names.append(n)
		if st["kanji"] != "":
			var k := T.label("（%s）" % st["kanji"], KANJI_SIZE, col, HORIZONTAL_ALIGNMENT_CENTER)
			k.add_theme_font_override("font", Game.font_regular)
			k.position = Vector2(_x(i) - w * 0.5, _line_y() + DOT + 4.0 + NAME_SIZE * 1.45)
			k.size = Vector2(w, KANJI_SIZE * 1.45)
			k.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(k)
	if tags:
		if current >= 0 and current < places.size():
			tag_now = _tag("いま ここ", NOW.darkened(0.25), _x(current))
		if next >= 0 and next < places.size():
			if tag_now != null and next == current:
				# いまの 場所と つぎの 場所が 同じ（1 場所の 話）：「つぎは ここ」だけ
				tag_now.queue_free()
				remove_child(tag_now)
				tag_now = null
			tag_next = _tag("つぎは ここ", NEXT, _x(next))
		_layout_tags()
		if stamp_row and not stamp.is_empty() and stamp_at >= 0 and stamp_at < places.size():
			_add_stamp()


## 上の ふだを 置く：自分の 点の まん中に。2 つが ぶつかる ときは 左の ふだを 左へ、右の ふだを 右へ（はみ出さない・点の 上から はずれない）
func _layout_tags() -> void:
	var list: Array = []
	for pair in [[tag_now, current], [tag_next, next]]:
		if pair[0] != null:
			var p: PanelContainer = pair[0]
			p.size = Vector2.ZERO
			var w := p.get_combined_minimum_size().x
			p.position = Vector2(clampf(_x(pair[1]) - w * 0.5, 0.0, size.x - w), 0.0)
			list.append([p, _x(pair[1]), w])
	if list.size() < 2:
		return
	list.sort_custom(func(a, b): return a[1] < b[1])
	var l: PanelContainer = list[0][0]
	var r: PanelContainer = list[1][0]
	var need: float = l.position.x + list[0][2] + TAG_GAP - r.position.x
	if need <= 0.0:
		return
	var can_l: float = maxf(l.position.x - maxf(0.0, list[0][1] + TAG_HOLD - list[0][2]), 0.0)
	var can_r: float = maxf(minf(size.x - list[1][2], list[1][1] - TAG_HOLD) - r.position.x, 0.0)
	var dl := minf(can_l, maxf(need * 0.5, need - can_r))
	var dr := minf(can_r, need - dl)
	l.position.x -= dl
	r.position.x += dr


## 上の ふだと スタンプの ふだの 四角（この ならびの 中の 座標。テストが 重なりと はみ出しを 見る）
func tag_rects() -> Dictionary:
	var out := {}
	for pair in [["いま ここ", tag_now], ["つぎは ここ", tag_next], ["スタンプ", stamp_box]]:
		if pair[1] != null:
			var p: Control = pair[1]
			out[pair[0]] = Rect2(p.position, p.get_combined_minimum_size())
	return out


## スタンプの ふだ：stamp_at の 場所の 漢字の 下。まるい しるし（地図の スタンプと 同じ 形）＋ けっかの ことば
func _add_stamp() -> void:
	var word := EpisodeDB.result_word(stamp)
	var tier := int(stamp.get("tier", 1))
	stamp_box = PanelContainer.new()
	stamp_box.name = "StampWordBox"
	stamp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := T.rounded(stamp_color(tier).lightened(0.35), 14, 2, EDGE)
	sb.content_margin_left = 6
	sb.content_margin_right = 12
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	stamp_box.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_box.add_child(hb)
	var mark := Control.new()
	mark.name = "StampMark"
	mark.custom_minimum_size = Vector2(STAMP_MARK_R * 2.0 + 4.0, STAMP_MARK_R * 2.0 + 4.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kind := String(stamp.get("kind", ""))
	mark.draw.connect(func(): draw_stamp_mark(mark, mark.size * 0.5, STAMP_MARK_R, kind, tier, 0.0, false))
	hb.add_child(mark)
	# しょくどう：とった バリアの しるし（わの 形）を tier − 1 こ（字が 読めなくても かずが わかる）
	var rings := tier - 1 if kind == "wave" else 0
	if rings > 0:
		stamp_icons = Control.new()
		stamp_icons.name = "StampBarriers"
		stamp_icons.set_meta("n", rings)
		stamp_icons.custom_minimum_size = Vector2(STAMP_ICON * rings + 2.0 * (rings - 1), STAMP_ICON)
		stamp_icons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stamp_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := stamp_icons
		stamp_icons.draw.connect(func():
			for i in rings:
				Peristalsis.draw_barrier_icon(ic, Vector2(STAMP_ICON * 0.5 + (STAMP_ICON + 2.0) * i, ic.size.y * 0.5), STAMP_ICON * 0.5, true))
		hb.add_child(stamp_icons)
	stamp_word = T.label(word, 20, T.INK)
	stamp_word.name = "StampWord"
	stamp_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(stamp_word)
	# しょくどう：つぶの しるしと いちばん よい 点（「この かずを こえよう」。文は 足さない：ピコの ふきだしは いっぱい）
	if kind == "wave" and stamp_best >= 0:
		var bead := Control.new()
		bead.name = "StampBead"
		bead.custom_minimum_size = Vector2(STAMP_BEAD + 4.0, STAMP_BEAD)
		bead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bead.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bead.draw.connect(func(): Peristalsis.draw_bead_icon(bead, Vector2(4.0 + STAMP_BEAD * 0.5, bead.size.y * 0.5), STAMP_BEAD * 0.5))
		hb.add_child(bead)
		stamp_num = T.label(str(stamp_best), 20, T.INK)
		stamp_num.name = "StampBest"
		stamp_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(stamp_num)
	add_child(stamp_box)
	stamp_box.size = Vector2.ZERO
	var ws := stamp_box.get_combined_minimum_size()
	stamp_box.size = ws
	stamp_box.pivot_offset = ws * 0.5
	var y := _names_bottom() + STAMP_ROW_GAP + (STAMP_ROW_H - ws.y) * 0.5
	stamp_box.position = Vector2(clampf(_x(stamp_at) - ws.x * 0.5, 0.0, size.x - ws.x), y)


## スタンプの しるし（地図の 上の 大きい スタンプと ならびの 小さい しるしで 共通）：tier の 色の まる・白い 輪・
## なみ 2 本（wave）か しずく（saliva）。rays ＝ tier 3 の ひかりの すじ（t で まわる）
static func draw_stamp_mark(ci: CanvasItem, c: Vector2, r: float, kind: String, tier: int, t: float, rays := true) -> void:
	var col := stamp_color(tier)
	if rays and tier >= 3:
		for i in 12:
			var a := TAU * i / 12.0 + t * 0.6
			ci.draw_line(c + Vector2.from_angle(a) * (r + r * 0.15), c + Vector2.from_angle(a) * (r + r * 0.42), col.lightened(0.2), maxf(r * 0.13, 2.0), true)
	ci.draw_circle(c, r + maxf(r * 0.13, 2.0), EDGE)
	ci.draw_circle(c, r, col)
	ci.draw_arc(c, r * 0.8, 0, TAU, 40, Color(1, 1, 1, 0.75), maxf(r * 0.08, 1.5), true)
	if kind == "saliva":
		var pts := PackedVector2Array()
		for i in 17:
			var a := PI * float(i) / 16.0
			pts.append(c + Vector2(cos(a), sin(a) + 0.25) * r * 0.42)
		pts.append(c + Vector2(0, -r * 0.62))
		ci.draw_colored_polygon(pts, Color(0.35, 0.62, 0.9))
		ci.draw_circle(c + Vector2(-r * 0.12, r * 0.12), r * 0.1, Color(1, 1, 1, 0.9))
	else:
		for row in 2:
			var pts := PackedVector2Array()
			for i in 17:
				var x := -r * 0.55 + r * 1.1 * i / 16.0
				pts.append(c + Vector2(x, (row - 0.5) * r * 0.42 + sin(i * 0.8) * r * 0.12))
			ci.draw_polyline(pts, EDGE, maxf(r * 0.13, 2.0), true)


## 場所 1 つぶんの 幅
func _step() -> float:
	return size.x / maxf(places.size(), 1)


func _x(i: int) -> float:
	if single:
		return DOT + 3.0
	return _step() * (i + 0.5)


func _line_y() -> float:
	if single:
		return height() * 0.5
	return LINE_Y if tags else DOT + 6.0


## 名前が 場所 1 つぶんの 幅に 入るか（テストと 画面が 見る）
func fits() -> bool:
	var w := _step() - 4.0
	for i in places.size():
		var st: Dictionary = StageDB.get_stage(places[i]) if StageDB.stage_ids().has(places[i]) else {"name": places[i], "kanji": ""}
		if Game.font_bold.get_string_size(st["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x > w:
			return false
		if Game.font_regular.get_string_size("（%s）" % st["kanji"], HORIZONTAL_ALIGNMENT_LEFT, -1, KANJI_SIZE).x > w:
			return false
	return true


func _tag(text: String, col: Color, _x_at: float) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := T.rounded(col, 16, 3, col.darkened(0.3))
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := T.label(text, 20, Color.WHITE if col == NEXT else T.INK)
	if col == NEXT and pips >= 2:
		# つぎの 場所の だん：字の 右に きいろい まる（だんの かず）
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(l)
		pip_box = Control.new()
		pip_box.name = "StepPips"
		pip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gap := PIP_R * 2.0 + 5.0
		pip_box.custom_minimum_size = Vector2(gap * pips, PIP_R * 2.0 + 5.0)
		pip_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var n := pips
		var box := pip_box
		pip_box.draw.connect(func():
			for i in n:
				var c := Vector2(gap * (i + 0.5), box.size.y * 0.5)
				box.draw_circle(c, PIP_R + 1.5, Color(0.15, 0.3, 0.5))
				box.draw_circle(c, PIP_R, Color("#FFE27A"))
				box.draw_circle(c + Vector2(-2.0, -2.0), PIP_R * 0.3, Color(1, 1, 1, 0.9)))
		hb.add_child(pip_box)
		p.add_child(hb)
	else:
		p.add_child(l)
	add_child(p)   # 幅は 木の 中で はかる（_layout_tags）
	return p


func _process(delta: float) -> void:
	_t += delta
	if tags and next >= 0:
		queue_redraw()


func _draw() -> void:
	var y := _line_y()
	var n := places.size()
	# 線：とおった ところは きいろ、これからは うすい 灰色。あいだに やじるしの 形
	for i in range(1, n):
		var a := Vector2(_x(i - 1) + DOT, y)
		var b := Vector2(_x(i) - DOT, y)
		var passed := done or i <= current or (next >= 0 and i < next)
		var col := PASSED if passed else FUTURE
		draw_line(a, b, EDGE, 10.0, true)
		draw_line(a, b, col, 6.0, true)
		var m := (a + b) * 0.5
		var tri := PackedVector2Array([m + Vector2(-7, -9), m + Vector2(9, 0), m + Vector2(-7, 9)])
		draw_colored_polygon(tri, EDGE if passed else Color(0.6, 0.58, 0.62))
	# 場所の まる
	for i in n:
		var c := Vector2(_x(i), y)
		var fill := FUTURE
		var r := DOT
		if done or i < current or (next >= 0 and i < next):
			fill = PASSED
		if i == current:
			fill = NOW
			r = DOT + 4.0
		draw_circle(c, r + 3.0, EDGE)
		draw_circle(c, r, fill)
		if i == current:
			draw_circle(c, r * 0.4, EDGE)
		if i == next:
			var pulse := 0.5 + 0.5 * sin(_t * 5.0)
			draw_circle(c, r, Color.WHITE)
			draw_arc(c, r + 6.0 + 4.0 * pulse, 0, TAU, 32, NEXT, 4.0, true)
			draw_circle(c, r * 0.45, NEXT)


## カルテの 紙の 1 行：「くち（口）→ しょくどう（食道）→ い（胃）」。やじるしは 形
## ep_id を わたすと、とおる 遊びの いちばん よい けっかが ある 場所の 名前の 右上に 小さい まる（スタンプの 色。D3）。
## まるは 名前の 上に かさねて 描く だけ（ならびは うごかない）
static func inline(p: Array[String], font_size: int, color: Color, ep_id := "") -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	for i in p.size():
		if i > 0:
			var arrow := Control.new()
			arrow.custom_minimum_size = Vector2(font_size * 0.8, font_size * 1.2)
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			arrow.draw.connect(func():
				var s := arrow.size
				var m := Vector2(s.x * 0.5, s.y * 0.55)
				var h := font_size * 0.3
				arrow.draw_colored_polygon(PackedVector2Array([m + Vector2(-h, -h), m + Vector2(h, 0), m + Vector2(-h, h)]), color))
			hb.add_child(arrow)
		var name := EpisodeDB.place_name(p[i])
		var l := T.label(name if name != "" else p[i], font_size, color)
		l.add_theme_font_override("font", Game.font_regular)
		hb.add_child(l)
		var best := SaveData.pass_best(ep_id, i) if ep_id != "" else {}
		if not best.is_empty():
			var col: Color = stamp_color(int(best["tier"]))
			l.name = "Stamped%d" % i
			l.draw.connect(func():
				var c := Vector2(l.size.x - 2.0, font_size * 0.15)
				l.draw_circle(c, font_size * 0.26 + 1.5, EDGE)
				l.draw_circle(c, font_size * 0.26, col))
	return hb


## スタンプの 色（tier 1〜3）：3 は あかるい だいだい、2 は 水色、1 は クリーム（どれも 赤には しない）
static func stamp_color(tier: int) -> Color:
	match tier:
		3:
			return Color(1.0, 0.72, 0.25)
		2:
			return Color(0.55, 0.8, 1.0)
	return Color(0.98, 0.94, 0.84)
