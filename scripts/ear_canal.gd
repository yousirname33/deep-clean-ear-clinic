class_name EarCanal
extends Node3D
## Procedurally built 3D ear canal: a lumpy, curving tube that flares into the outer ear
## and ends at a tilted eardrum. Age controls wrinkles, hair and skin tone.

const S0 := -0.75          # where the outer-ear flare begins (camera side)
const SEG := 112           # vertices around the tube
const RINGS_PER_UNIT := 70.0

@export var length := 3.0
@export var base_radius := 0.34
@export var wiggle := 1.0
@export var age := 0.3
@export var seed_val := 1
@export var skin_tone := 0  # 0 light, 1 medium, 2 deep
@export var inflamed := 0.0
@export var hair_amount := 0.0  # 0..1 coarse hairs near the entrance

var _ph1 := 0.0
var _ph2 := 0.0
var _noise := FastNoiseLite.new()
var _fine := FastNoiseLite.new()
var skin_mat: ShaderMaterial
var drum_center := Vector3.ZERO
var drum_normal := Vector3.FORWARD

func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	_ph1 = rng.randf() * TAU
	_ph2 = rng.randf() * TAU
	_noise.seed = seed_val
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.1
	_noise.fractal_octaves = 3
	_fine.seed = seed_val + 1
	_fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_fine.frequency = 6.0
	_fine.fractal_octaves = 2
	for c in get_children():
		c.queue_free()
	_build_tube()
	_build_drum()
	_build_hair(rng)

