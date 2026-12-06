class_name CanalGame
extends Node3D
## The otoscope view: steer instruments inside a 3D ear canal and clear it out.

signal finished(result: Dictionary)

enum { CURETTE, TWEEZERS, SUCTION, IRRIGATOR }
const TOOL_NAMES := ["CURETTE", "TWEEZERS", "SUCTION", "IRRIGATOR"]
enum { RES_NONE, RES_CLEARED, RES_TIMEOUT, RES_WALKOUT }
const REACH := 0.26
const TOOL_R := 0.022
const EXIT_S := -0.08

var patient: Dictionary
var gross := 0
var canal: EarCanal
var items: Array[EarItem] = []
var carried: Array[EarItem] = []
var cam: Camera3D
var spot: SpotLight3D
var tool_node: Node3D
var tool := SUCTION
var rng := RandomNumberGenerator.new()

# control state
var depth := -0.5
var off := Vector2(0.0, -0.05)
var steer_index := -1
var depth_index := -1
var finger_down := false
var autoplay := false
var look_sm := Vector3.ZERO
var prev_tip := Vector3.ZERO
var squish_cd := 0.0
var off_in := Vector2.ZERO     # raw input targets; off/depth ease toward them
var depth_in := -0.6
var input_init := false

# game state
var pain := 0.0
var shake := 0.0
var t_elapsed := 0.0
var time_left := 90.0
var flinches := 0
var score := 0
var chain := 0
var mult := 1.0
var last_removal := -99.0
var total_mass := 0.0
var removed_mass := 0.0
var removed_count := 0
var pull_item: EarItem
var grab_pos := Vector3.ZERO
var pull_time := 0.0
var stretch := 0.0
var strand: MeshInstance3D
var strand_mat: StandardMaterial3D
var result := RES_NONE
var end_timer := 0.0
var done := false
var sucking := false
var spraying := false
var drum_cd := 0.0
var scrape_cd := 0.0
var wrong_cd := 0.0
var near_drum_cd := 0.0
var tip := Vector3.ZERO
var s_tip := 0.0
var contact := 0.0
var drum_contact := false
var water: CPUParticles3D
var suck_fx: CPUParticles3D
var hud: CanalHud
var scope_mat: ShaderMaterial
var tutorial := 0
var moved := 0.0

func setup(p: Dictionary, gross_level: int) -> void:
	patient = p
	gross = gross_level
	rng.seed = int(p.get("seed", 1)) * 13 + gross_level

func _ready() -> void:
	_build_world()
	_build_items()
	for it in items:
		total_mass += it.mass
	time_left = float(patient.get("time", 90)) + 15.0 * Game.up("clock")
	patient = patient.duplicate()
	patient.pain_scale = float(patient.get("pain_scale", 1.0)) * (1.0 - 0.2 * Game.up("gel"))
	_build_hud()
	set_tool(int(patient.get("start_tool", SUCTION)))
	if int(patient.get("tutorial", 0)) == 1:
		tutorial = 1
		hud.hint("Left thumb: drag to aim the tool. Right edge: slide up to go deeper.", 99.0)
	else:
		hud.hint(String(patient.get("tip", "")), 6.0)

# ---------------- world ----------------
func _build_world() -> void:
	var c: Dictionary = patient.canal
	canal = EarCanal.new()
	canal.age = c.get("age", 0.3)
	canal.hair_amount = c.get("hair", 0.0)
	canal.skin_tone = c.get("tone", 0)
	canal.seed_val = c.get("seed", 1)
	canal.length = c.get("length", 3.0)
	canal.base_radius = c.get("radius", 0.34)
	canal.wiggle = c.get("wiggle", 1.0)
	canal.inflamed = 0.6 if gross >= 2 else 0.0
	add_child(canal)
	canal.build()

	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.012, 0.01)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.25, 0.2)
	e.ambient_light_energy = 0.08
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	e.glow_intensity = 0.3
	e.glow_hdr_threshold = 0.9
	e.glow_bloom = 0.05
	# depth haze: the canal falls off into warm darkness instead of a flat tube
	e.fog_enabled = true
	e.fog_light_color = Color(0.16, 0.05, 0.035)
	e.fog_density = 0.2
	e.fog_sky_affect = 0.0
	e.adjustment_enabled = false
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.08
	we.environment = e
	add_child(we)

	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 74 + 4 * Game.up("lamp")
	cam.near = 0.004
	cam.far = 12
	cam.current = true
	add_child(cam)
	spot = SpotLight3D.new()
	spot.light_color = Color(1.0, 0.92, 0.8)
	spot.light_energy = 2.2 + 0.5 * Game.up("lamp")
	spot.spot_angle = 44.0 + 4.0 * Game.up("lamp")
	spot.spot_range = 5.0

	spot.spot_attenuation = 1.2
	spot.spot_angle_attenuation = 1.6
	spot.shadow_enabled = true
	spot.position = Vector3(0.03, -0.02, 0)
	cam.add_child(spot)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.8, 0.7)
	fill.light_energy = 0.25
	fill.omni_range = 1.5
	cam.add_child(fill)

	strand_mat = StandardMaterial3D.new()
	strand_mat.roughness = 0.15
	strand_mat.clearcoat_enabled = true
	strand = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 12
	cm.rings = 4
	strand.mesh = cm
	strand.material_override = strand_mat
	strand.visible = false
	add_child(strand)

	water = CPUParticles3D.new()
	water.emitting = false
	water.amount = 220
	water.lifetime = 0.45
	water.local_coords = false
	water.direction = Vector3(0, 0, -1)
	water.spread = 9.0
	water.initial_velocity_min = 2.2
	water.initial_velocity_max = 3.0
	water.gravity = Vector3(0, -0.6, 0)
	water.scale_amount_min = 0.5
	water.scale_amount_max = 1.2
	var drop := SphereMesh.new()
	drop.radius = 0.006
	drop.height = 0.012
	drop.radial_segments = 8
	drop.rings = 4
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.85, 0.95, 1.0, 0.45)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.rim_enabled = true
	drop.material = wm
	water.mesh = drop
	add_child(water)

	suck_fx = CPUParticles3D.new()
	suck_fx.emitting = false
	suck_fx.amount = 60
	suck_fx.lifetime = 0.25
	suck_fx.local_coords = false
	suck_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	suck_fx.emission_sphere_radius = 0.04
	suck_fx.radial_accel_min = -18.0
	suck_fx.radial_accel_max = -12.0
	suck_fx.gravity = Vector3.ZERO
	var bit := SphereMesh.new()
	bit.radius = 0.003
	bit.height = 0.006
	bit.radial_segments = 6
	bit.rings = 3
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.9, 0.65, 0.2)
	bit.material = bm
	suck_fx.mesh = bit
	add_child(suck_fx)

