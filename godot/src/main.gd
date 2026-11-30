extends Node
## ルートシーン。World（3D）と UILayer / OverlayLayer（2D）を持つだけ。進行は Game が行う。


func _ready() -> void:
	Game.register_main(self)
	if Game.testing:
		return
	var place := Game.web_place()   # ブラウザ版の 確かめ用：URL の ?place=<場所の id>
	if place != "":
		Game.start_place_check(place)
	else:
		Game.show_title()
