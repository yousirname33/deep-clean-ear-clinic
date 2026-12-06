extends Node
## Autoplays every patient's ear and captures screenshots (test harness, not shipped UI).

var out := "/tmp/canal"
var only := ""

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	TexLib.all_textures()
	await TexLib.wait_ready(get_tree())
	var args := OS.get_cmdline_user_args()
	var gross := 0
	for a in args:
		if a.begins_with("--only="):
			only = a.substr(7)
		if a.begins_with("--gross="):
			gross = int(a.substr(8))
	for p in Game.patients:
		if only != "" and not only.split(",").has(p.id):
			continue
		var g := CanalGame.new()
		g.setup(p, gross)
		g.autoplay = true
		add_child(g)
		g.set_process(false)
		var bot := Bot.new(g)
		var frames := 0
		var shots := {30: "start", 300: "t10", 900: "t30", 1800: "t60"}
		var pull_shot := false
		var max_pain := 0.0
		while not g.done and frames < 30 * 240:
			bot.step(1.0 / 30.0)
			g._process(1.0 / 30.0)
			frames += 1
			max_pain = maxf(max_pain, g.pain)
			var want := ""
			if shots.has(frames):
				want = shots[frames]
			if not pull_shot and g.pull_item and g.stretch > 0.6:
				pull_shot = true
				want = "pull"
			if want == "" and frames % 450 == 0 and (g.sucking or g.spraying):
				want = ("suck" if g.sucking else "spray") + str(frames)
			if want != "":
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_g%d_%s.png" % [out, p.id, gross, want])
		var left := []
		for it in g.items:
			if it.state != EarItem.GONE:
				left.append("%s@%.2f st%d hard%.2f" % [EarItem.NAMES[it.type], it.s / g.canal.length, it.state, it.hardness])
		print("RESULT %s gross%d: res=%d t=%.1f score=%d clean=%.2f flinch=%d maxPain=%.0f left=%s" % [p.id, gross, g.result, frames / 30.0, g.score, g.clean_pct(), g.flinches, max_pain, str(left)])
		g.queue_free()
		await get_tree().process_frame
	get_tree().quit()

class Bot:
	var g: CanalGame
	var target: EarItem
	func _init(game: CanalGame) -> void:
		g = game
	func lateral_of(p: Vector3, s: float) -> Vector2:
		var b := g.canal.frame(s)
		var d := p - g.canal.center(s)
		return Vector2(d.dot(b.x), d.dot(b.y))
	func go_depth(d: float, dt: float, speed := 0.9) -> bool:
		var diff := d - g.depth
		g.depth += clampf(diff, -speed * dt, speed * dt)
		return absf(diff) < 0.02
	func go_off(o: Vector2, dt: float, speed := 0.6) -> bool:
		var diff := o - g.off
		if diff.length() > speed * dt:
			diff = diff.normalized() * speed * dt
		g.off += diff
		return (o - g.off).length() < 0.01
	func step(dt: float) -> void:
		g.finger_down = true
		if not g.carried.is_empty():
			go_off(Vector2.ZERO, dt)
			go_depth(-0.5, dt)
			return
		if g.pull_item:
			go_depth(g.depth - 0.5, dt, 0.5)
			go_off(g.off * 0.5, dt, 0.3)
			return
		if target == null or target.state == EarItem.GONE or target.state == EarItem.CARRIED:
			target = null
			var best := 1e9
			for it in g.items:
				if it.state == EarItem.ATTACHED and it.s < best:
					best = it.s
					target = it
			if target == null:
				return
		var it := target
		var tool := it.best_tool()
		if it.type == EarItem.PLUG and it.hardness > 0.5:
			tool = CanalGame.IRRIGATOR
		if g.tool != tool:
			g.set_tool(tool)
		var c := it.center()
		if it.type == EarItem.HAIR:
			c = it.hair_pts[it.hair_pts.size() / 2]
		if tool == CanalGame.IRRIGATOR:
			go_off(Vector2.ZERO, dt)
			go_depth(it.s - it.size - 0.4 - CanalGame.REACH, dt)
			return
		var aim_s := it.s
		if it.type == EarItem.PLUG or it.type == EarItem.BEAD:
			aim_s = it.s - it.size * 0.62
		var at := go_depth(aim_s - CanalGame.REACH, dt)
		var lat := lateral_of(c, g.s_tip)
		if it.type != EarItem.PLUG and it.type != EarItem.BEAD and it.type != EarItem.HAIR:
			lat *= maxf(0.0, 1.0 - it.size * 0.8 / maxf(lat.length(), 0.001))
		g.finger_down = true
		if at or absf(g.depth - (aim_s - CanalGame.REACH)) < 0.15:
			go_off(lat, dt)
		else:
			go_off(Vector2.ZERO, dt)
