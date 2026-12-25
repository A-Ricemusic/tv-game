extends SceneTree
## Bots play full runs with no window: godot --headless --path . -s tests/playthrough.gd
## Checks every channel and the finale run, that players can lose, and that a run can be won.

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	run.call_deferred()

func make_game() -> Node:
	var g = load("res://main.tscn").instantiate()
	g.sound.muted = true
	root.add_child(g)
	g.set_physics_process(false)
	return g

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func hunter(g, p) -> Vector2:
	## Flees when the dash is cooling down, otherwise lines up on a target and dashes.
	var goal: Vector2 = g.ARENA.get_center()
	var near := 1e9
	if g.channel.number == 99:
		goal = g.channel.pos
		near = p.pos.distance_to(goal) - 80
	for e in g.enemies:
		if e.spawn <= 0.0 and p.pos.distance_to(e.pos) < near:
			near = p.pos.distance_to(e.pos)
			goal = e.pos
	var dir: Vector2 = (goal - p.pos).normalized()
	if near < 260 and p.cooldown <= 0.0: p.dash_buffer = 0.1
	return -dir if near < 200 and p.cooldown > 0.0 else dir

func run() -> void:
	var g = make_game()
	await process_frame
	g.press("wasd")
	check(g.players.size() == 1 and g.state == g.State.TITLE, "first press joins")
	g.press("pad0")
	check(g.players.size() == 2, "a controller joins as player two")
	g.press("wasd")
	check(g.state == g.State.PLAY, "second press starts")

	# Full run with hearts topped up, so every channel and the finale are exercised.
	g.bot = func(p): return hunter(g, p)
	var seen := {}
	var ticks := 0
	while g.state == g.State.PLAY and ticks < 60 * 400:
		for p in g.players: p.hearts = 4
		seen[g.channel.number] = true
		g.step(1.0 / 60)
		for p in g.players:
			if not g.ARENA.has_point(p.pos): check(false, "player left the arena")
		ticks += 1
	check(seen.size() == 7, "all 7 channels aired: %s" % [seen.keys()])
	check(g.state == g.State.WON, "finale can be beaten (%d s, score %d)" % [ticks / 60, g.score])
	g.step(2.0)
	g.press("wasd")
	check(g.season == 1 and g.state == g.State.PLAY, "next season starts")

	# Real key events and real audio playback, rather than calling press() directly.
	g.sound.muted = false
	g.bot = Callable()
	g.to_title()
	for n in 2:
		tap(KEY_SPACE)
		await process_frame
	check(g.state == g.State.PLAY and g.players.size() == 1, "Space joins and starts")
	var from: Vector2 = g.players[0].pos
	key(KEY_D, true)
	await process_frame
	for i in 20: g.step(1.0 / 60)
	key(KEY_D, false)
	check(g.players[0].pos.x > from.x + 60, "D moves right")
	tap(KEY_SPACE)
	await process_frame
	g.step(1.0 / 60)
	check(g.players[0].dashing(), "Space dashes")
	check(g.sound.music.playing, "music is playing")
	tap(KEY_P)
	await process_frame
	check(g.paused, "P pauses")
	g.paused = false
	g.sound.muted = true

	# Standing still must lose.
	g.bot = func(_p): return Vector2.ZERO
	ticks = 0
	while g.state == g.State.PLAY and ticks < 60 * 400:
		g.step(1.0 / 60)
		ticks += 1
	check(g.state == g.State.OVER, "standing still loses (%d s)" % [ticks / 60])
	g.step(2.0)
	g.press("wasd")
	check(g.state == g.State.PLAY and g.score == 0 and g.players[0].hearts == 4, "restart resets the run")

	# Difficulty report: solo bot, no help.
	var report := []
	g.players.resize(1)
	g.bot = func(p): return hunter(g, p)
	for i in 12:
		g.start_run()
		while g.state == g.State.PLAY and g.channels_seen < 30: g.step(1.0 / 60)
		report.append("%d%s" % [g.channels_seen, "W" if g.state == g.State.WON else ""])
	print("solo bot, channels reached per run (W = won): ", report)
	g.queue_free()
	await process_frame
	print("FAILED" if failures else "PASSED")
	quit(1 if failures else 0)