# ---------------- items ----------------
func _wax_material(type: int, rng2: RandomNumberGenerator) -> ShaderMaterial:
	var tx := TexLib.all_textures()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wax.gdshader")
	m.set_shader_parameter("noise_tex", tx.wax_noise)
	m.set_shader_parameter("noise_nrm", tx.wax_nrm)
	match type:
		EarItem.SOFT:
			var golden := rng2.randf()
			m.set_shader_parameter("color_a", Color(0.95, 0.66, 0.16).lerp(Color(0.85, 0.5, 0.12), golden))
			m.set_shader_parameter("color_b", Color(0.6, 0.32, 0.05))
			m.set_shader_parameter("glossy", 0.9)
		EarItem.FLAKE:
			m.set_shader_parameter("color_a", Color(0.96, 0.9, 0.74))
			m.set_shader_parameter("color_b", Color(0.72, 0.62, 0.42))
			m.set_shader_parameter("glossy", 0.2)
			m.set_shader_parameter("crust", 0.3)
		EarItem.HARD, EarItem.PLUG:
			m.set_shader_parameter("color_a", Color(0.5, 0.29, 0.1))
			m.set_shader_parameter("color_b", Color(0.18, 0.09, 0.03))
			m.set_shader_parameter("glossy", 0.35)
			m.set_shader_parameter("crust", 0.85)
		EarItem.PUS:
			m.set_shader_parameter("color_a", Color(0.9, 0.86, 0.35))
			m.set_shader_parameter("color_b", Color(0.55, 0.6, 0.12))
			m.set_shader_parameter("glossy", 1.0)
	return m

func _build_items() -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = int(patient.get("seed", 1))
	var specs: Array = patient.items.duplicate()
	if gross >= 1:
		specs.append([EarItem.BUG, 1, 0.3, 0.8, 0.035, 0.035])
	if gross >= 2:
		specs.append([EarItem.PUS, 3, 0.4, 0.95, 0.05, 0.08])
	var plug_s := -99.0
	for spec in specs:
		if int(spec[0]) == EarItem.PLUG:
			plug_s = float(spec[2]) * canal.length
	for spec in specs:
		for k in int(spec[1]):
			var it := EarItem.new()
			it.type = spec[0]
			it.s = r2.randf_range(spec[2], spec[3]) * canal.length
			if it.type != EarItem.PLUG:
				for attempt in 20:
					if absf(it.s - plug_s) > 0.5:
						break
					it.s = r2.randf_range(spec[2], spec[3]) * canal.length
			it.ang = r2.randf() * TAU
			it.size = r2.randf_range(spec[4], spec[5])
			if it.type == EarItem.SOFT or it.type == EarItem.PUS:
				it.hardness = 0.4
			elif it.type == EarItem.FLAKE:
				it.hardness = 0.3
			elif it.type == EarItem.BEAD or it.type == EarItem.BUG:
				it.hardness = 0.2
			_make_item_node(it, r2)
			items.append(it)

