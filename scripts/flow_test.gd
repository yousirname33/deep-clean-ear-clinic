extends Node
## Renders the title, lobby and exam screens (test harness).

func shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/flow/%s.png" % name)
	print("shot ", name)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/flow")
	var m = load("res://scripts/main.gd").new()
	add_child(m)
	await get_tree().create_timer(0.5).timeout
	for i in 40:
		await get_tree().process_frame
	await shot("title")
	Game.data.money = 520
	m.show_lobby(true)
	await get_tree().create_timer(2.5).timeout
	await shot("lobby")
	m.current._open_shop()
	await shot("shop")
	m.queue.pop_front()
	m._arrivals()
	m.show_lobby()
	await get_tree().create_timer(2.5).timeout
	await shot("lobby2")
	var p: Dictionary = Game.patient("walt")
	m.show_exam(p)
	await shot("exam_walt")
	m.show_exam(Game.patient("mia"))
	await shot("exam_mia")
	m.current.zooming = true
	m.current.zoom_t = 0.55
	await shot("exam_zoom")
	m.show_exam(Game.patient("priya"), {"result": 1, "stars": 3, "clean": 1.0, "score": 5150, "time_bonus": 1300, "flinches": 0, "pay": 295, "tip": 35, "rating": 5, "quote": "WHAT IS THIS SOUND? Oh, it's birds!"})
	await shot("exam_result")
	get_tree().quit()
