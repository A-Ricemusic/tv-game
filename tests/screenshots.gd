extends SceneTree
## Saves a picture of each screen: godot --path . --windowed -s tests/screenshots.gd -- <folder>

func _initialize() -> void:
	run.call_deferred()

func snap(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))

func run() -> void:
	var g = load("res://main.tscn").instantiate()
	g.sound.muted = true
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	g.press("wasd")
	g.press("pad0")
	for i in 60: g.step(1.0 / 60)
	g.view.refresh()
	await snap("00-title")
	var time := [0.0]
	g.bot = func(p):
		time[0] += 1.0 / 120
		if fmod(time[0] + p.pos.x, 1.0) < 0.05: p.dash_buffer = 0.1
		return Vector2.from_angle(time[0] * 1.3 + (3.0 if p.device == "wasd" else 0.0))
	g.start_run()
	while g.state == g.State.PLAY:
		var ch = g.channel
		for i in 45: g.step(1.0 / 60)
		g.view.refresh()
		if g.channels_seen == 1: await snap("01-intro")
		for i in 60 * 9 + 20:
			for p in g.players: p.hearts = 3
			g.step(1.0 / 60)
		g.view.refresh()
		await snap("ch%02d" % ch.number)
		if ch.number == 99: break
		g.next_channel()
	quit()