func _make_item_node(it: EarItem, r2: RandomNumberGenerator) -> void:
	var fwd := canal.tangent(it.s)
	match it.type:
		EarItem.HAIR:
			var root := canal.wall_point(it.s, it.ang, 0.003)
			var inn := canal.inward(it.s, it.ang)
			var dir := (inn * 0.9 - fwd * r2.randf_range(0.2, 0.7)).normalized()
			var bend := Vector3(r2.randf_range(-1, 1), r2.randf_range(-1, 1), r2.randf_range(-1, 1)) * 0.8
			it.hair_pts = EarCanal.strand_points(root, dir, bend, it.size * 3.5, 8)
			it.hair_color = Color(0.4, 0.37, 0.33).lerp(Color(0.08, 0.06, 0.04), r2.randf())
			it.anchor = root
			it.mass = 0.5
			var mi := MeshInstance3D.new()
			var hm := StandardMaterial3D.new()
			hm.vertex_color_use_as_albedo = true
			hm.roughness = 0.35
			mi.material_override = hm
			it.node = mi
			add_child(mi)
			_rebuild_hair(it, it.hair_pts)
			return
		EarItem.BEAD:
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			var mi := MeshInstance3D.new()
			mi.mesh = sm
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.95, 0.25, 0.5)
			bm.roughness = 0.05
			bm.clearcoat_enabled = true
			mi.material_override = bm
			it.node = mi
			add_child(mi)
			var c := canal.center(it.s) + canal.frame(it.s).x * r2.randf_range(-0.05, 0.05)
			it.anchor = c
			mi.global_position = c
			mi.scale = Vector3.ONE * it.size
			it.mass = 1.5
			return
		EarItem.BUG:
			it.node = _make_bug()
			add_child(it.node)
			it.mass = 1.0
			it.bug_dir = 1.0 if r2.randf() < 0.5 else -1.0
			_place_bug(it)
			return
	var flake := it.type == EarItem.FLAKE
	var lump := 0.12 if it.type == EarItem.SOFT or it.type == EarItem.PUS else 0.22
	var mesh := BlobMesh.make(r2.randi(), lump, 0.65, 18, 28, flake)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	it.mat = _wax_material(it.type, r2)
	match it.type:
		EarItem.SOFT: it.soft_base = r2.randf_range(0.7, 1.0)
		EarItem.PUS: it.soft_base = 1.0
		EarItem.FLAKE: it.soft_base = r2.randf_range(0.08, 0.2)
		EarItem.HARD: it.soft_base = r2.randf_range(0.05, 0.25)
		EarItem.PLUG: it.soft_base = 0.15
	it.mat.set_shader_parameter("softness", it.soft_base)
	mi.material_override = it.mat
	it.node = mi
	add_child(mi)
	if it.type == EarItem.PLUG:
		it.size = canal.profile(it.s) * 1.08
		var b := canal.frame(it.s)
		it.anchor = canal.center(it.s)
		mi.global_transform = Transform3D(Basis(b.x, b.z, -b.y).scaled(Vector3(it.size, it.size * 1.3, it.size)), it.anchor)
		it.mass = 10.0
		return
	var pos := canal.wall_point(it.s, it.ang, it.size * 0.35)
	var up := canal.inward(it.s, it.ang)
	var x := fwd.cross(up).normalized()
	var z := x.cross(up).normalized()
	it.anchor = pos
	mi.global_transform = Transform3D(Basis(x, up, z).scaled(Vector3(it.size * 1.3, it.size, it.size * 1.6)), pos)
	it.mass = pow(it.size / 0.07, 2.0)

func _rebuild_hair(it: EarItem, pts: PackedVector3Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var root := pts[0]
	var dir := (pts[1] - pts[0]).normalized()
	# re-add as a strand following the given points
	var sides := 5
	var prev := PackedVector3Array()
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var a := t.cross(Vector3.UP)
		if a.length() < 0.1:
			a = t.cross(Vector3.RIGHT)
		a = a.normalized()
		var bb := t.cross(a).normalized()
		var r := 0.0032 * (1.0 - float(i) / pts.size() * 0.8)
		var ring := PackedVector3Array()
		for k in sides:
			var an := TAU * k / sides
			ring.append(pts[i] + (a * cos(an) + bb * sin(an)) * r)
		if i > 0:
			for k in sides:
				var k2 := (k + 1) % sides
				for v in [prev[k], ring[k], prev[k2], prev[k2], ring[k], ring[k2]]:
					st.set_color(it.hair_color)
					st.add_vertex(v)
		prev = ring
	st.generate_normals()
	(it.node as MeshInstance3D).mesh = st.commit()
	it.node.global_transform = Transform3D.IDENTITY

func _make_bug() -> Node3D:
	var root := Node3D.new()
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.22, 0.13, 0.06)
	shell.roughness = 0.15
	shell.clearcoat_enabled = true
	shell.metallic = 0.2
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.02
	sm.height = 0.03
	body.mesh = sm
	body.scale = Vector3(1.0, 0.7, 1.6)
	body.material_override = shell
	root.add_child(body)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.009
	hm.height = 0.016
	head.mesh = hm
	head.position = Vector3(0, 0.002, -0.032)
	head.material_override = shell
	root.add_child(head)
	var leg := StandardMaterial3D.new()
	leg.albedo_color = Color(0.12, 0.07, 0.03)
	for i in 3:
		for sgn in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.name = "Leg%d%d" % [i, int(sgn)]
			pivot.position = Vector3(sgn * 0.012, -0.004, -0.014 + i * 0.014)
			root.add_child(pivot)
			ToolModels.rod(pivot, Vector3.ZERO, Vector3(sgn * 0.022, -0.012, (i - 1) * 0.01), 0.0012, 0.0016, leg, 5)
	for sgn in [-1.0, 1.0]:
		ToolModels.rod(root, Vector3(sgn * 0.004, 0.004, -0.038), Vector3(sgn * 0.016, 0.012, -0.065), 0.0006, 0.0009, leg, 4)
	return root

func _place_bug(it: EarItem) -> void:
	var up := canal.inward(it.s, it.ang)
	var pos := canal.wall_point(it.s, it.ang, 0.012)
	var fwd := canal.tangent(it.s) * it.bug_dir
	var x := up.cross(fwd).normalized()
	var z := x.cross(up).normalized()
	# bug model faces -Z
	it.node.global_transform = Transform3D(Basis(x, up, -z * -1.0), pos)
	it.node.look_at(pos + fwd, up)
	it.anchor = pos

