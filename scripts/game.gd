class_name Game
extends Node2D
## Game flow, rules and entities. Drawing is in view.gd, channel rules in channel.gd.

enum State { TITLE, PLAY, WON, OVER }

const ARENA := Rect2(60, 130, 1800, 870)
const CHANNEL_TIME := 20.0
const INTRO_TIME := 2.2
const SAVE_PATH := "user://best.save"

var state := State.TITLE
var players: Array[Player] = []
var enemies: Array[Enemy] = []
var orbs: Array[Dictionary] = []
var hearts: Array[Vector2] = []
var particles: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var queue: Array[Channel] = []
var channel: Channel
var channel_left := 0.0
var intro := 0.0
var season := 0
var channels_seen := 0
var level := 0.0
var score := 0
var best := 0
var combo := 0
var combo_left := 0.0
var spawn_wait := 0.0
var shake := 0.0
var static_noise := 1.0
var hurt_flash := 0.0
var clock := 0.0
var state_time := 0.0
var paused := false
var sound := Sound.new()
var view: View
## Tests set this to steer players without real input: func(player) -> Vector2.
var bot := Callable()

func _ready() -> void:
	randomize()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if FileAccess.file_exists(SAVE_PATH):
		best = int(FileAccess.get_file_as_string(SAVE_PATH))
	add_child(sound)
	view = View.new()
	view.g = self
	add_child(view)
	sound.play_song(0)

func _physics_process(dt: float) -> void:
	if not paused:
		step(dt)
	view.refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAY:
		paused = true

# --- Input ---------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var device := ""
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				back()
				return
			KEY_P:
				toggle_pause()
				return
			KEY_M:
				sound.muted = not sound.muted
				sound.music.stream_paused = sound.muted
				return
			KEY_F:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
				return
			KEY_SPACE:
				device = "wasd"
			KEY_ENTER, KEY_KP_ENTER:
				device = "arrows"
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER:
				device = "pad%d" % event.device
			JOY_BUTTON_START:
				toggle_pause()
				return
			JOY_BUTTON_B:
				if paused or state != State.PLAY: back()
				return
	if device != "":
		press(device)

func press(device: String) -> void:
	if paused:
		paused = false
		return
	match state:
		State.TITLE:
			for p in players:
				if p.device == device:
					start_run()
					return
			join(device)
		State.PLAY:
			var p := player_for(device)
			if p: p.dash_buffer = 0.14
		State.WON:
			if state_time > 1.2: next_season()
		State.OVER:
			if state_time > 1.2: start_run()

func player_for(device: String) -> Player:
	for p in players:
		if p.device == device: return p
	# A lone keyboard player can use either half of the keyboard.
	if keyboard_players() == 1 and not device.begins_with("pad"):
		for p in players:
			if not p.device.begins_with("pad"): return p
	return null

func keyboard_players() -> int:
	return players.filter(func(p): return not p.device.begins_with("pad")).size()

func join(device: String) -> void:
	if players.size() >= 4: return
	var p := Player.new()
	p.device = device
	p.color = Player.COLORS[players.size()]
	players.append(p)
	sound.play("join", 1.0 + players.size() * 0.15)

func toggle_pause() -> void:
	if state == State.PLAY: paused = not paused

func back() -> void:
	if state == State.PLAY and not paused:
		paused = true
	elif state == State.TITLE:
		if players.is_empty(): get_tree().quit()
		players.clear()
	else:
		to_title()

func to_title() -> void:
	record_best()
	paused = false
	players.clear()
	clear_field()
	channel = null
	set_state(State.TITLE)
	static_noise = 1.0
	sound.play_song(0)

func move_for(p: Player) -> Vector2:
	if bot.is_valid(): return bot.call(p)
	var v := Vector2.ZERO
	if p.device.begins_with("pad"):
		var id := int(p.device.substr(3))
		v = Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if v.length() < 0.22: v = Vector2.ZERO
		v.x += float(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT))
		v.y += float(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP))
	else:
		var solo := keyboard_players() == 1
		if p.device == "wasd" or solo: v += keys(KEY_A, KEY_D, KEY_W, KEY_S)
		if p.device == "arrows" or solo: v += keys(KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN)
	return v.limit_length(1.0)

func keys(l: Key, r: Key, u: Key, d: Key) -> Vector2:
	return Vector2(float(Input.is_physical_key_pressed(r)) - float(Input.is_physical_key_pressed(l)),
		float(Input.is_physical_key_pressed(d)) - float(Input.is_physical_key_pressed(u)))

