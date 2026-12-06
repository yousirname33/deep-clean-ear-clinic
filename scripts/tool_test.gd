extends Node
## Renders each instrument in a fixed pose (test harness).

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/tools")
	TexLib.all_textures()
	await TexLib.wait_ready(get_tree())
	var g := CanalGame.new()
	g.setup(Game.patient(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "gary"), 0)
	g.autoplay = true
	add_child(g)
	g.set_process(false)
	var poses := [[0.0, Vector2(0.0, -0.03)], [0.3, Vector2(0.09, 0.0)], [0.6, Vector2(-0.07, -0.07)]]
	for tl in 4:
		g.set_tool(tl)
		for pi in poses.size():
			g.depth = poses[pi][0]
			g.off = poses[pi][1]
			for i in 40:
				g._process(1.0 / 30.0)
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tools/t%d_p%d.png" % [tl, pi])
	get_tree().quit()
