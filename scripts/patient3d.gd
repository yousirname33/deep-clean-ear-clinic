class_name Patient3D
extends RefCounted
## Builds a patient's head from a pre-generated MakeHuman mesh plus procedural skin and eyes.

static func from_patient(p: Dictionary) -> Node3D:
	var lk: Dictionary = p.look
	var sk: Array = lk.skin
	var hc: Array = lk.hair
	var head := make_head(p.id, clampf((float(p.head.age) - 20.0) / 70.0, 0.0, 1.0), float(p.head.gender), Color(sk[0], sk[1], sk[2]), Color(hc[0], hc[1], hc[2]), float(lk.hair_amount), float(lk.stubble))
	var shirts := [Color(0.18, 0.28, 0.45), Color(0.55, 0.15, 0.18), Color(0.2, 0.4, 0.3), Color(0.35, 0.35, 0.38), Color(0.6, 0.5, 0.3), Color(0.45, 0.3, 0.5)]
	var mi: MeshInstance3D = head.get_child(0)
	(mi.material_override as ShaderMaterial).set_shader_parameter("shirt", shirts[int(p.seed) % shirts.size()])
	return head

static func make_head(mesh_name: String, age: float, male: float, skin: Color, hair: Color, hair_amount: float, stubble: float) -> Node3D:
	var root := Node3D.new()
	var mesh: Mesh = load("res://assets/heads/%s.obj" % mesh_name)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/heads/%s.json" % mesh_name))
	root.set_meta("info", info)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/head_skin.gdshader")
	var tx := TexLib.all_textures()
	m.set_shader_parameter("pores_tex", tx.pores)
	m.set_shader_parameter("mottle_tex", tx.mottle)
	m.set_shader_parameter("detail_nrm", tx.detail_nrm)
	m.set_shader_parameter("wrinkle_nrm", tx.wrinkle_nrm)
	m.set_shader_parameter("hair_tex", tx.hair)
	m.set_shader_parameter("skin", skin)
	m.set_shader_parameter("hair_color", hair)
	m.set_shader_parameter("age", age)
	m.set_shader_parameter("male", male)
	m.set_shader_parameter("hair_amount", hair_amount)
	m.set_shader_parameter("stubble", stubble)
	m.set_shader_parameter("ear_pos", Vector3(info.ear_r[0], info.ear_r[1], info.ear_r[2]))
	mi.material_override = m
	root.add_child(mi)
	var shells := 18
	var hair_len := 0.006 + 0.006 * hair_amount * (1.0 - male * 0.5)
	for i in shells:
		var hs := ShaderMaterial.new()
		hs.shader = load("res://shaders/hair_shell.gdshader")
		hs.set_shader_parameter("hair_tex", tx.hair)
		hs.set_shader_parameter("mottle_tex", tx.mottle)
		hs.set_shader_parameter("fur_tex", tx.fur)
		hs.set_shader_parameter("hair_color", hair)
		hs.set_shader_parameter("age", age)
		hs.set_shader_parameter("male", male)
		hs.set_shader_parameter("hair_amount", hair_amount)
		hs.set_shader_parameter("hair_len", hair_len)
		hs.set_shader_parameter("layer", float(i + 1) / shells)
		hs.set_shader_parameter("ear_pos", Vector3(info.ear_r[0], info.ear_r[1], info.ear_r[2]))
		var sh := MeshInstance3D.new()
		sh.mesh = mesh
		sh.material_override = hs
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sh)
	var em := ShaderMaterial.new()
	em.shader = load("res://shaders/eye.gdshader")
	em.set_shader_parameter("age", age)
	for k in ["eye_l", "eye_r"]:
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.0118
		sm.height = 0.0236
		eye.mesh = sm
		eye.material_override = em
		eye.position = Vector3(info[k][0], info[k][1], info[k][2])
		root.add_child(eye)
	return root