# ---------------- HUD ----------------
func _build_hud() -> void:
	var scope_layer := CanvasLayer.new()
	scope_layer.layer = 1
	add_child(scope_layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope_mat = ShaderMaterial.new()
	scope_mat.shader = load("res://shaders/scope.gdshader")
	rect.material = scope_mat
	scope_layer.add_child(rect)
	hud = CanalHud.new()
	hud.game = self
	add_child(hud)

func set_tool(t: int) -> void:
	if t == tool and tool_node:
		return
	if pull_item:
		_release_pull()
	if not carried.is_empty() and tool_node:
		_drop_carried()
		hud.hint("Switching tools dropped what you were holding!", 1.8)
	tool = t
	if tool_node:
		tool_node.queue_free()
	tool_node = ToolModels.build(tool)
	add_child(tool_node)
	Sfx.play("click", 0.6)
	if hud:
		hud.refresh_tools()

# ---------------- input ----------------
func _unhandled_input(ev: InputEvent) -> void:
	if result != RES_NONE or autoplay:
		return
	var vs := get_viewport().get_visible_rect().size
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if ev.position.x > vs.x * 0.8 and depth_index == -1:
				depth_index = ev.index
			elif steer_index == -1:
				steer_index = ev.index
				finger_down = true
		else:
			if ev.index == depth_index:
				depth_index = -1
			if ev.index == steer_index:
				steer_index = -1
				finger_down = false
	elif ev is InputEventScreenDrag:
		var k := 1080.0 / vs.x
		if ev.index == steer_index:
			off_in += Vector2(ev.relative.x, -ev.relative.y) * 0.0011 * k
			moved += ev.relative.length()
		elif ev.index == depth_index:
			depth_in += -ev.relative.y * 0.0042 * k

# ---------------- update ----------------
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if done:
		return
	if result != RES_NONE:
		end_timer += dt
		if end_timer > 1.6:
			done = true
			Sfx.stop_loops()
			finished.emit(make_result())
		_update_view(dt)
		return
	t_elapsed += dt
	time_left -= dt
	if time_left <= 0.0:
		time_left = 0.0
		_end(RES_TIMEOUT)
		return
	squish_cd -= dt
	drum_cd -= dt; scrape_cd -= dt; wrong_cd -= dt; near_drum_cd -= dt
	if autoplay or not input_init:
		off_in = off
		depth_in = depth
		input_init = true
	else:
		# critically damped easing toward the finger: removes touch jitter but stays responsive
		var ke := 1.0 - exp(-dt * 16.0)
		off = off.lerp(off_in, ke)
		depth = lerpf(depth, depth_in, 1.0 - exp(-dt * 12.0))
	_constrain(dt)
	if not autoplay:
		depth_in = clampf(depth_in, -0.75, depth + 0.04)
		var lim_in := canal.wall_radius(s_tip, atan2(off_in.y, off_in.x)) - TOOL_R + 0.012
		if s_tip < -0.05:
			lim_in = maxf(lim_in, 0.3)
		if off_in.length() > lim_in:
			off_in = off_in.normalized() * lim_in
	_update_view(dt)

	sucking = false
	spraying = false
	if pull_item:
		_update_pull(dt)
	elif finger_down and (tool == CURETTE or tool == TWEEZERS):
		_try_grab()
	if finger_down and tool == SUCTION:
		sucking = true
		_do_suction(dt)
	if finger_down and tool == IRRIGATOR:
		spraying = true
		_do_spray(dt)
	water.emitting = spraying
	suck_fx.emitting = sucking and suck_fx.emitting
	Sfx.loop("suck", sucking, 0.5)
	Sfx.loop("water", spraying, 0.45)

	for it in carried:
		it.node.global_position = tip + it.carry_offset
		if it.type == EarItem.HAIR:
			var pts := PackedVector3Array()
			for i in it.hair_pts.size():
				pts.append(tip + (it.hair_pts[i] - it.hair_pts[0]) * 0.9)
			_rebuild_hair(it, pts)
	if not carried.is_empty() and s_tip < EXIT_S:
		_bank_carried()

	_update_bugs(dt)
	_glob_physics(dt)

	pain = maxf(0.0, pain - dt * 9.0)
	if pain >= 100.0:
		_flinch()
	shake = maxf(0.0, shake - dt)
	if chain > 0 and t_elapsed - last_removal > 4.0:
		chain = 0
		mult = 1.0
	_tutorial_step()
	var all_gone := true
	for it in items:
		if it.state != EarItem.GONE:
			all_gone = false
			break
	if all_gone:
		_end(RES_CLEARED)
	scope_mat.set_shader_parameter("pain", clampf((pain - 40.0) / 60.0, 0.0, 1.0) * (0.6 + 0.4 * sin(t_elapsed * 10.0)))
	scope_mat.set_shader_parameter("time_s", t_elapsed)
	var vs := get_viewport().get_visible_rect().size
	scope_mat.set_shader_parameter("aspect", vs.x / vs.y)
	hud.update_hud()

func _constrain(dt: float) -> void:
	contact = 0.0
	drum_contact = false
	var max_depth := canal.length - 0.03 - REACH
	for it in items:
		if it.blocker():
			max_depth = minf(max_depth, it.s - it.size * 0.6 - REACH)
	if depth > max_depth:
		if depth > canal.length - 0.03 - REACH + 0.0001:
			drum_contact = true
		depth = max_depth
	depth = clampf(depth, -0.75, max_depth)
	s_tip = depth + REACH
	var r := off.length()
	var ang := atan2(off.y, off.x)
	var lim := canal.wall_radius(s_tip, ang) - TOOL_R
	if s_tip < -0.05:
		lim = maxf(lim, 0.3)
	if r > lim:
		contact = r - lim
		off = off.normalized() * lim
	var b := canal.frame(s_tip)
	tip = canal.center(s_tip) + b.x * off.x + b.y * off.y
	if drum_contact and drum_cd <= 0.0:
		drum_cd = 0.7
		pain += 28.0 * float(patient.get("pain_scale", 1.0))
		hud.popup("OUCH! EARDRUM!", Color(1, 0.3, 0.3))
		Sfx.play("ouch")
		Sfx.buzz(120)
		shake = 0.25
	if contact > 0.0015 and s_tip > 0.02:
		var on_wax := false
		for it in items:
			if it.state == EarItem.ATTACHED and it.hit(tip) < TOOL_R:
				on_wax = true
				break
		pain += (minf(contact, 0.05) * 140.0 + dt * 4.0) * float(patient.get("pain_scale", 1.0)) * (0.3 if on_wax else 1.0)
		if scrape_cd <= 0.0:
			scrape_cd = 0.12
			Sfx.play("scrape", 0.5, randf_range(0.9, 1.2))
			Sfx.buzz(12)
			if gross >= 2 and pain > 35.0 and randf() < 0.45:
				_blood_speck()

func _blood_speck() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = randf_range(0.004, 0.009)
	sm.height = sm.radius * 0.6
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.02, 0.02)
	m.roughness = 0.1
	mi.material_override = m
	add_child(mi)
	var ang := atan2(off.y, off.x)
	mi.global_position = canal.wall_point(s_tip, ang, 0.002)