# --- Flow ----------------------------------------------------------------

func set_state(s: State) -> void:
	state = s
	state_time = 0.0

func start_run() -> void:
	score = 0
	season = 0
	channels_seen = 0
	for i in players.size():
		var p := players[i]
		p.hearts = Player.MAX_HEARTS
		p.pos = ARENA.get_center() + Vector2((i - (players.size() - 1) / 2.0) * 160, 150)
		p.vel = Vector2.ZERO
		p.trail.clear()
	begin_season()

func next_season() -> void:
	season += 1
	begin_season()

func begin_season() -> void:
	queue = Channel.lineup()
	queue.shuffle()
	queue.append(Channel.Finale.new())
	set_state(State.PLAY)
	next_channel()

func next_channel() -> void:
	clear_field()
	channel = queue.pop_front()
	channels_seen += 1
	level = channels_seen - 1 + season * 2
	channel_left = CHANNEL_TIME
	intro = INTRO_TIME
	spawn_wait = 0.0
	static_noise = 1.0
	channel.start(self)
	sound.play("static")
	sound.play_song({2: 0, 4: 1, 7: 2, 9: 3, 11: 4, 13: 5, 99: 6}[channel.number])
	for p in players:
		if not p.alive():
			p.hearts = 1  # fallen friends return with the next channel
			p.pos = random_point(200)
		p.invulnerable = INTRO_TIME + 0.4
	hearts.append(random_point(150))

func clear_field() -> void:
	enemies.clear()
	hearts.clear()
	orbs.clear()
	combo = 0

func record_best() -> void:
	if score > best:
		best = score
		if bot.is_valid(): return
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f: f.store_string(str(best))

# --- Simulation ----------------------------------------------------------

func step(dt: float) -> void:
	clock += dt
	state_time += dt
	shake = maxf(0.0, shake - 40.0 * dt)
	static_noise = maxf(0.0, static_noise - 1.9 * dt)
	hurt_flash = maxf(0.0, hurt_flash - 2.5 * dt)
	for q in particles:
		q.pos += q.vel * dt
		q.vel *= exp(-3.0 * dt)
		q.life -= dt
	particles = particles.filter(func(q): return q.life > 0.0)
	for q in popups:
		q.pos.y -= 70 * dt
		q.life -= dt
	popups = popups.filter(func(q): return q.life > 0.0)
	if state != State.PLAY:
		return

	for p in players:
		if p.alive() and p.step(dt, move_for(p), channel.grip, channel.push, ARENA):
			sound.play("dash", randf_range(0.9, 1.1))
	step_pickups(dt)
	if intro > 0.0:
		intro -= dt
		return

	combo_left -= dt
	if combo_left <= 0.0: combo = 0
	channel.step(self, dt)
	step_enemies(dt)
	if state != State.PLAY:
		return
	if channel.number == 99:
		if channel.finished(): win()
		return
	channel_left -= dt
	if channel_left <= 0.0:
		add_score(500, ARENA.get_center())
		next_channel()

func step_enemies(dt: float) -> void:
	spawn_wait -= dt
	if spawn_wait <= 0.0 and enemies.size() < 34:
		spawn_wait = maxf(0.32, 1.25 - level * 0.07) / channel.spawn_rate / (1.0 + 0.35 * (players.size() - 1))
		spawn_enemy()
	for e in enemies:
		if e.dead: continue
		var target := nearest_player(e.pos)
		if target == null: break
		e.step(dt, target.pos, channel.push, ARENA)
		if e.spawn > 0.0: continue
		for p in players:
			if p.alive() and p.pos.distance_to(e.pos) < p.RADIUS + e.radius - 6:
				if p.dashing():
					p.cooldown = 0.0  # kills refund the dash, so chains keep going
					kill(e)
				else:
					hit(p)
	# Keep the crowd from stacking into a single blob.
	for i in enemies.size():
		for j in range(i + 1, enemies.size()):
			var d := enemies[i].pos - enemies[j].pos
			var gap := enemies[i].radius + enemies[j].radius - d.length()
			if gap > 0.0 and d != Vector2.ZERO:
				enemies[i].pos += d.normalized() * gap * 0.25
				enemies[j].pos -= d.normalized() * gap * 0.25
	enemies = enemies.filter(func(e): return not e.dead)

func spawn_enemy() -> void:
	var at := random_point(60)
	for attempt in 12:
		var near := nearest_player(at)
		if near == null or near.pos.distance_to(at) > 330: break
		at = random_point(60)
	var roll := randf()
	var kind := Enemy.Kind.FUZZ
	if level >= 1 and roll < 0.2: kind = Enemy.Kind.ZIP
	elif level >= 2 and roll < 0.34: kind = Enemy.Kind.BLOCK
	enemies.append(Enemy.new(kind, at, level))

