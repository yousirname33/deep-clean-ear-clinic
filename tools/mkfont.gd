extends SceneTree
func _init():
	var f: FontFile = load("res://assets/fonts/fredoka-600.woff2")
	var fb: FontFile = load("res://assets/fonts/DejaVuSans-Bold.ttf")
	var v := FontVariation.new()
	v.base_font = f
	v.fallbacks = [fb]
	print(ResourceSaver.save(v, "res://assets/fonts/ui_font.tres"))
	quit()