func _update_view(dt: float) -> void:
	var b := canal.frame(depth)
	# the scope rides behind the instrument and leans toward wherever the tip is
	var target_pos := canal.center(depth) + b.x * off.x * 0.55 + b.y * (off.y * 0.55 + 0.012)
	var k := 1.0 - exp(-dt * 11.0)
	if cam.global_position == Vector3.ZERO:
		k = 1.0
	cam.global_position = cam.global_position.lerp(target_pos, k)
	var look := tip.lerp(canal.center(s_tip + 0.3), 0.15)
	look_sm = look if look_sm == Vector3.ZERO else look_sm.lerp(look, 1.0 - exp(-dt * 9.0))
	var desired := cam.global_transform.looking_at(look_sm, b.y)
	cam.global_transform = cam.global_transform.interpolate_with(desired, k)
	if shake > 0.0:
		cam.global_position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * shake * 0.03
	# instrument: tip at `tip`, body running back past the camera and down
	var back := cam.global_position - cam.global_transform.basis.y * 0.16 + cam.global_transform.basis.z * 0.25
	var zdir := (back - tip).normalized()
	var ydir := cam.global_transform.basis.y
	var xdir := ydir.cross(zdir).normalized()
	ydir = zdir.cross(xdir).normalized()
	tool_node.global_transform = Transform3D(Basis(xdir, ydir, zdir), tip)
	if tool == TWEEZERS:
		var closed := pull_item != null or not carried.is_empty()
		for n in tool_node.get_children():
			if n.name.begins_with("Prong"):
				n.rotation.y = lerpf(n.rotation.y, 0.0 if closed else (0.06 if n.name.ends_with("-1") else -0.06), 0.3)
	water.global_transform = Transform3D(Basis(xdir, ydir, zdir), tip)
	suck_fx.global_position = tip

# ---------------- tools ----------------
func _try_grab() -> void:
	var best: EarItem = null
	var bd := 1e9
	for it in items:
		if it.state != EarItem.ATTACHED:
			continue
		var d := it.hit(tip)
		if d >= 0.025:
			continue
		if it.grabbable_by(tool) and it.pull_needed() >= 0.0:
			d -= 1000.0
		if d < bd:
			bd = d
			best = it
	if best == null:
		return
	if not best.grabbable_by(tool):
		if wrong_cd <= 0.0:
			wrong_cd = 1.5
			var why := ""
			if best.type == EarItem.SOFT and tool == TWEEZERS:
				why = "Soft wax slips through tweezers. "
			elif best.type == EarItem.HAIR:
				why = "The curette can't grip a hair. "
			elif best.type == EarItem.BUG:
				why = "It's alive! "
			hud.hint(why + "Try the %s on the %s." % [TOOL_NAMES[best.best_tool()], EarItem.NAMES[best.type]], 2.2)
			best.wobble = 0.6
		return
	if best.pull_needed() < 0.0:
		if wrong_cd <= 0.0:
			wrong_cd = 1.5
			hud.hint("Rock hard! Soak it with the IRRIGATOR until it glistens.", 2.5)
			Sfx.play("scrape", 0.8, 0.6)
			best.wobble = 0.8
			pain += 6.0 * float(patient.get("pain_scale", 1.0))
		return
	pull_item = best
	best.state = EarItem.PULLING
	grab_pos = tip
	pull_time = 0.0
	stretch = 0.0
	Sfx.play("grab", 0.7)
	Sfx.buzz(10)

## Squish, sway and crack wax depending on how soft each glob is.
func _glob_physics(dt: float) -> void:
	var tip_vel := (tip - prev_tip) / maxf(dt, 0.001)
	prev_tip = tip
	for it in items:
		if it.wobble > 0.0:
			it.wobble = maxf(0.0, it.wobble - dt * 2.5)
		if not it.is_glob() or it.mat == null or it.state == EarItem.GONE:
			continue
		var soft := it.softness()
		it.mat.set_shader_parameter("softness", soft)
		var inv := it.node.global_transform.affine_inverse()
		var local_tip := inv * tip
		var press_t := 0.0
		if it.state == EarItem.ATTACHED:
			var d := it.hit(tip)
			if d < TOOL_R * 1.6:
				press_t = clampf((TOOL_R * 1.6 - d) / maxf(it.size, 0.01) * 2.2, 0.0, 0.9) * (0.25 + 0.75 * soft)
				# moving the tool through it drags the jelly along
				var lv := inv.basis * tip_vel
				it.jig_v += lv.limit_length(4.0) * dt * 6.0 * soft
				if press_t > 0.2 and squish_cd <= 0.0 and soft > 0.5:
					squish_cd = 0.35
					Sfx.play("squelch", 0.25 + 0.3 * press_t, randf_range(1.1, 1.5))
					Sfx.buzz(8)
		if it.wobble > 0.0:
			it.jig_v += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * it.wobble * dt * 30.0 * (0.2 + soft)
		it.press = lerpf(it.press, press_t, 1.0 - exp(-dt * 18.0))
		# damped spring: soft wax wobbles slowly and long, hard wax barely moves
		var kk := lerpf(900.0, 160.0, soft)
		var damp := lerpf(40.0, 7.0, soft)
		it.jig_v += (-it.jig * kk - it.jig_v * damp) * dt
		it.jig += it.jig_v * dt
		it.jig = it.jig.limit_length(0.35 * soft + 0.03)
		it.mat.set_shader_parameter("press_pos", local_tip.limit_length(1.2))
		it.mat.set_shader_parameter("press_amt", it.press)
		it.mat.set_shader_parameter("jiggle", it.jig)
		it.mat.set_shader_parameter("crack", it.crack)
		if it != pull_item and it.state == EarItem.ATTACHED:
			it.mat.set_shader_parameter("pull_amount", it.pull_vis)
			it.pull_vis = lerpf(it.pull_vis, 0.0, 1.0 - exp(-dt * 7.0))
		