func step_pickups(dt: float) -> void:
	for o in orbs:
		o.life -= dt
		var p := nearest_player(o.pos)
		if p == null: continue
		var d: Vector2 = p.pos - o.pos
		if d.length() < 190: o.pos += d.normalized() * 850 * dt
		if d.length() < 48:
			o.life = 0.0
			score += 10 * maxi(1, combo)
			sound.play("orb", 1.0 + minf(combo, 12) * 0.05)
	orbs = orbs.filter(func(o): return o.life > 0.0)
	for h in hearts.duplicate():
		for p in players:
			if p.alive() and p.hearts < Player.MAX_HEARTS and p.pos.distance_to(h) < 66:
				p.hearts += 1
				hearts.erase(h)
				sound.play("heart")
				burst(h, Color("ff5c7a"), 14)
				break

func kill(e: Enemy) -> void:
	if e.dead: return
	e.dead = true
	combo += 1
	combo_left = 2.6
	add_score(50 * combo, e.pos)
	burst(e.pos, Color("e9ecff"), 14)
	shake = maxf(shake, 5.0)
	sound.play("kill", 1.0 + minf(combo, 14) * 0.05)
	for i in 3 if e.kind == Enemy.Kind.BLOCK else 1:
		orbs.append({"pos": e.pos + Vector2.from_angle(randf() * TAU) * 24, "life": 7.0})
	if e.kind == Enemy.Kind.BLOCK:
		for side in [-1, 1]:
			var child := Enemy.new(Enemy.Kind.FUZZ, e.pos + Vector2(side * 60, 0), level)
			child.spawn = 0.45
			enemies.append(child)

func hit(p: Player) -> void:
	if not p.alive() or p.dashing() or p.invulnerable > 0.0 or state != State.PLAY: return
	p.hearts -= 1
	p.invulnerable = 1.5
	combo = 0
	hurt_flash = 1.0
	shake = 20.0
	sound.play("hurt")
	burst(p.pos, p.color, 26)
	if not players.any(func(q): return q.alive()):
		record_best()
		set_state(State.OVER)
		static_noise = 1.0
		sound.music.stop()

func blast(at: Vector2, radius: float) -> void:
	## An environmental hit: hurts players and destroys enemies alike.
	for p in players:
		if p.alive() and p.pos.distance_to(at) < radius + p.RADIUS * 0.5: hit(p)
	for e in enemies:
		if e.spawn <= 0.0 and e.pos.distance_to(at) < radius + e.radius * 0.5: kill(e)

func win() -> void:
	add_score(5000 * (season + 1), ARENA.get_center())
	for i in 5: burst(channel.pos + Vector2(randf_range(-120, 120), randf_range(-80, 80)), Channel.Finale.BARS[i], 30)
	clear_field()
	record_best()
	for p in players: p.hearts = mini(Player.MAX_HEARTS, maxi(p.hearts, 0) + 2)
	shake = 26.0
	static_noise = 0.8
	sound.play("goal", 0.7)
	set_state(State.WON)

# --- Helpers -------------------------------------------------------------

func add_score(points: int, at: Vector2) -> void:
	score += points
	popups.append({"pos": at, "text": "+%d" % points, "life": 0.8})

func burst(at: Vector2, color: Color, count: int) -> void:
	if particles.size() > 500: return
	for i in count:
		particles.append({"pos": at, "vel": Vector2.from_angle(randf() * TAU) * randf_range(120, 720), "life": randf_range(0.25, 0.7), "color": color})

func random_point(margin: float) -> Vector2:
	var a := ARENA.grow(-margin)
	return a.position + Vector2(randf() * a.size.x, randf() * a.size.y)

func random_player() -> Player:
	var up := players.filter(func(p): return p.alive())
	return null if up.is_empty() else up.pick_random()

func nearest_player(at: Vector2) -> Player:
	var out: Player = null
	for p in players:
		if p.alive() and (out == null or p.pos.distance_squared_to(at) < out.pos.distance_squared_to(at)): out = p
	return out

func overlaps(r: Rect2, at: Vector2, radius: float) -> bool:
	return r.has_area() and at.distance_to(at.clamp(r.position, r.end)) < radius

func text(c: CanvasItem, s: String, at: Vector2, size: int, color: Color, centered := false) -> void:
	view.text(c, s, at, size, color, centered)
