## 9 分割の 絵を 「絵の 1 px ＝ 画面の 0.5 px」で 描く StyleBox（T.slice() が 作る）。
## StyleBoxTexture は 角を テクスチャの 画素の まま 描くので、半分の 写しでは 画面が 1280×720 より
## 大きいと（ブラウザの 全画面 など）角が ぼける。ここでは 元の 大きさ（2 倍）の 絵を 半分に 縮めて 描く：
## 角の 半径・ふちの 太さは 半分の 写しと 同じで、1.5〜2 倍に のばしても 角が するどい。
## 中身の 余白（content_margin_*）は StyleBox の ふつうの 値。箱の 大きさは StyleBoxTexture の ときと 変わらない。
extends StyleBox

## 絵（元の 大きさ。mipmaps つき）
var texture: Texture2D:
	set(v):
		texture = v
		_canvas_tex = null
		if v != null:
			# ちょうど 0.5 倍の とき、線形の 補間は 絵の 2×2 画素の 平均（半分の 写しと 同じ）。
			# mipmaps は 使わない：低い 札（げんいんの 札）の まん中の 帯は たてに 強く 縮むので、
			# mipmaps だと ぼけた 段が えらばれ、よこの ふちが うすく ぬける（ためした）
			_canvas_tex = CanvasTexture.new()
			_canvas_tex.diffuse_texture = v
			_canvas_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		emit_changed()
## 角の 大きさ（画面の px）。絵の 上では margin ÷ art_scale
var margin := 0.0
## 絵の 1 px が 画面の 何 px か
var art_scale := 0.5
var modulate_color := Color.WHITE
var draw_center := true
var expand_margin_left := 0.0
var expand_margin_top := 0.0
var expand_margin_right := 0.0
var expand_margin_bottom := 0.0

var _canvas_tex: CanvasTexture


func set_expand_margin(side: int, v: float) -> void:
	match side:
		SIDE_LEFT: expand_margin_left = v
		SIDE_TOP: expand_margin_top = v
		SIDE_RIGHT: expand_margin_right = v
		SIDE_BOTTOM: expand_margin_bottom = v


func get_expand_margin(side: int) -> float:
	match side:
		SIDE_LEFT: return expand_margin_left
		SIDE_TOP: return expand_margin_top
		SIDE_RIGHT: return expand_margin_right
	return expand_margin_bottom


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow_individual(expand_margin_left, expand_margin_top, expand_margin_right, expand_margin_bottom)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if _canvas_tex == null:
		return
	var r := _get_draw_rect(rect)
	var k := 1.0 / art_scale
	var m := Vector2(margin, margin) * k
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D.IDENTITY.scaled(Vector2(art_scale, art_scale)))
	RenderingServer.canvas_item_add_nine_patch(to_canvas_item, Rect2(r.position * k, r.size * k),
		Rect2(Vector2.ZERO, texture.get_size()), _canvas_tex.get_rid(), m, m,
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, draw_center, modulate_color)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D.IDENTITY)