func _chips(at: Vector3, it: EarItem, n: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.9
	p.explosiveness = 0.95
	p.local_coords = false
	p.spread = 70.0
	p.direction = canal.inward(it.s, it.ang) if it.type != EarItem.PLUG else -canal.tangent(it.s)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, -1.6, 0)
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var m := BoxMesh.new()
	m.size = Vector3(0.007, 0.003, 0.006)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.86, 0.7) if it.type == EarItem.FLAKE else Color(0.55, 0.34, 0.14)
	mat.roughness = 0.6
	m.material = mat
	p.mesh = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

func _update_pull(dt: float) -> void:
	var it := pull_item
	if not finger_down:
		_release_pull()
		return
	pull_time += dt
	var need := it.pull_needed()
	stretch = tip.distance_to(grab_pos) / need
	# visual stretch
	var dir := tip - it.anchor
	if it.type == EarItem.HAIR:
		var pts := PackedVector3Array()
		var n := it.hair_pts.size()
		for i in n:
			var f := float(i) / (n - 1)
			pts.append(it.hair_pts[0].lerp(tip, f) + (it.hair_pts[i] - it.hair_pts[0].lerp(it.hair_pts[n - 1], f)) * (1.0 - minf(1.0, stretch)) * 0.5)
		_rebuild_hair(it, pts)
	elif it.type != EarItem.BUG:
		var soft := it.softness()
		if it.mat:
			var local := it.node.global_transform.basis.inverse() * dir
			it.mat.set_shader_parameter("pull_dir", local)
			# soft wax stretches into a long gooey neck, hard wax barely gives before it breaks
			it.mat.set_shader_parameter("pull_amount", minf(1.0, stretch) * lerpf(0.12, 0.95, soft))
		if soft > 0.45 or it.type == EarItem.FLAKE:
			if it.type == EarItem.FLAKE:
				strand.visible = false
			else:
				_show_strand(it.anchor, tip, it.size * 0.32 * (1.0 - 0.75 * minf(1.0, stretch)) * soft, it)
		else:
			strand.visible = false
			# hard wax: cracks spread and chips fly as you lever it
			it.crack = maxf(it.crack, minf(1.0, stretch * 1.2))
			var stage := int(stretch * 3.0)
			if stage > it.chips_done:
				it.chips_done = stage
				_chips(it.center(), it, 6 + stage * 3)
				Sfx.play("scrape", 0.9, 0.55 + stage * 0.12)
				Sfx.play("click", 0.5, 0.6)
				Sfx.buzz(25 + stage * 10)
				shake = maxf(shake, 0.06 * stage)
				hud.popup("CRACK!" if stage >= 2 else "crack", Color(0.95, 0.72, 0.4))
	if stretch >= 1.0:
		_pop_item(it)
	elif int(pull_time * 10.0) % 2 == 0 and stretch > 0.4:
		Sfx.buzz(5)

func _show_strand(a: Vector3, b: Vector3, r: float, it: EarItem) -> void:
	if it.type == EarItem.BEAD or it.type == EarItem.FLAKE:
		strand.visible = false
		return
	strand.visible = true
	strand_mat.albedo_color = Color(0.85, 0.55, 0.15) if it.type == EarItem.SOFT else Color(0.35, 0.2, 0.08)
	var mid := (a + b) * 0.5
	var dir := b - a
	var l := dir.length()
	if l < 0.001:
		strand.visible = false
		return
	var y := dir / l
	var x := y.cross(Vector3.UP)
	if x.length() < 0.1:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	strand.global_transform = Transform3D(Basis(x * r, y * l, z * r), mid)

func _release_pull() -> void:
	if pull_item:
		pull_item.state = EarItem.ATTACHED
		pull_item.wobble = 1.0
		if pull_item.mat:
			pull_item.mat.set_shader_parameter("pull_amount", 0.0)
		if pull_item.type == EarItem.HAIR:
			_rebuild_hair(pull_item, pull_item.hair_pts)
		pull_item = null
	strand.visible = false
	stretch = 0.0

