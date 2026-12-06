class_name ToolModels
extends RefCounted
## Procedural 3D models of the instruments. Each model's tip sits at the local origin and
## the instrument extends along +Z (back toward the viewer).

static func steel() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.8, 0.83)
	m.metallic = 1.0
	m.roughness = 0.22
	return m

static func _cyl(top: float, bottom: float, h: float, mat: Material, sides := 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	return mi

## A cylinder from a to b (local space).
static func rod(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, mat: Material, sides := 16) -> MeshInstance3D:
	var mi := _cyl(r1, r0, a.distance_to(b), mat, sides)
	var dir := (b - a).normalized()
	var up := Vector3.UP
	var axis := up.cross(dir)
	var basis := Basis()
	if axis.length() > 0.0001:
		basis = Basis(axis.normalized(), up.angle_to(dir))
	elif dir.y < 0:
		basis = Basis(Vector3.RIGHT, PI)
	mi.transform = Transform3D(basis, (a + b) * 0.5)
	parent.add_child(mi)
	return mi

static func build(tool: int) -> Node3D:
	var root := Node3D.new()
	var st := steel()
	match tool:
		CanalGame.CURETTE:
			# loop at the tip, thin neck, knurled handle further back
			var tor := TorusMesh.new()
			tor.inner_radius = 0.011
			tor.outer_radius = 0.016
			tor.rings = 24
			tor.ring_segments = 8
			var loop := MeshInstance3D.new()
			loop.mesh = tor
			loop.material_override = st
			loop.rotation_degrees = Vector3(0, 0, 90)
			loop.position = Vector3(0, 0, 0.004)
			root.add_child(loop)
			rod(root, Vector3(0, 0, 0.018), Vector3(0, -0.004, 0.16), 0.0035, 0.004, st)
			rod(root, Vector3(0, -0.004, 0.16), Vector3(0, -0.02, 1.4), 0.006, 0.012, st)
		CanalGame.TWEEZERS:
			for sgn in [-1.0, 1.0]:
				var prong := rod(root, Vector3(sgn * 0.006, 0, 0), Vector3(sgn * 0.022, -0.004, 0.32), 0.0028, 0.0055, st)
				prong.name = "Prong%d" % int(sgn)
				rod(root, Vector3(sgn * 0.022, -0.004, 0.32), Vector3(sgn * 0.03, -0.02, 1.4), 0.007, 0.009, st)
		CanalGame.SUCTION:
			var tube := steel()
			tube.albedo_color = Color(0.62, 0.65, 0.7)
			tube.roughness = 0.3
			rod(root, Vector3(0, 0, 0.0), Vector3(0, -0.006, 0.35), 0.009, 0.011, tube)
			rod(root, Vector3(0, -0.006, 0.35), Vector3(0, -0.03, 1.4), 0.014, 0.02, tube)
			var hole := StandardMaterial3D.new()
			hole.albedo_color = Color(0.02, 0.02, 0.02)
			hole.roughness = 1.0
			var cap := _cyl(0.0068, 0.0068, 0.002, hole)
			cap.rotation_degrees = Vector3(90, 0, 0)
			cap.position = Vector3(0, 0, -0.001)
			root.add_child(cap)
		_:
			var plastic := StandardMaterial3D.new()
			plastic.albedo_color = Color(0.85, 0.93, 1.0, 0.55)
			plastic.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			plastic.roughness = 0.08
			plastic.metallic_specular = 0.9
			rod(root, Vector3(0, 0, 0.0), Vector3(0, -0.004, 0.2), 0.006, 0.012, plastic)
			rod(root, Vector3(0, -0.004, 0.2), Vector3(0, -0.03, 1.4), 0.016, 0.03, plastic)
			var water := StandardMaterial3D.new()
			water.albedo_color = Color(0.45, 0.75, 1.0, 0.7)
			water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rod(root, Vector3(0, 0, 0.002), Vector3(0, -0.02, 1.4), 0.003, 0.009, water)
	return root
