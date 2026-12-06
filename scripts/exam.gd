class_name ExamRoom
extends Node3D
## Close-up of the patient in the exam chair: hear the complaint, look at the ear, start cleaning.
## Also shows the outcome after the procedure.

signal examine
signal leave

var patient: Dictionary
var head: Node3D
var cam: Camera3D
var ear := Vector3.ZERO
var canal_pt := Vector3.ZERO
var ui: Control
var t := 0.0
var zooming := false
var zoom_t := 0.0
var fade: ColorRect
var outcome := {}

func setup(p: Dictionary, result := {}) -> void:
	patient = p
	outcome = result

func _ready() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.7, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.9, 0.95)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = e
	add_child(we)
	# soft back wall and a cabinet, thrown out of focus
	var wall := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6, 4)
	wall.mesh = pm
	wall.material_override = Lobby.mat(Color(0.7, 0.8, 0.8), 0.9)
	wall.rotation_degrees = Vector3(0, 0, -90)
	wall.position = Vector3(1.2, 0, 0)
	add_child(wall)
	var cab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.8, 0.6)
	cab.mesh = bm
	cab.material_override = Lobby.mat(Color(0.95, 0.95, 0.95), 0.4)
	cab.position = Vector3(1.0, -0.3, -0.6)
	add_child(cab)
	var rest := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.22, 0.3, 0.12)
	rest.mesh = rm
	rest.material_override = Lobby.mat(Color(0.12, 0.13, 0.15), 0.35)
	rest.position = Vector3(0, -0.02, -0.17)
	add_child(rest)

	head = Patient3D.from_patient(patient)
	add_child(head)
	var info: Dictionary = head.get_meta("info")
	ear = Vector3(info.ear_r[0], info.ear_r[1], info.ear_r[2])
	canal_pt = Vector3(info.canal_r[0], info.canal_r[1], info.canal_r[2])

	cam = Camera3D.new()
	cam.fov = 35
	cam.near = 0.005
	add_child(cam)
	cam.position = ear + Vector3(-0.46, 0.0, 0.16)
	cam.look_at(ear + Vector3(0.0, -0.075, 0.035))
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 0.6
	attrs.dof_blur_far_transition = 0.6
	attrs.dof_blur_amount = 0.08
	cam.attributes = attrs
	cam.current = true

	var lamp := SpotLight3D.new()
	lamp.position = ear + Vector3(-0.5, 0.35, 0.25)
	lamp.look_at_from_position(lamp.position, ear)
	lamp.light_energy = 2.5
	lamp.spot_angle = 30
	lamp.spot_range = 3
	lamp.light_color = Color(1.0, 0.96, 0.9)
	lamp.shadow_enabled = true
	add_child(lamp)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -120, 0)
	fill.light_energy = 0.5
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 60, 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.9, 0.95, 1.0)
	add_child(rim)
	_build_ui()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.flat(Color(0.07, 0.08, 0.1, 0.9), 34, Color(1, 1, 1, 0.08)))
	card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	card.offset_left = 40
	card.offset_right = -40
	card.offset_bottom = -50
	card.offset_top = -760 if outcome.is_empty() else -1100
	ui.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	v.add_child(UiKit.label(patient.name, 64, Color.WHITE))
	if outcome.is_empty():
		var q := UiKit.label("\"%s\"" % patient.complaint, 40, Color(0.92, 0.88, 0.82))
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q.custom_minimum_size = Vector2(900, 0)
		v.add_child(q)
		var note := UiKit.label("Doctor's notes: " + String(patient.tip), 32, Color(0.6, 0.8, 1.0))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(900, 0)
		v.add_child(note)
		var b := UiKit.button("EXAMINE EAR", 52, true)
		b.custom_minimum_size = Vector2(0, 150)
		b.pressed.connect(_on_examine)
		v.add_child(b)
	else:
		var res := int(outcome.result)
		var stars := int(outcome.stars)
		var title := "Ear cleared!" if res == CanalGame.RES_CLEARED else ("They walked out." if res == CanalGame.RES_WALKOUT else "Out of time.")
		v.add_child(UiKit.label(title, 48, Color(0.5, 1, 0.7) if res == CanalGame.RES_CLEARED else Color(1, 0.6, 0.4)))
		var st := UiKit.label("★".repeat(stars) + "☆".repeat(3 - stars), 80, Color(1, 0.8, 0.25))
		v.add_child(st)
		var lines := [
			"Cleaned: %d%%" % int(outcome.clean * 100.0),
			"Score: %d   (+%d time bonus)" % [outcome.score, outcome.time_bonus],
			"Flinches: %d / 3" % outcome.flinches,
			"Paid: $%d   (tip $%d)" % [int(outcome.get("pay", 0)), int(outcome.get("tip", 0))],
		]
		for l in lines:
			v.add_child(UiKit.label(l, 38, Color(0.9, 0.9, 0.9)))
		var quote := UiKit.label("Review  %s\n\"%s\"" % ["★".repeat(int(outcome.get("rating", 0))) + "☆".repeat(5 - int(outcome.get("rating", 0))), String(outcome.get("quote", ""))], 38, Color(0.95, 0.85, 0.6))
		quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quote.custom_minimum_size = Vector2(900, 0)
		v.add_child(quote)
		var b := UiKit.button("NEXT PATIENT", 52, true)
		b.custom_minimum_size = Vector2(0, 140)
		b.pressed.connect(func(): leave.emit())
		v.add_child(b)
	ui.add_child(fade)

func _on_examine() -> void:
	Sfx.play("click")
	zooming = true

func _process(dt: float) -> void:
	t += dt
	if head:
		head.rotation = Vector3(sin(t * 0.6) * 0.01, sin(t * 0.4) * 0.015, 0)
	if zooming:
		zoom_t += dt / 1.4
		var k := ease(minf(zoom_t, 1.0), -2.2)
		var start := ear + Vector3(-0.46, 0.0, 0.16)
		cam.position = start.lerp(canal_pt + Vector3(-0.012, 0.0, 0.0), k)
		cam.look_at(canal_pt + Vector3(0.05, -0.005, -0.01).lerp(Vector3(0.1, 0, 0), k))
		fade.color.a = clampf((zoom_t - 0.6) / 0.4, 0.0, 1.0)
		if zoom_t >= 1.0:
			zooming = false
			examine.emit()