func _pop_item(it: EarItem) -> void:
	pull_item = null
	strand.visible = false
	stretch = 0.0
	it.state = EarItem.CARRIED
	if it.mat:
		it.mat.set_shader_parameter("pull_amount", 0.0)
		it.mat.set_shader_parameter("press_amt", 0.0)
	it.jig_v += Vector3(0, 0, 2.5) * it.softness()
	if it.softness() < 0.45 and it.type in [EarItem.HARD, EarItem.PLUG, EarItem.FLAKE]:
		_chips(it.center(), it, 22 if it.type == EarItem.PLUG else 12)
	var offv := it.center() - tip
	it.carry_offset = offv.normalized() * minf(offv.length(), it.size * 0.3) if it.type != EarItem.HAIR else Vector3.ZERO
	if it.type != EarItem.HAIR:
		it.node.scale *= 0.6
	it.removed_with = tool
	it.smooth = pull_time < 0.9 and it.type != EarItem.PLUG
	carried.append(it)
	_burst(it.anchor, it)
	var pitch := 0.6 if it.type == EarItem.PLUG else 1.4 - minf(0.7, it.size * 6.0)
	Sfx.play("pop", 1.0, pitch)
	if it.type == EarItem.SOFT or it.type == EarItem.PLUG:
		Sfx.play("squelch", 0.7, pitch)
	Sfx.buzz(160 if it.type == EarItem.PLUG else 30)
	var word := "POP!"
	if it.type == EarItem.PLUG:
		word = "MASSIVE!"
		shake = 0.4
	elif it.type == EarItem.BUG:
		word = "GOTCHA!"
	elif it.type == EarItem.HAIR:
		word = "YOINK!"
	elif it.smooth:
		word = "SMOOTH!"
	hud.popup(word, Color(1, 0.85, 0.3) if it.type == EarItem.PLUG else Color.WHITE)
	if tutorial == 3:
		tutorial = 4
		hud.hint("Now slide the right edge DOWN to carry it out of the ear and bank it!", 99.0)
	elif carried.size() == 1 and tutorial == 0:
		hud.hint("Slide back out of the ear to bank it.", 2.0)

func _burst(at: Vector3, it: EarItem) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 40 if it.type == EarItem.PLUG else 14
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0, -1.0, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	var m := SphereMesh.new()
	m.radius = 0.004
	m.height = 0.007
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.55, 0.15) if it.type in [EarItem.SOFT, EarItem.PUS] else Color(0.4, 0.25, 0.12)
	m.material = mat
	p.mesh = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)

func _bank_carried() -> void:
	for it in carried:
		it.state = EarItem.GONE
		it.node.visible = false
		_award(it, it.removed_with)
	carried.clear()
	Sfx.play("bank", 0.9)
	if tutorial == 4:
		tutorial = 5
		hud.hint("Banked! Chain removals quickly for a COMBO. Don't poke the walls!", 4.0)

func _drop_carried() -> void:
	for it in carried:
		it.state = EarItem.ATTACHED
		it.loose = true
		it.anchor = it.node.global_position
		it.wobble = 1.0
		if it.type == EarItem.HAIR:
			var pts := PackedVector3Array()
			for i in it.hair_pts.size():
				pts.append(it.anchor + (it.hair_pts[i] - it.hair_pts[0]))
			it.hair_pts = pts
			_rebuild_hair(it, pts)
	carried.clear()

func _award(it: EarItem, used: int) -> void:
	removed_count += 1
	removed_mass += it.mass
	if t_elapsed - last_removal < 4.0:
		chain += 1
	else:
		chain = 1
	last_removal = t_elapsed
	mult = minf(1.0 + 0.5 * (chain - 1), 4.0)
	var base := float(EarItem.POINTS[it.type])
	if it.type in [EarItem.SOFT, EarItem.FLAKE, EarItem.HARD, EarItem.PUS]:
		base *= 0.6 + it.size / 0.12
	var pro := used == it.best_tool()
	if pro:
		base *= 1.5
	if it.smooth:
		base *= 1.25
	var pts := int(round(base * mult / 5.0)) * 5
	score += pts
	hud.popup("+%d%s" % [pts, " PRO" if pro else ""], Color(0.5, 1, 0.7) if pro else Color(1, 0.88, 0.45))
	if chain >= 2:
		hud.combo("COMBO x%s" % (str(int(mult)) if mult == floor(mult) else str(mult)))
		Sfx.play("combo", 0.7, 0.9 + chain * 0.05)

func _do_suction(dt: float) -> void:
	var too_hard := false
	var any := false
	for it in items:
		if it.state != EarItem.ATTACHED or it.type == EarItem.HAIR or it.type == EarItem.BUG:
			continue
		# measured against the original size so shrinking wax stays in range
		var d := it.center().distance_to(tip) - it.size
		if d > 0.05:
			continue
		if not it.suckable():
			too_hard = true
			continue
		any = true
		var speed := 1.4 if it.type == EarItem.PUS else (1.8 if it.type == EarItem.FLAKE else (0.5 if it.type == EarItem.HARD else 1.0))
		it.suck += dt * speed * (1.0 + 0.4 * Game.up("suction")) / (0.3 + it.size / 0.14) * (1.0 if d < 0.015 else 0.55)
		it.wobble = maxf(it.wobble, 0.25)
		if it.mat:
			it.mat.set_shader_parameter("suck", it.suck)
			var ld := it.node.global_transform.basis.inverse() * (tip - it.center())
			it.mat.set_shader_parameter("pull_dir", ld)
			it.pull_vis = maxf(it.pull_vis, (0.35 + 0.5 * it.softness()) * minf(1.0, it.suck * 3.0) * (0.8 + 0.2 * sin(t_elapsed * 40.0)))
		var sm := (suck_fx.mesh as SphereMesh).material as StandardMaterial3D
		sm.albedo_color = Color(0.9, 0.65, 0.2) if it.type != EarItem.PUS else Color(0.85, 0.85, 0.3)
		if it.suck >= 1.0:
			it.state = EarItem.GONE
			it.node.visible = false
			_award(it, SUCTION)
			Sfx.play("slurp", 0.9, randf_range(0.9, 1.2))
			Sfx.buzz(18)
			if tutorial == 2:
				tutorial = 3
				hud.hint("Nice! Now pick the CURETTE, hook a lump and pull it off the wall.", 99.0)
	suck_fx.emitting = any
	if too_hard and wrong_cd <= 0.0:
		wrong_cd = 1.8
		hud.hint("Too hard for suction. Use the CURETTE or soften it with water first.", 2.2)
	if s_tip > canal.length * 0.93:
		pain += dt * 14.0 * float(patient.get("pain_scale", 1.0))
		if near_drum_cd <= 0.0:
			near_drum_cd = 2.5
			hud.popup("SO LOUD!", Color(1, 0.45, 0.4))

