class_name Lobby
extends Node3D
## First-person view of the clinic waiting room. Patients wait in a row; call them in one by one.

signal call_patient(p: Dictionary)

var queue: Array = []          # patient dicts waiting today
var heads: Array[Node3D] = []
var t := 0.0
var cam: Camera3D
var ui: Control
var card_name: Label
var card_text: Label
var day_lbl: Label
var money_lbl: Label
var serving: Label3D
var call_btn: Button

var fresh := 0
var booked_left := 0
var shop: Control
var next_lbl: Label

func setup(waiting: Array, new_arrivals := 0, still_booked := 0) -> void:
	queue = waiting
	fresh = new_arrivals
	booked_left = still_booked

func _ready() -> void:
	_build_room()
	_seat_patients()
	_build_ui()

static func mat(col: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func box(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	add_child(mi)
	return mi

func cyl(r: float, h: float, pos: Vector3, m: Material, r2 := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r if r2 < 0.0 else r2
	c.height = h
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi

func _floor_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D n : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// warm oak planks with staggered joints and grain
	float row = floor(wp.z / 0.18);
	float off = fract(row * 0.37) * 1.4;
	float plank = floor((wp.x + off) / 1.4);
	float id = fract(sin(row * 12.9 + plank * 78.2) * 43758.5);
	float seam = step(0.97, fract(wp.z / 0.18)) + step(0.995, fract((wp.x + off) / 1.4));
	float grain = texture(n, vec2(wp.x * 0.25 + id, wp.z * 3.0)).r;
	float fine = texture(n, vec2(wp.x * 2.0, wp.z * 14.0 + id * 3.0)).r;
	vec3 base = mix(vec3(0.55, 0.36, 0.22), vec3(0.72, 0.5, 0.32), id) * (0.82 + grain * 0.25 + fine * 0.08);
	ALBEDO = mix(base, base * 0.45, clamp(seam, 0.0, 1.0));
	ROUGHNESS = 0.28 + fine * 0.25;
	SPECULAR = 0.55;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("n", TexLib.all_textures().mottle)
	return m

func _wall_material(col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec3 col : source_color;
uniform sampler2D n : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float k = texture(n, wp.xy * 0.9 + wp.zz * 0.9).r;
	ALBEDO = col * (0.96 + k * 0.06);
	ROUGHNESS = 0.85;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("n", TexLib.all_textures().mottle)
	return m

func _build_room() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.8, 0.85, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.92)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.1
	e.glow_enabled = true
	e.glow_intensity = 0.25
	e.glow_hdr_threshold = 1.2
	we.environment = e
	add_child(we)

	cam = Camera3D.new()
	cam.position = Vector3(0.2, 1.3, 0.85)
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 62
	cam.current = true
	add_child(cam)
	cam.look_at(Vector3(0.3, 1.02, -1.0))

	var wall := _wall_material(Color(0.95, 0.9, 0.82))
	var accent := _wall_material(Color(0.16, 0.42, 0.45))
	box(Vector3(9, 0.1, 9), Vector3(0, -0.05, 0), _floor_material())
	box(Vector3(9, 3.2, 0.1), Vector3(0, 1.6, -3.2), wall)          # back wall
	box(Vector3(9, 1.0, 0.11), Vector3(0, 0.5, -3.14), accent)      # wainscot
	box(Vector3(0.1, 3.2, 9), Vector3(-3.4, 1.6, 0), wall)          # left wall
	box(Vector3(0.1, 3.2, 9), Vector3(3.4, 1.6, 0), wall)           # right wall
	box(Vector3(9, 0.1, 9), Vector3(0, 3.2, 0), mat(Color(0.95, 0.95, 0.94), 0.9))
	# pendant lamps with a warm glow
	var shade_m := mat(Color(0.95, 0.55, 0.2), 0.35)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(1, 0.9, 0.7)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.82, 0.55)
	bulb.emission_energy_multiplier = 6.0
	for x in [-2.3, 1.1]:
		var z := -1.7
		cyl(0.004, 0.9, Vector3(x, 2.75, z), mat(Color(0.1, 0.1, 0.1)))
		var sh := cyl(0.07, 0.2, Vector3(x, 2.22, z), shade_m, 0.26)
		sh.mesh.cap_bottom = false
		var bm := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.06
		bs.height = 0.12
		bm.mesh = bs
		bm.material_override = bulb
		bm.position = Vector3(x, 2.12, z)
		add_child(bm)
		var ol := OmniLight3D.new()
		ol.position = Vector3(x, 2.0, z)
		ol.light_energy = 1.1
		ol.omni_range = 4.0
		ol.light_color = Color(1.0, 0.85, 0.65)
		add_child(ol)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.2, 2.6, 1.2)
	fill.light_energy = 0.6
	fill.omni_range = 5.0
	fill.light_color = Color(1.0, 0.95, 0.9)
	add_child(fill)
	# dado rail and skirting
	box(Vector3(9, 0.04, 0.03), Vector3(0, 1.02, -3.13), mat(Color(0.97, 0.95, 0.9), 0.4))
	box(Vector3(9, 0.1, 0.03), Vector3(0, 0.05, -3.13), mat(Color(0.97, 0.95, 0.9), 0.4))
	# glowing clinic sign
	var sign_bg := box(Vector3(2.2, 0.42, 0.04), Vector3(-0.35, 2.78, -3.12), mat(Color(0.12, 0.13, 0.15), 0.3))
	var sign := Label3D.new()
	sign.text = "DEEP CLEAN  ·  EAR CLINIC"
	sign.font_size = 96
	sign.pixel_size = 0.0016
	sign.outline_size = 10
	sign.outline_modulate = Color(1.0, 0.45, 0.1, 0.6)
	sign.modulate = Color(1.6, 0.9, 0.4)
	sign.shaded = false
	sign.position = Vector3(-0.35, 2.78, -3.09)
	add_child(sign)
	# window with daylight on the left wall
	var sky := StandardMaterial3D.new()
	sky.albedo_color = Color(0.75, 0.88, 1.0)
	sky.emission_enabled = true
	sky.emission = Color(0.8, 0.9, 1.0)
	sky.emission_energy_multiplier = 3.0
	box(Vector3(0.02, 1.6, 2.6), Vector3(-3.33, 1.7, -0.6), sky)
	var frame_m := mat(Color(0.95, 0.95, 0.95), 0.4)
	for i in 14:
		box(Vector3(0.06, 0.035, 2.6), Vector3(-3.3, 0.95 + i * 0.115, -0.6), frame_m, Vector3(25, 0, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -70, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	add_child(sun)
	# reception counter in front of the camera
	var wood := mat(Color(0.55, 0.38, 0.24), 0.45)
	var white := mat(Color(0.93, 0.93, 0.92), 0.5)
	box(Vector3(3.2, 0.9, 0.5), Vector3(0.2, 0.45, 1.95), white)
	box(Vector3(3.3, 0.05, 0.65), Vector3(0.2, 0.92, 1.95), wood)
	# bell and a clipboard on the counter
	cyl(0.06, 0.04, Vector3(0.75, 0.965, 1.85), mat(Color(0.2, 0.2, 0.2), 0.4, 0.5))
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.055
	sm.height = 0.055
	sm.is_hemisphere = true
	dome.mesh = sm
	dome.material_override = mat(Color(0.85, 0.75, 0.4), 0.15, 1.0)
	dome.position = Vector3(0.75, 0.985, 1.85)
	add_child(dome)
	box(Vector3(0.28, 0.01, 0.36), Vector3(-0.4, 0.95, 1.85), mat(Color(0.6, 0.45, 0.3), 0.7), Vector3(0, 12, 0))
	box(Vector3(0.24, 0.012, 0.3), Vector3(-0.4, 0.956, 1.86), mat(Color(0.97, 0.97, 0.95), 0.9), Vector3(0, 12, 0))
	# waiting area divider with planters, hides the seats
	box(Vector3(5.6, 0.98, 0.3), Vector3(0, 0.49, -0.25), accent)
	# slatted oak front on the divider
	var slat := mat(Color(0.7, 0.48, 0.3), 0.5)
	for i in 46:
		box(Vector3(0.07, 0.9, 0.03), Vector3(-2.75 + i * 0.12, 0.47, -0.09), slat)
	box(Vector3(5.7, 0.04, 0.36), Vector3(0, 0.99, -0.25), wood)
	for x in [-2.4, 2.4]:
		_plant(Vector3(x, 1.01, -0.25))
	# upholstered chairs (backs visible above the divider)
	var uph := mat(Color(0.86, 0.36, 0.3), 0.75)
	var chrome := mat(Color(0.8, 0.8, 0.82), 0.2, 1.0)
	for i in 5:
		var x := -1.5 + i * 0.75
		var back := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.1
		cap.height = 0.62
		back.mesh = cap
		back.material_override = uph
		cap.radius = 0.24
		cap.height = 0.7
		back.scale = Vector3(1.0, 1.0, 0.45)
		back.rotation_degrees = Vector3(-8, 0, 0)
		back.position = Vector3(x, 1.08, -1.13)
		add_child(back)
		box(Vector3(0.56, 0.12, 0.5), Vector3(x, 0.52, -0.9), uph)
		for lx in [-0.24, 0.24]:
			cyl(0.012, 0.5, Vector3(x + lx, 0.25, -0.75), chrome)
			cyl(0.012, 0.5, Vector3(x + lx, 0.25, -1.08), chrome)
	# wall clock, posters and a "now serving" screen
	var clock := cyl(0.22, 0.05, Vector3(1.8, 2.35, -3.13), mat(Color(0.97, 0.97, 0.97), 0.3))
	clock.rotation_degrees = Vector3(90, 0, 0)
	var hand := mat(Color(0.1, 0.1, 0.1))
	box(Vector3(0.015, 0.16, 0.01), Vector3(1.8, 2.41, -3.1), hand, Vector3(0, 0, -30))
	box(Vector3(0.012, 0.11, 0.01), Vector3(1.83, 2.37, -3.1), hand, Vector3(0, 0, -120))
	_poster(Vector3(-1.2, 2.0, -3.14), "PROTECT\nYOUR EARS", "Never insert cotton buds\ninto the ear canal", Color(0.2, 0.45, 0.6))
	_poster(Vector3(0.4, 2.05, -3.14), "WAX IS\nNORMAL", "But too much of it\nis our business", Color(0.75, 0.45, 0.15))
	box(Vector3(1.0, 0.58, 0.05), Vector3(2.6, 2.1, -3.1), mat(Color(0.05, 0.05, 0.06), 0.2))
	serving = Label3D.new()
	serving.text = "NOW SERVING\n01"
	serving.font_size = 64
	serving.pixel_size = 0.0018
	serving.modulate = Color(0.4, 1.0, 0.6)
	serving.position = Vector3(2.6, 2.1, -3.07)
	serving.shaded = false
	add_child(serving)

func _plant(at: Vector3) -> void:
	cyl(0.16, 0.3, at + Vector3(0, 0.15, 0), mat(Color(0.85, 0.82, 0.78), 0.6), 0.12)
	var leaf := mat(Color(0.18, 0.42, 0.2), 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 100)
	for i in 16:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		mi.mesh = sm
		mi.material_override = leaf
		var a := rng.randf() * TAU
		var h := rng.randf_range(0.3, 0.75)
		mi.position = at + Vector3(cos(a) * rng.randf_range(0.05, 0.2), h, sin(a) * rng.randf_range(0.05, 0.2))
		mi.scale = Vector3(0.6, 2.2, 1.2)
		mi.rotation = Vector3(rng.randf_range(-0.6, 0.6), a, rng.randf_range(-0.6, 0.6))
		add_child(mi)

func _poster(at: Vector3, title: String, sub: String, col: Color) -> void:
	box(Vector3(0.9, 1.2, 0.02), at, mat(col, 0.8))
	var l := Label3D.new()
	l.text = title
	l.font_size = 80
	l.pixel_size = 0.0022
	l.outline_size = 0
	l.position = at + Vector3(0, 0.25, 0.015)
	l.modulate = Color(1, 1, 1)
	add_child(l)
	var s := Label3D.new()
	s.text = sub
	s.font_size = 40
	s.pixel_size = 0.0016
	s.outline_size = 0
	s.position = at + Vector3(0, -0.3, 0.015)
	s.modulate = Color(1, 1, 1, 0.85)
	add_child(s)

func _seat_patients() -> void:
	for h in heads:
		h.queue_free()
	heads.clear()
	var seats := [Vector3(0.0, 1.17, -0.95), Vector3(0.75, 1.17, -0.95), Vector3(-0.75, 1.17, -0.95), Vector3(1.5, 1.17, -0.95)]
	for i in mini(queue.size(), seats.size()):
		var p: Dictionary = queue[i]
		var head := Patient3D.from_patient(p)
		var scale_k := 0.82 if float(p.head.age) < 13.0 else 1.0
		head.scale = Vector3.ONE * scale_k
		head.position = seats[i] + Vector3(0, -0.12 if scale_k < 1.0 else 0.0, 0)
		head.rotation_degrees = Vector3(randf_range(-8, 12), randf_range(-25, 25) + (8.0 - seats[i].x * 6.0), 0)
		head.set_meta("base_rot", head.rotation)
		add_child(head)
		heads.append(head)
		if i >= queue.size() - fresh:
			# walk-in: drops into the seat a moment after the room appears
			var target := head.position
			head.position = target + Vector3(0.0, 0.5, -0.4)
			head.visible = false
			var tw := create_tween()
			tw.tween_interval(0.5 + 0.55 * (i - (queue.size() - fresh)))
			tw.tween_callback(func():
				head.visible = true
				Sfx.play("chatter", 0.4, randf_range(0.9, 1.15)))
			tw.tween_property(head, "position", target, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(dt: float) -> void:
	t += dt
	for i in heads.size():
		var h := heads[i]
		var b: Vector3 = h.get_meta("base_rot")
		h.rotation = b + Vector3(sin(t * 0.7 + i) * 0.03, sin(t * 0.4 + i * 2.0) * 0.08, sin(t * 0.5 + i) * 0.02)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UiKit.flat(Color(0.05, 0.06, 0.08, 0.75), 0))
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, 170)
	ui.add_child(top)
	var hb := HBoxContainer.new()
	top.add_child(hb)
	day_lbl = UiKit.label("DAY %d" % int(Game.data.day), 54, UiKit.ACCENT)
	day_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(day_lbl)
	var rt := Game.rating()
	var rating_lbl := UiKit.label(("★ %.1f" % rt) if rt > 0.0 else "★ new", 44, Color(1, 0.8, 0.3))
	rating_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(rating_lbl)
	money_lbl = UiKit.label("$%d" % int(Game.data.money), 54, Color(0.55, 1, 0.65))
	hb.add_child(money_lbl)
	var shop_btn := UiKit.button("UPGRADES", 34)
	shop_btn.custom_minimum_size = Vector2(250, 100)
	shop_btn.pressed.connect(_open_shop)
	hb.add_child(shop_btn)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.flat(Color(0.07, 0.08, 0.1, 0.9), 34, Color(1, 1, 1, 0.08)))
	card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	card.offset_top = -620
	card.offset_bottom = -50
	card.offset_left = 40
	card.offset_right = -40
	ui.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	card.add_child(v)
	next_lbl = UiKit.label("", 30, Color(1, 1, 1, 0.55))
	v.add_child(next_lbl)
	card_name = UiKit.label("", 68, Color.WHITE)
	v.add_child(card_name)
	card_text = UiKit.label("", 38, Color(0.9, 0.86, 0.8))
	card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_text.custom_minimum_size = Vector2(900, 140)
	v.add_child(card_text)
	call_btn = UiKit.button("CALL IN", 52, true)
	call_btn.custom_minimum_size = Vector2(0, 150)
	call_btn.pressed.connect(_on_call)
	v.add_child(call_btn)
	_refresh_card()

func _refresh_card() -> void:
	next_lbl.text = "NEXT IN LINE  ·  %d waiting" % queue.size() + ("  ·  %d more booked" % booked_left if booked_left > 0 else "")
	if queue.is_empty():
		card_name.text = "Waiting room empty"
		card_text.text = "That's everyone for today."
		call_btn.text = "CLOSE FOR THE DAY"
		return
	var p: Dictionary = queue[0]
	card_name.text = p.name
	card_text.text = "\"%s\"" % p.complaint
	call_btn.text = "CALL IN"
	serving.text = "NOW SERVING\n%02d" % (int(Game.data.get("served", 0)) + 1)

func _on_call() -> void:
	Sfx.play("bell", 0.8)
	if queue.is_empty():
		call_patient.emit({})
		return
	call_patient.emit(queue[0])

func _open_shop() -> void:
	Sfx.play("click")
	if shop:
		shop.queue_free()
	shop = PanelContainer.new()
	shop.add_theme_stylebox_override("panel", UiKit.flat(Color(0.06, 0.07, 0.09, 0.97), 34, Color(1, 1, 1, 0.1)))
	shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.offset_left = 40
	shop.offset_right = -40
	shop.offset_top = 200
	shop.offset_bottom = -50
	ui.add_child(shop)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	shop.add_child(v)
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var t := UiKit.label("CLINIC UPGRADES", 56, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	hdr.add_child(UiKit.label("$%d" % int(Game.data.money), 54, Color(0.55, 1, 0.65)))
	for u in Game.UPGRADES:
		var lv := Game.up(u.id)
		var maxed: bool = lv >= u.costs.size()
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiKit.flat(Color(1, 1, 1, 0.05), 24))
		v.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		row.add_child(h)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(info)
		info.add_child(UiKit.label("%s  %s" % [u.name, "●".repeat(lv) + "○".repeat(u.costs.size() - lv)], 42, Color.WHITE))
		var d := UiKit.label(u.desc, 32, Color(1, 1, 1, 0.6))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(560, 0)
		info.add_child(d)
		var b := UiKit.button("MAX" if maxed else "$%d" % int(u.costs[lv]), 40, not maxed and int(Game.data.money) >= int(u.costs[mini(lv, u.costs.size() - 1)]))
		b.custom_minimum_size = Vector2(230, 120)
		b.disabled = maxed or int(Game.data.money) < int(u.costs[mini(lv, u.costs.size() - 1)])
		var uid: String = u.id
		b.pressed.connect(func():
			if Game.buy(uid):
				Sfx.play("win", 0.7)
				money_lbl.text = "$%d" % int(Game.data.money)
				_open_shop())
		h.add_child(b)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var close := UiKit.button("BACK TO LOBBY", 46, true)
	close.custom_minimum_size = Vector2(0, 140)
	close.pressed.connect(func():
		Sfx.play("click")
		shop.queue_free()
		shop = null)
	v.add_child(close)
