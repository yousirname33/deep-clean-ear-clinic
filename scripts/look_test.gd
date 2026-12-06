extends Node3D
## Renders look-test screenshots of the 3D ear canal for young and old patients.

var out_dir := "/tmp/look"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.25, 0.2)
	e.ambient_light_energy = 0.08
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.05
	env.environment = e
	add_child(env)
	TexLib.all_textures()
	await TexLib.wait_ready(get_tree())

	var cam := Camera3D.new()
	cam.fov = 78
	cam.near = 0.004
	cam.far = 20
	add_child(cam)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.92, 0.80)
	spot.light_energy = 2.2
	spot.spot_range = 5.0
	spot.spot_angle = 42.0
	spot.spot_attenuation = 1.2
	spot.spot_angle_attenuation = 1.6
	spot.position = Vector3(0.03, -0.02, 0.0)
	cam.add_child(spot)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.8, 0.7)
	fill.light_energy = 0.25
	fill.omni_range = 1.5
	cam.add_child(fill)

	var layer := CanvasLayer.new()
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/scope.gdshader")
	var vs := get_viewport().get_visible_rect().size
	sm.set_shader_parameter("aspect", vs.x / vs.y)
	sm.set_shader_parameter("center", Vector2(0.5, 0.5))
	rect.material = sm
	layer.add_child(rect)
	add_child(layer)

	var patients := [
		{"name": "young", "age": 0.1, "hair": 0.0, "tone": 0, "seed": 4},
		{"name": "old", "age": 0.9, "hair": 1.0, "tone": 1, "seed": 9},
	]
	for pt in patients:
		var canal := EarCanal.new()
		canal.age = pt.age
		canal.hair_amount = pt.hair
		canal.skin_tone = pt.tone
		canal.seed_val = pt.seed
		add_child(canal)
		canal.build()
		_add_wax(canal, pt.age)
		for s in [-0.62, 0.15, 0.9, 1.8, 2.45]:
			var c := canal.center(s)
			var t := canal.tangent(s)
			cam.global_position = c + Vector3(0, 0.02, 0)
			cam.look_at(c + t, Vector3.UP)
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%0.2f.png" % [out_dir, pt.name, s])
			print("saved ", pt.name, " ", s)
		canal.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func _add_wax(canal: EarCanal, age: float) -> void:
	var tx := TexLib.all_textures()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var count := 6
	for k in count:
		var s := rng.randf_range(0.2, 2.6)
		var ang := rng.randf() * TAU
		var old := age > 0.5
		var size := rng.randf_range(0.05, 0.11)
		var flake := old and k % 2 == 1
		var mesh := BlobMesh.make(rng.randi(), 0.12 if not old else 0.2, 0.65, 18, 28, flake)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/wax.gdshader")
		m.set_shader_parameter("noise_tex", tx.wax_noise)
		m.set_shader_parameter("noise_nrm", tx.wax_nrm)
		if flake:
			m.set_shader_parameter("color_a", Color(0.96, 0.9, 0.74))
			m.set_shader_parameter("color_b", Color(0.72, 0.62, 0.42))
			m.set_shader_parameter("glossy", 0.2)
			m.set_shader_parameter("crust", 0.3)
		elif old:
			m.set_shader_parameter("color_a", Color(0.55, 0.32, 0.12))
			m.set_shader_parameter("color_b", Color(0.2, 0.1, 0.03))
			m.set_shader_parameter("glossy", 0.35)
			m.set_shader_parameter("crust", 0.8)
		mi.material_override = m
		add_child(mi)
		var pos := canal.wall_point(s, ang, size * 0.35)
		var inn := canal.inward(s, ang)
		var up := inn
		var fwd := canal.tangent(s)
		var x := fwd.cross(up).normalized()
		var z := x.cross(up).normalized()
		mi.global_transform = Transform3D(Basis(x, up, z).scaled(Vector3(size * 1.3, size, size * 1.6)), pos)
