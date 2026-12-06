extends Node
## Top-level flow: title -> lobby -> exam -> ear -> outcome -> lobby ...

const DAYS := [["gary", "priya", "mia"], ["walt", "denise", "kenji", "mia"], ["rob", "rosa", "priya", "gary"]]
const GROSS_NAMES := ["CLEAN", "MEDIUM", "FULL GROSS"]
const GROSS_INFO := ["Wax, flakes and hair. Nothing nasty.", "Adds live bugs that scurry away from your tools.", "Adds pus, inflamed skin and blood specks."]

var current: Node
var queue: Array = []        # waiting in the lobby right now
var day_list: Array = []     # everyone booked today
var arrived := 0
var fresh := 0              # how many just walked in
var title_canal: EarCanal
var title_cam: Camera3D
var title_t := 0.0

func _ready() -> void:
	TexLib.all_textures()
	await TexLib.wait_ready(get_tree())
	show_title()

func _swap(n: Node) -> void:
	if current:
		current.queue_free()
	current = n
	add_child(n)

func _todays_patients() -> Array:
	var d := int(Game.data.day) - 1
	var ids: Array
	if d < DAYS.size():
		ids = DAYS[d]
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = d
		ids = []
		while ids.size() < 4 + d % 2:
			var p: Dictionary = Game.patients[rng.randi() % Game.patients.size()]
			if not ids.has(p.id):
				ids.append(p.id)
	var out := []
	for id in ids:
		out.append(Game.patient(id))
	return out

# ---------- title ----------
func show_title() -> void:
	var root := Node3D.new()
	_swap(root)
	title_canal = EarCanal.new()
	title_canal.age = 0.4
	title_canal.hair_amount = 0.3
	title_canal.seed_val = 5
	root.add_child(title_canal)
	title_canal.build()
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	we.environment = e
	root.add_child(we)
	title_cam = Camera3D.new()
	title_cam.fov = 75
	title_cam.near = 0.004
	root.add_child(title_cam)
	var sp := SpotLight3D.new()
	sp.light_energy = 2.2
	sp.spot_angle = 45
	sp.spot_range = 5
	sp.light_color = Color(1, 0.92, 0.8)
	title_cam.add_child(sp)
	title_t = 0.0

	var layer := CanvasLayer.new()
	root.add_child(layer)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 80
	v.offset_right = -80
	v.offset_top = 200
	v.offset_bottom = -120
	v.add_theme_constant_override("separation", 26)
	ui.add_child(v)
	var logo := TextureRect.new()
	logo.texture = load("res://icon.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 300)
	v.add_child(logo)
	var t1 := UiKit.label("DEEP CLEAN", 150, UiKit.ACCENT)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.add_theme_constant_override("outline_size", 18)
	t1.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	v.add_child(t1)
	var t2 := UiKit.label("EAR CLINIC", 60, Color(1, 1, 1, 0.85))
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t2)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	var day := UiKit.label("Day %d  ·  $%d earned" % [int(Game.data.day), int(Game.data.money)], 40, Color(1, 1, 1, 0.7))
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(day)
	var open := UiKit.button("OPEN THE CLINIC", 56, true)
	open.custom_minimum_size = Vector2(0, 170)
	open.pressed.connect(func(): Sfx.play("click"); show_lobby(true))
	v.add_child(open)
	var gb := UiKit.button("GROSS LEVEL: " + GROSS_NAMES[Game.gross], 42)
	gb.custom_minimum_size = Vector2(0, 130)
	var info := UiKit.label(GROSS_INFO[Game.gross], 32, Color(1, 1, 1, 0.6))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gb.pressed.connect(func():
		Game.gross = (Game.gross + 1) % 3
		Game.save()
		Sfx.play("click")
		gb.text = "GROSS LEVEL: " + GROSS_NAMES[Game.gross]
		info.text = GROSS_INFO[Game.gross])
	v.add_child(gb)
	v.add_child(info)
	var hb := UiKit.button("VIBRATION: " + ("ON" if Sfx.haptics else "OFF"), 36)
	hb.custom_minimum_size = Vector2(0, 110)
	hb.pressed.connect(func():
		Sfx.haptics = not Sfx.haptics
		hb.text = "VIBRATION: " + ("ON" if Sfx.haptics else "OFF"))
	v.add_child(hb)

