class_name SalivaRun
extends Node
## 口の とおりみち（C）：のどへ いく とちゅうの だえきの しずくを ひろう。Level が 作る（とおりみちで、だんの 行に "saliva" が ある とき）。
## - しずくは だんの 行の "saliva"：{"spots": [[道の 長さの わり, よこ m（右が ＋）], …], "show": 秒, "hide": 秒}。
##   show が 0 なら ずっと 見える。ぴゅっと でる だんは じゅんばんに 1.5 秒ずつ ずらす。
## - ひろった かず（3 こまで）は Game.trip の "saliva" に なって、おなじ 話の しょくどうで「つるん」に つかう（game.gd）。
## - 左上の よみだし（"RideReadout"。HUD の hud_rects・カードの ふだの 下よせが そのまま 使う）：だえきの しずくの 形
##   （まだ ＝ わくだけ、ひろった ＝ 水色で ぬる）。赤には しない。
## - けっか（A5）：kind "saliva"、value ＝ ひろった かず。3 ＝ その だんの ぜんぶ（3 こまで で よい。つるつる）、
##   2 ＝ 1 こ いじょう（しっとり）、1 ＝ 0 こ（とうちゃく）
## - ハートは へらない。旗は 出ない（Level.flags_shown）

const T := preload("res://src/ui/ui_theme.gd")
const DropScript := preload("res://src/entities/saliva_drop.gd")
const FIRST_SAY := "だえきで つるつる！"
const LABEL := "だえき"
const KEEP_MAX := 3          # しょくどうへ もって いける かず
const STAGGER := 1.5         # ぴゅっと でる しずくの じゅんばんの ずれ（秒）
const PILOT_LOOK := 26.0     # 自動操縦・矢印：この 先（m）までの しずくを ねらう

var level: Node = null
var drops: Array = []
var got := 0
var _said := false
var _readout: PanelContainer = null
var _icons: Control = null
var _pulse := 0.0


func setup(lvl: Node) -> void:
	level = lvl


## だんの 行の "saliva" が あれば しずくを 出す（とおりみちだけ。1 話の 口（遊ぶ 場面）は かわらない）
static func wanted(stage: Dictionary, is_pass: bool) -> bool:
	if not is_pass:
		return false
	var rung = stage.get("rung", {})
	return rung is Dictionary and rung.get("saliva") is Dictionary and not (rung["saliva"].get("spots", []) as Array).is_empty()


func _ready() -> void:
	var sv: Dictionary = level.stage["rung"]["saliva"]
	var show_s := float(sv.get("show", 0.0))
	var hide_s := float(sv.get("hide", 0.0))
	var path = level.path
	var i := 0
	for sp in sv.get("spots", []):
		var at: float = clampf(float(sp[0]), 0.0, 1.0) * path.total
		var smp: Dictionary = path.sample(at)
		var d: Vector3 = smp["direction"]
		var right := Vector3(d.x, 0.0, d.z).normalized().cross(Vector3.UP)
		var drop: SalivaDrop = DropScript.new()
		drop.level = level
		drop.index = i
		drop.show_s = show_s
		drop.hide_s = hide_s
		drop.offset = i * STAGGER if show_s > 0.0 else 0.0
		drop.position = (smp["position"] as Vector3) + right * float(sp[1])
		drop.name = "SalivaDrop%d" % i
		level.add_child(drop)
		drop.taken.connect(_on_taken)
		drops.append(drop)
		i += 1


## その だんで いちばん よい けっかに いる かず（3 こまで）
func need() -> int:
	return mini(drops.size(), KEEP_MAX)


func _on_taken(_d: Node) -> void:
	got += 1
	_pulse = 1.0
	level._find_card_of("saliva")   # カード「だえき」（ふだだけ。読むのは ずかん）
	if not _said:
		_said = true
		Game.say_soft(FIRST_SAY, 2.0)


## しょくどうへ もって いく かず
func keep() -> int:
	return mini(got, KEEP_MAX)


func result() -> Dictionary:
	return {"kind": "saliva", "tier": 3 if got >= need() and got > 0 else (2 if got >= 1 else 1), "value": got, "falls": 0}


func clear_text(base: String) -> String:
	if got > 0:
		return "%s だえきを %d こ あつめた！" % [base, got]
	return base


## 自動操縦と 矢印：先 PILOT_LOOK m までで いちばん 近い（道の 上で）まだの しずく。無ければ INF
func target() -> Vector3:
	var p = level.player
	if p == null:
		return Vector3.INF
	var pp: float = level.path.progress_at(p.global_position)
	var best := Vector3.INF
	var bd := INF
	for d in drops:
		if d.taken_flag:
			continue
		var dp: float = level.path.progress_at(d.global_position)
		if dp < pp - 1.5 or dp > pp + PILOT_LOOK:
			continue
		if dp < bd:
			bd = dp
			best = d.global_position
	return best


func _process(delta: float) -> void:
	if _readout == null and Game.hud != null and is_instance_valid(Game.hud):
		_make_readout()
	if _readout == null or not is_instance_valid(_readout):
		return
	_pulse = maxf(_pulse - delta * 2.0, 0.0)
	_readout.pivot_offset = _readout.size * 0.5
	_readout.scale = Vector2.ONE * (1.0 + Game.HudScene.READOUT_PULSE * _pulse)
	_icons.queue_redraw()


func _make_readout() -> void:
	_readout = PanelContainer.new()
	_readout.name = "RideReadout"
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout.position = Vector2(24, 84)
	_readout.add_theme_stylebox_override("panel", T.rounded(Color(1, 1, 1, 0.82), 18, 0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := T.label(LABEL, 24, T.INK)
	hb.add_child(l)
	_icons = Control.new()
	_icons.name = "DropIcons"
	_icons.custom_minimum_size = Vector2(maxi(drops.size(), 1) * 26.0 + 4.0, 34)
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons.draw.connect(func(): draw_drops(_icons, drops.size(), got, 4.0, 17.0))
	hb.add_child(_icons)
	_readout.add_child(hb)
	Game.hud.add_child(_readout)


## しずくの しるし（字で なく 形）：n こ、はじめの filled こを 水色で ぬる。のこりは わくだけ
static func draw_drops(c: Control, n: int, filled: int, x0: float, y: float, step := 26.0) -> void:
	var x := x0
	for i in n:
		var cx := x + 9.0
		var pts := PackedVector2Array()
		for k in 17:
			var a := PI * float(k) / 16.0
			pts.append(Vector2(cx + cos(a) * 8.0, y + 4.0 + sin(a) * 8.0))
		pts.append(Vector2(cx, y - 12.0))
		if i < filled:
			c.draw_colored_polygon(pts, Color(0.55, 0.82, 1.0))
			c.draw_circle(Vector2(cx - 2.5, y + 3.0), 2.2, Color(1, 1, 1, 0.9))
		var outline := pts.duplicate()
		outline.append(pts[0])
		c.draw_polyline(outline, Color(0.3, 0.55, 0.78) if i < filled else Color(0.55, 0.62, 0.7), 2.5, true)
		x += step


func _exit_tree() -> void:
	if _readout != null and is_instance_valid(_readout):
		_readout.queue_free()