func _do_spray(dt: float) -> void:
	var fwd := canal.tangent(s_tip)
	for it in items:
		if it.state != EarItem.ATTACHED:
			continue
		var v := it.center() - tip
		var d := v.length()
		if d > 0.9:
			continue
		var cosv := v.normalized().dot(fwd) if d > 0.001 else 1.0
		if cosv < 0.75 and d > it.size + 0.05:
			continue
		var before := it.hardness
		it.hardness = maxf(0.12, it.hardness - dt * 0.42 * (1.0 + 0.5 * Game.up("warm")) * (1.1 - d))
		if it.mat:
			it.mat.set_shader_parameter("wetness", 1.0 - it.hardness)
		if it.type == EarItem.PLUG and before > 0.5 and it.hardness <= 0.5:
			hud.popup("SOFTENED!", Color(0.55, 0.9, 1.0))
			Sfx.play("combo", 0.6, 0.8)
			hud.hint("It's loose! Grab the CURETTE, hook the plug and pull it back hard.", 3.0)
		if it.type == EarItem.HARD and before > 0.45 and it.hardness <= 0.45:
			hud.popup("softened", Color(0.55, 0.9, 1.0))
	if canal.length - s_tip < 0.7 and Game.up("warm") < 2:
		pain += dt * 16.0 * (1.0 - 0.5 * Game.up("warm")) * float(patient.get("pain_scale", 1.0))
		if near_drum_cd <= 0.0:
			near_drum_cd = 2.5
			hud.popup("BRR, COLD!", Color(0.55, 0.9, 1.0))

func _update_bugs(dt: float) -> void:
	for it in items:
		if it.type != EarItem.BUG or it.state != EarItem.ATTACHED:
			if it.type == EarItem.BUG and it.state == EarItem.CARRIED:
				it.leg_phase += dt * 40.0
				_wiggle_legs(it)
			continue
		var near := it.center().distance_to(tip)
		var scared := near < 0.25
		if rng.randf() < dt * 0.5:
			it.bug_dir = -it.bug_dir
		if scared:
			it.bug_dir = 1.0 if canal.tangent(it.s).dot(it.center() - tip) >= 0.0 else -1.0
		var speed := 0.22 if scared else 0.07
		it.s += it.bug_dir * speed * dt
		it.ang += sin(t_elapsed * 1.3 + it.leg_phase * 0.01) * dt * 0.4
		var lo := 0.15
		var hi := canal.length * 0.9
		for o in items:
			if o.type == EarItem.PLUG and o.state == EarItem.ATTACHED:
				if it.s < o.s:
					hi = minf(hi, o.s - o.size)
				else:
					lo = maxf(lo, o.s + o.size)
		if it.s < lo:
			it.s = lo
			it.bug_dir = 1.0
		if it.s > hi:
			it.s = hi
			it.bug_dir = -1.0
		it.leg_phase += dt * speed * 120.0
		_place_bug(it)
		_wiggle_legs(it)

func _wiggle_legs(it: EarItem) -> void:
	for n in it.node.get_children():
		if n.name.begins_with("Leg"):
			var i := int(String(n.name)[3])
			n.rotation.y = sin(it.leg_phase + i * 2.1) * 0.5

func _flinch() -> void:
	flinches += 1
	pain = 55.0
	shake = 0.7
	chain = 0
	mult = 1.0
	score = maxi(0, score - 150)
	_release_pull()
	_drop_carried()
	Sfx.play("ouch", 1.0, 0.8)
	Sfx.buzz(250)
	hud.popup("THAT'S IT, I'M LEAVING!" if flinches >= 3 else "AAARGH! (-150)", Color(1, 0.25, 0.25))
	hud.hint("The patient flinched! %d more and they walk out." % (3 - flinches), 2.5)
	if flinches >= 3:
		_end(RES_WALKOUT)

func _end(res: int) -> void:
	if result != RES_NONE:
		return
	result = res
	Sfx.stop_loops()
	water.emitting = false
	if res == RES_CLEARED:
		Sfx.play("win")
		hud.popup("EAR CLEARED!", Color(0.5, 1, 0.7))
	elif res == RES_TIMEOUT:
		hud.popup("TIME'S UP!", Color(1, 0.85, 0.3))

func _tutorial_step() -> void:
	if tutorial == 1 and moved > 300.0 and depth > 0.2:
		tutorial = 2
		hud.hint("You're in! Pick SUCTION and hold it right against the soft golden wax.", 99.0)

func clean_pct() -> float:
	return 1.0 if total_mass <= 0.0 else minf(1.0, removed_mass / total_mass)

func make_result() -> Dictionary:
	var stars := 0
	if result == RES_CLEARED:
		stars = 3 if flinches == 0 else 2
	elif result != RES_WALKOUT:
		stars = 2 if clean_pct() >= 0.85 else (1 if clean_pct() >= 0.5 else 0)
	return {
		"result": result, "score": score, "clean": clean_pct(), "flinches": flinches,
		"time_bonus": int(time_left) * 20 if result == RES_CLEARED else 0, "stars": stars,
	}