# ---------- geometry helpers ----------
func center(s: float) -> Vector3:
	var e := clampf(s / 0.7, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	var x := 0.22 * sin(s * 1.5 + _ph1) - 0.22 * sin(_ph1)
	var y := 0.13 * sin(s * 2.2 + _ph2) - 0.13 * sin(_ph2)
	return Vector3(x * wiggle * e, y * wiggle * e, -s)

func tangent(s: float) -> Vector3:
	return (center(s + 0.01) - center(s - 0.01)).normalized()

func frame(s: float) -> Basis:
	# columns: x = side, y = up, z = -forward (Godot convention, looking down -z)
	var t := tangent(s)
	var up := Vector3.UP
	var x := up.cross(-t).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var y := (-t).cross(x).normalized()
	return Basis(x, y, -t)

func profile(s: float) -> float:
	if s < 0.0:
		var f := -s / -S0
		return base_radius * (1.0 + 2.3 * pow(f, 1.7))
	var u := s / length
	var r := 1.0 + 0.14 * exp(-pow(s / 0.45, 2.0)) - 0.2 * exp(-pow((u - 0.66) / 0.13, 2.0))
	if s > length:
		r *= clampf(1.0 - (s - length) / 0.32, 0.02, 1.0)
	return base_radius * r

func wall_radius(s: float, ang: float) -> float:
	var r := profile(s)
	var ell := 0.16 + age * 0.12
	r *= 1.0 + ell * cos(2.0 * (ang - 0.5 - s * 0.35))
	var p := Vector3(cos(ang) * 0.5, sin(ang) * 0.5, s * 0.8)
	r *= 1.0 + _noise.get_noise_3dv(p) * (0.16 + age * 0.08)
	r *= 1.0 + _fine.get_noise_3dv(p * 1.3) * (0.025 + age * 0.04)
	return r

func wall_point(s: float, ang: float, inset := 0.0) -> Vector3:
	var b := frame(s)
	var dir := b.x * cos(ang) + b.y * sin(ang)
	return center(s) + dir * (wall_radius(s, ang) - inset)

func inward(s: float, ang: float) -> Vector3:
	var b := frame(s)
	return -(b.x * cos(ang) + b.y * sin(ang))

# ---------- mesh ----------
func _build_tube() -> void:
	var s_end := length + 0.32
	var rings := int((s_end - S0) * RINGS_PER_UNIT)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in rings + 1:
		var s := S0 + (s_end - S0) * float(i) / rings
		var b := frame(s)
		var c := center(s)
		var flare := clampf(-s / -S0, 0.0, 1.0)
		for j in SEG + 1:
			var ang := TAU * float(j) / SEG
			var r := wall_radius(s, ang)
			var p := c + (b.x * cos(ang) + b.y * sin(ang)) * r
			# outer lip curls back toward the viewer like the concha rim
			p += -b.z * 0.0 + b.z * pow(flare, 3.0) * 0.25
			verts.append(p)
			uvs.append(Vector2(float(j) / SEG * 2.2, s))
			uv2s.append(Vector2(clampf(s / length, 0.0, 1.0), flare))
	for i in rings:
		for j in SEG:
			var a := i * (SEG + 1) + j
			var bb := a + SEG + 1
			# winding chosen so normals face into the lumen
			idx.append_array([a, bb, a + 1, a + 1, bb, bb + 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in verts.size():
		st.set_uv(uvs[k])
		st.set_uv2(uv2s[k])
		st.add_vertex(verts[k])
	for k in idx:
		st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Tube"
	mi.mesh = mesh
	skin_mat = ShaderMaterial.new()
	skin_mat.shader = load("res://shaders/skin.gdshader")
	var tx := TexLib.all_textures()
	skin_mat.set_shader_parameter("pores_tex", tx.pores)
	skin_mat.set_shader_parameter("veins_tex", tx.veins)
	skin_mat.set_shader_parameter("mottle_tex", tx.mottle)
	skin_mat.set_shader_parameter("detail_nrm", tx.detail_nrm)
	skin_mat.set_shader_parameter("wrinkle_nrm", tx.wrinkle_nrm)
	skin_mat.set_shader_parameter("flake_tex", tx.flakes)
	skin_mat.set_shader_parameter("age", age)
	skin_mat.set_shader_parameter("inflamed", inflamed)
	var tones := [
		[Color(0.88, 0.66, 0.56), Color(0.92, 0.63, 0.55), Color(0.80, 0.45, 0.40)],
		[Color(0.72, 0.50, 0.38), Color(0.82, 0.52, 0.42), Color(0.70, 0.36, 0.30)],
		[Color(0.42, 0.27, 0.19), Color(0.62, 0.36, 0.28), Color(0.55, 0.26, 0.22)],
	]
	var tone: Array = tones[clampi(skin_tone, 0, 2)]
	skin_mat.set_shader_parameter("skin_outer", tone[0])
	skin_mat.set_shader_parameter("skin_canal", tone[1])
	skin_mat.set_shader_parameter("skin_deep", tone[2])
	mi.material_override = skin_mat
	add_child(mi)

func _build_drum() -> void:
	var s := length
	var b := frame(s)
	# the eardrum sits obliquely across the end of the canal
	var tilt := Basis(b.x, deg_to_rad(32.0))
	var nb := tilt * b
	drum_center = center(s) - b.z * 0.04
	drum_normal = nb.z
	var r := profile(s) * 1.12
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(r * 2.0, r * 2.0)
	mesh.subdivide_width = 16
	mesh.subdivide_depth = 16
	var mi := MeshInstance3D.new()
	mi.name = "Eardrum"
	mi.mesh = mesh
	# PlaneMesh faces +Y; rotate so it faces back up the canal (+z of frame)
	mi.transform = Transform3D(Basis(nb.x, nb.z, -nb.y), drum_center)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/eardrum.gdshader")
	m.set_shader_parameter("fiber_tex", TexLib.all_textures().fibers)
	m.set_shader_parameter("age", age)
	mi.material_override = m
	add_child(mi)

func _build_hair(rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_vellus := int(140 + 60 * age)
	var n_coarse := int(hair_amount * 110)
	for k in n_vellus + n_coarse:
		var coarse := k >= n_vellus
		var s := rng.randf_range(-0.35, 0.55) if coarse else rng.randf_range(-0.6, 0.9)
		if coarse:
			s = lerpf(-0.35, 0.55, pow(rng.randf(), 1.6))
		var ang := rng.randf() * TAU
		var root := wall_point(s, ang, 0.002)
		var inn := inward(s, ang)
		var out := -tangent(s)  # pointing back out of the ear
		var dir := (inn * rng.randf_range(0.5, 1.0) + out * rng.randf_range(0.4, 1.2)).normalized()
		var len := rng.randf_range(0.12, 0.38) if coarse else rng.randf_range(0.03, 0.08)
		var rad := rng.randf_range(0.0018, 0.003) if coarse else 0.0009
		var bend := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 1.6
		var col: Color
		if coarse:
			col = Color(0.42, 0.38, 0.34).lerp(Color(0.1, 0.07, 0.05), rng.randf() * 0.8)
		else:
			col = Color(0.75, 0.6, 0.5, 1.0)
		_add_strand(st, root, dir, bend, len, rad, col)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Hair"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.35
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)

static func strand_points(root: Vector3, dir: Vector3, bend: Vector3, len: float, segs := 6) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var p := root
	var d := dir
	for i in segs + 1:
		pts.append(p)
		d = (d + bend * (1.0 / segs)).normalized()
		p += d * len / segs
	return pts

static func _add_strand(st: SurfaceTool, root: Vector3, dir: Vector3, bend: Vector3, len: float, rad: float, col: Color) -> void:
	var pts := strand_points(root, dir, bend, len)
	var sides := 4
	var prev := PackedVector3Array()
	for i in pts.size():
		var t := (pts[min(i + 1, pts.size() - 1)] - pts[max(i - 1, 0)]).normalized()
		var a := t.cross(Vector3.UP)
		if a.length() < 0.1:
			a = t.cross(Vector3.RIGHT)
		a = a.normalized()
		var bb := t.cross(a).normalized()
		var r := rad * (1.0 - float(i) / pts.size() * 0.85)
		var ring := PackedVector3Array()
		for k in sides:
			var ang := TAU * k / sides
			ring.append(pts[i] + (a * cos(ang) + bb * sin(ang)) * r)
		if i > 0:
			for k in sides:
				var k2 := (k + 1) % sides
				for v in [prev[k], ring[k], prev[k2], prev[k2], ring[k], ring[k2]]:
					st.set_color(col)
					st.add_vertex(v)
		prev = ring