func _process(dt: float) -> void:
	if title_cam and is_instance_valid(title_cam):
		title_t += dt
		var s := fmod(title_t * 0.12, title_canal.length - 0.6) - 0.3
		var c := title_canal.center(s)
		title_cam.global_position = c + Vector3(0, 0.02, 0)
		title_cam.look_at(title_canal.center(s + 0.4), Vector3.UP)

# ---------- lobby ----------
func _start_day() -> void:
	day_list = _todays_patients()
	arrived = mini(2, day_list.size())
	fresh = arrived
	queue = day_list.slice(0, arrived)

func show_lobby(new_day := false) -> void:
	title_cam = null
	if new_day or day_list.is_empty():
		_start_day()
	var lobby := Lobby.new()
	lobby.setup(queue, fresh, day_list.size() - arrived)
	fresh = 0
	lobby.call_patient.connect(_on_call)
	_swap(lobby)

func _arrivals() -> void:
	# one or two walk-ins arrive while you were busy
	var n := 1 if queue.size() >= 2 else 2
	if randf() < 0.3:
		n += 1
	n = mini(n, day_list.size() - arrived)
	for i in n:
		queue.append(day_list[arrived])
		arrived += 1
	fresh = n

func _on_call(p: Dictionary) -> void:
	if p.is_empty():
		Game.data.day = int(Game.data.day) + 1
		Game.save()
		_start_day()
		show_lobby()
		return
	show_exam(p)

func show_exam(p: Dictionary, outcome := {}) -> void:
	var ex := ExamRoom.new()
	ex.setup(p, outcome)
	if outcome.is_empty():
		ex.examine.connect(func(): show_canal(p))
	else:
		ex.leave.connect(func():
			queue.pop_front()
			_arrivals()
			show_lobby())
	_swap(ex)

func show_canal(p: Dictionary) -> void:
	var g := CanalGame.new()
	g.setup(p, Game.gross)
	g.finished.connect(func(res): _on_done(p, res))
	_swap(g)

func _on_done(p: Dictionary, res: Dictionary) -> void:
	var fee := float(p.get("fee", 100))
	var pay := 0
	if res.result != CanalGame.RES_WALKOUT:
		pay = int(fee * (0.3 + 0.7 * res.clean) + res.stars * 15 + res.time_bonus / 20)
	res.pay = pay
	var quotes := [
		["I'm not paying for that.", "My ear hurts and I can't hear. Great.", "Never again."],
		["Hm. A bit better, I guess.", "Still a bit muffled, but okay.", "That was... a lot."],
		["Oh wow, I can hear the fridge humming!", "So much better. Thanks, doc!", "That was weirdly satisfying to feel."],
		["WHAT IS THIS SOUND? Oh, it's birds! I can hear birds!", "Best clinic in town. Five stars.", "I can hear my own thoughts again!"],
	]
	var qs: Array = quotes[clampi(int(res.stars), 0, 3)]
	res.quote = qs[randi() % qs.size()]
	var tip := 0
	if res.result != CanalGame.RES_WALKOUT:
		if int(res.stars) >= 3:
			tip = randi_range(15, 45) + (20 if int(res.flinches) == 0 else 0)
		elif int(res.stars) == 2:
			tip = randi_range(0, 15)
	res.tip = tip
	var rating := clampi(int(res.stars) + (1 if int(res.flinches) == 0 and int(res.stars) >= 2 else 0) + (1 if int(res.stars) >= 1 else 0), 1, 5)
	if res.result == CanalGame.RES_WALKOUT:
		rating = 1
	res.rating = rating
	Game.add_rating(rating)
	pay += tip
	Game.data.money = int(Game.data.money) + pay
	Game.data.served = int(Game.data.get("served", 0)) + 1
	var stars: Dictionary = Game.data.stars
	stars[p.id] = maxi(int(stars.get(p.id, 0)), int(res.stars))
	var best: Dictionary = Game.data.best
	best[p.id] = maxi(int(best.get(p.id, 0)), int(res.score))
	Game.save()
	show_exam(p, res)
