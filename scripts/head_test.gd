extends Node3D

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/heads")
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.62)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 0.9)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = e
	add_child(we)
	TexLib.all_textures()
	await TexLib.wait_ready(get_tree())
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, -50, 0)
	key.light_energy = 1.6
	key.light_color = Color(1, 0.96, 0.9)
	key.shadow_enabled = true
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 150, 0)
	rim.light_energy = 0.8
	add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.near = 0.01
	add_child(cam)
	var specs := [
		["mia", 0.0, 0.0, Color(0.42, 0.27, 0.19), Color(0.05, 0.035, 0.025), 1.0, 0.0],
		["gary", 0.2, 1.0, Color(0.86, 0.64, 0.53), Color(0.24, 0.15, 0.08), 1.0, 0.6],
	]
	for sp in specs:
		var head := Patient3D.make_head(sp[0], sp[1], sp[2], sp[3], sp[4], sp[5], sp[6])
		add_child(head)
		var meta: Dictionary = head.get_meta("info")
		var ear: Vector3 = Vector3(meta.ear_r[0], meta.ear_r[1], meta.ear_r[2])
		var views := {
			"front": [Vector3(0.12, 0.02, 0.5), Vector3(0, -0.02, 0)],
			"ear": [ear + Vector3(-0.3, 0.02, 0.04), ear],
			"three": [Vector3(-0.35, 0.05, 0.3), Vector3(-0.02, -0.01, -0.02)],
			"back": [Vector3(-0.4, 0.05, -0.35), Vector3(-0.02, -0.01, -0.06)],
		}
		for vn in views:
			cam.position = views[vn][0]
			cam.look_at(views[vn][1], Vector3.UP)
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/heads/%s_%s.png" % [sp[0], vn])
		head.queue_free()
		await get_tree().process_frame
	get_tree().quit()
