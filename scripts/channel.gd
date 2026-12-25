class_name Channel
extends RefCounted
## One TV channel: its look, its rule, and the hazards that enforce it.

var number := 0
var title := ""
var rule := ""
var dark := Color.BLACK
var light := Color.WHITE
var grip := 14.0        # how fast players change direction; low = slippery
var push := Vector2.ZERO  # constant drift applied to everyone
var spawn_rate := 1.0
var t := 0.0

func start(_g: Game) -> void: pass
func step(_g: Game, dt: float) -> void: t += dt
func draw(_g: Game, _c: CanvasItem) -> void: pass
func finished() -> bool: return false

static func lineup() -> Array[Channel]:
	return [News.new(), Weather.new(), Sports.new(), Space.new(), Cooking.new(), Horror.new()]


class News extends Channel:
	var bars: Array[Dictionary] = []
	var wait := 1.8

	func _init() -> void:
		number = 2; title = "BREAKING NEWS"; rule = "Slip through the gaps, or dash the headlines"
		dark = Color("101a3d"); light = Color("e8344e"); spawn_rate = 0.75

	func step(g: Game, dt: float) -> void:
		t += dt
		wait -= dt
		if wait <= 0.0:
			wait = maxf(1.7, 2.7 - g.level * 0.1)
			var down := bars.size() % 2 == 0 if randf() < 0.7 else randf() < 0.5
			var span := g.ARENA.size.x if down else g.ARENA.size.y
			bars.append({"down": down, "at": -70.0, "gap": randf_range(80, span - 400), "speed": 250.0 + g.level * 14.0,
				"text": ["LOCAL BLOB SPOTTED", "REMOTE STILL MISSING", "MORE AT ELEVEN", "EXPERTS: KEEP DASHING", "THIS JUST IN"].pick_random()})
		for b in bars:
			b.at += b.speed * dt
			for r in rects(g, b):
				for p in g.players:
					if g.overlaps(r, p.pos, p.RADIUS * 0.75):
						g.hit(p)
		bars = bars.filter(func(b): return b.at < (g.ARENA.size.y if b.down else g.ARENA.size.x))

	func rects(g: Game, b: Dictionary) -> Array[Rect2]:
		var a := g.ARENA
		var gap := 320.0
		var out: Array[Rect2] = []
		if b.down:
			out.append(Rect2(a.position.x, a.position.y + b.at, b.gap, 64))
			out.append(Rect2(a.position.x + b.gap + gap, a.position.y + b.at, a.size.x - b.gap - gap, 64))
		else:
			out.append(Rect2(a.position.x + b.at, a.position.y, 64, b.gap))
			out.append(Rect2(a.position.x + b.at, a.position.y + b.gap + gap, 64, a.size.y - b.gap - gap))
		for i in out.size():
			out[i] = out[i].intersection(a)
		return out

	func draw(g: Game, c: CanvasItem) -> void:
		for b in bars:
			for r in rects(g, b):
				if r.size.x < 1 or r.size.y < 1: continue
				c.draw_rect(r, light)
				c.draw_rect(r.grow(-5), Color("fff4f0"), false, 3)
				if b.down and r.size.x > 440:
					g.text(c, b.text, r.position + Vector2(24, 48), 44, Color.WHITE)


class Weather extends Channel:
	var strikes: Array[Dictionary] = []
	var wait := 1.5
	var gust := 0.0

	func _init() -> void:
		number = 4; title = "STORM WATCH"; rule = "Fight the wind. Lightning fries blobs too"
		dark = Color("16343f"); light = Color("7fe3ff")

	func step(g: Game, dt: float) -> void:
		t += dt
		gust -= dt
		if gust <= 0.0:
			gust = 4.5
			push = Vector2.from_angle(randf() * TAU) * 170.0
		wait -= dt
		if wait <= 0.0:
			wait = maxf(0.45, 1.0 - g.level * 0.05)
			var at := g.random_point(100)
			var target := g.random_player()
			if target and randf() < 0.45:
				at = target.pos + target.vel * 0.4
			strikes.append({"pos": at, "t": 1.1})
		for s in strikes:
			var before: float = s.t
			s.t -= dt
			if before > 0.0 and s.t <= 0.0:
				g.sound.play("boom", randf_range(0.9, 1.3))
				g.shake = maxf(g.shake, 9.0)
				g.blast(s.pos, 125.0)
		strikes = strikes.filter(func(s): return s.t > -0.22)

	func draw(g: Game, c: CanvasItem) -> void:
		for i in 70:
			var x := fposmod(i * 263.7 + push.x * t * 3.0, g.ARENA.size.x)
			var y := fposmod(i * 151.3 + (500.0 + push.y) * t * 1.6, g.ARENA.size.y)
			var at := g.ARENA.position + Vector2(x, y)
			c.draw_line(at, at - Vector2(push.x * 0.12, 26), Color(light, 0.25), 2)
		for s in strikes:
			if s.t > 0.0:
				c.draw_circle(s.pos, 125, Color(1, 0.9, 0.3, 0.12))
				c.draw_arc(s.pos, 125, 0, TAU, 40, Color("ffe14d"), 4)
				c.draw_arc(s.pos, 125 * (s.t / 1.1), 0, TAU, 40, Color("ffe14d"), 3)
			else:
				c.draw_circle(s.pos, 125, Color(1, 1, 0.85, 0.75))
				var from := Vector2(s.pos.x + 60, 0)
				for k in 6:
					var to: Vector2 = Vector2(s.pos.x + 60, 0).lerp(s.pos, (k + 1) / 6.0) + (Vector2(randf_range(-45, 45), 0) if k < 5 else Vector2.ZERO)
					c.draw_line(from, to, Color.WHITE, 11)
					from = to


class Sports extends Channel:
	var ball := Vector2.ZERO
	var vel := Vector2.ZERO
	var pause := 0.0
	const R := 62.0
	const GOAL := 170.0

	func _init() -> void:
		number = 7; title = "GAME NIGHT"; rule = "Dash the ball into either goal for big points"
		dark = Color("14462c"); light = Color("c9ff8a"); spawn_rate = 1.15

	func start(g: Game) -> void:
		ball = g.ARENA.get_center()

	func step(g: Game, dt: float) -> void:
		t += dt
		pause -= dt
		ball += vel * dt
		vel *= exp(-0.7 * dt)
		var a := g.ARENA.grow(-R)
		if absf(ball.y - g.ARENA.get_center().y) < GOAL and (ball.x < a.position.x or ball.x > a.end.x):
			g.add_score(1000, ball)
			g.sound.play("goal")
			g.burst(ball, light, 50)
			g.shake = 14.0
			ball = g.ARENA.get_center(); vel = Vector2.ZERO
		if ball.x < a.position.x or ball.x > a.end.x: vel.x *= -0.9
		if ball.y < a.position.y or ball.y > a.end.y: vel.y *= -0.9
		ball = ball.clamp(a.position, a.end)
		for p in g.players:
			if p.alive() and p.pos.distance_to(ball) < R + p.RADIUS:
				var away: Vector2 = (ball - p.pos).normalized()
				if p.dashing():
					vel = (p.facing + away * 0.6).normalized() * 1500.0
					if pause <= 0.0:
						g.sound.play("boss"); pause = 0.25
				else:
					vel += away * 60.0
				ball = p.pos + away * (R + p.RADIUS)
		if vel.length() > 350.0:
			for e in g.enemies:
				if e.spawn <= 0.0 and e.pos.distance_to(ball) < R + e.radius:
					g.kill(e)

	func draw(g: Game, c: CanvasItem) -> void:
		var a := g.ARENA
		var m := a.get_center()
		var line := Color(1, 1, 1, 0.28)
		c.draw_line(Vector2(m.x, a.position.y), Vector2(m.x, a.end.y), line, 5)
		c.draw_arc(m, 150, 0, TAU, 60, line, 5)
		for x in [a.position.x, a.end.x - 26]:
			c.draw_rect(Rect2(x, m.y - GOAL, 26, GOAL * 2), Color("ffd34d"))
		c.draw_circle(ball + Vector2(8, 12), R, Color(0, 0, 0, 0.3))
		c.draw_circle(ball, R, Color("fdfdf5"))
		for k in 5:
			c.draw_circle(ball + Vector2.from_angle(k * TAU / 5 + ball.x * 0.012) * 40, 13, Color("24303a"))
		c.draw_circle(ball, 15, Color("24303a"))


class Space extends Channel:
	var rocks: Array[Dictionary] = []
	var wait := 1.2

	func _init() -> void:
		number = 9; title = "DEEP SPACE"; rule = "Zero grip. Watch the red lines for meteors"
		dark = Color("150d33"); light = Color("b79bff"); grip = 1.5; spawn_rate = 0.8

	func step(g: Game, dt: float) -> void:
		t += dt
		wait -= dt
		if wait <= 0.0:
			wait = maxf(0.65, 1.35 - g.level * 0.07)
			var target := g.random_player()
			var aim: Vector2 = target.pos if target else g.ARENA.get_center()
			var dir := Vector2.from_angle(randf() * TAU)
			rocks.append({"pos": aim - dir * 1500, "dir": dir, "wait": 1.0, "r": randf_range(42, 78), "life": 4.0})
		for r in rocks:
			if r.wait > 0.0:
				r.wait -= dt
				continue
			r.life -= dt
			r.pos += r.dir * 1050 * dt
			g.blast(r.pos, r.r)
		rocks = rocks.filter(func(r): return r.life > 0.0)

	func draw(g: Game, c: CanvasItem) -> void:
		for i in 90:
			var at := g.ARENA.position + Vector2(fposmod(i * 377.1 - t * (10 + i % 5 * 9), g.ARENA.size.x), fposmod(i * 211.9, g.ARENA.size.y))
			c.draw_circle(at, 1.5 + i % 3, Color(1, 1, 1, 0.5))
		for r in rocks:
			if r.wait > 0.0:
				c.draw_line(r.pos, r.pos + r.dir * 3200, Color(1, 0.25, 0.3, 0.2 + 0.35 * (1.0 - r.wait)), r.r * 0.5)
			else:
				c.draw_line(r.pos, r.pos - r.dir * 190, Color(1, 0.55, 0.2, 0.45), r.r * 1.3)
				c.draw_circle(r.pos, r.r, Color("8d6f68"))
				c.draw_circle(r.pos + Vector2(-0.3, -0.2) * r.r, r.r * 0.25, Color("5e4844"))


class Cooking extends Channel:
	var hot: Array[int] = []
	var cycle := 0.0
	const WARN := 1.25
	const BURN := 1.1
	const COLS := 6
	const ROWS := 3

	func _init() -> void:
		number = 11; title = "KITCHEN HELL"; rule = "Burners glow before they flare. Cook the blobs"
		dark = Color("3d1c14"); light = Color("ff9a4d")

	func step(g: Game, dt: float) -> void:
		t += dt
		if cycle <= 0.0:
			cycle = WARN + BURN + 0.35
			var all := range(COLS * ROWS)
			all.shuffle()
			hot.assign(all.slice(0, mini(13, 8 + int(g.level * 0.5))))
		var before := cycle
		cycle -= dt
		if before > BURN + 0.35 and cycle <= BURN + 0.35:
			g.sound.play("boom", 1.5)
		if burning():
			for i in hot:
				g.blast(center(g, i), 118.0)

	func burning() -> bool:
		return cycle > 0.35 and cycle < BURN + 0.35

	func center(g: Game, i: int) -> Vector2:
		var cell := g.ARENA.size / Vector2(COLS, ROWS)
		return g.ARENA.position + cell * (Vector2(i % COLS, i / COLS) + Vector2(0.5, 0.5))

	func draw(g: Game, c: CanvasItem) -> void:
		for i in COLS * ROWS:
			var at := center(g, i)
			var is_hot := i in hot and cycle > 0.35
			var heat := clampf(1.0 - (cycle - BURN - 0.35) / WARN, 0.0, 1.0) if is_hot else 0.0
			c.draw_circle(at, 122, Color("1c1112"))
			for k in 3:
				c.draw_arc(at, 110 - k * 32, 0, TAU, 44, Color("4a3230").lerp(Color("ff4a1f"), heat), 9)
			if is_hot and burning():
				c.draw_circle(at, 118, Color(1, 0.45, 0.1, 0.5))
				for k in 12:
					var a := k * TAU / 12 + t * 3
					c.draw_circle(at + Vector2.from_angle(a) * (70 + 30 * sin(t * 17 + k * 2)), 20, Color(1, 0.85, 0.3, 0.8))


class Horror extends Channel:
	func _init() -> void:
		number = 13; title = "FRIGHT NIGHT"; rule = "They freeze in your flashlight. Don't look away"
		dark = Color("261334"); light = Color("d45bff"); spawn_rate = 1.25

	func step(g: Game, dt: float) -> void:
		t += dt
		for e in g.enemies:
			e.frozen = false
			for p in g.players:
				if not p.alive(): continue
				var d: Vector2 = e.pos - p.pos
				if d.length() < 700.0 and d.normalized().dot(p.facing) > 0.86:
					e.frozen = true

	func draw(g: Game, c: CanvasItem) -> void:
		for i in 9:
			var x := g.ARENA.position.x + 100 + i * 200
			c.draw_rect(Rect2(x, g.ARENA.position.y, 8, g.ARENA.size.y), Color(1, 1, 1, 0.05))


class Finale extends Channel:
	var pos := Vector2.ZERO
	var hp := 14
	var max_hp := 14
	var flash := 0.0
	var wait := 2.2
	var pattern := 0
	var shots: Array[Dictionary] = []
	const SIZE := Vector2(250, 180)
	const BARS: Array[Color] = [Color("f2f2f2"), Color("f5e84a"), Color("43e0e6"), Color("4be063"), Color("e052d8"), Color("e8413c"), Color("3d55ea")]

	func _init() -> void:
		number = 99; title = "PLEASE STAND BY"; rule = "Dash THE TEST PATTERN until it goes off the air"
		dark = Color("1a1a22"); light = Color("f2f2f2"); spawn_rate = 0.4

	func start(g: Game) -> void:
		max_hp = 12 + 4 * g.players.size() + int(g.season) * 3
		hp = max_hp
		pos = g.ARENA.get_center() - Vector2(0, 220)

	func finished() -> bool:
		return hp <= 0

	func body() -> Rect2:
		return Rect2(pos - SIZE / 2, SIZE)

	func fire(dir: Vector2, speed: float, i: int) -> void:
		shots.append({"pos": pos, "vel": dir * speed, "color": BARS[i % 7]})

	func step(g: Game, dt: float) -> void:
		t += dt
		flash = maxf(0.0, flash - dt)
		var angry := 1.0 - float(hp) / max_hp
		var goal := g.ARENA.get_center() + Vector2(sin(t * 0.7) * 600, sin(t * 1.1 + 4.7) * 240)
		pos = pos.lerp(goal, 1.0 - exp(-2.0 * dt))
		wait -= dt
		if wait <= 0.0:
			var target := g.random_player()
			var aim: Vector2 = (target.pos - pos).normalized() if target else Vector2.DOWN
			g.sound.play("boss", 1.4)
			if pattern % 3 == 0:
				for i in 14: fire(Vector2.from_angle(i * TAU / 14 + t), 270, i)
			elif pattern % 3 == 1:
				for i in 7: fire(aim.rotated((i - 3) * 0.17), 430, i)
			else:
				for i in 24:
					if i % 8 < 5: fire(Vector2.from_angle(i * TAU / 24 + t), 220 + i % 8 * 25, i)
			pattern += 1
			wait = lerpf(1.7, 0.95, angry)
		for s in shots:
			s.pos += s.vel * dt
			for p in g.players:
				if p.alive() and p.pos.distance_to(s.pos) < 14 + p.RADIUS * 0.8:
					g.hit(p)
		shots = shots.filter(func(s): return g.ARENA.has_point(s.pos))
		for p in g.players:
			if p.alive() and g.overlaps(body(), p.pos, p.RADIUS):
				if p.dashing():
					if flash <= 0.0:
						hp -= 1
						flash = 0.22
						g.add_score(200, p.pos)
						g.burst(p.pos, BARS[hp % 7], 16)
						g.sound.play("boss")
						g.shake = 10.0
					# Bounce off so each dash is one hit and a clean getaway.
					p.dash_time = 0.0
					p.cooldown = 0.12
					p.invulnerable = maxf(p.invulnerable, 0.45)
					p.vel = (p.pos - pos).normalized() * 1500.0
				else:
					g.hit(p)

	func draw(g: Game, c: CanvasItem) -> void:
		for s in shots:
			c.draw_circle(s.pos, 19, Color(s.color, 0.3))
			c.draw_circle(s.pos, 13, s.color)
		var r := body()
		c.draw_line(pos - Vector2(0, 90), pos + Vector2(-60, -160), Color("9a9aac"), 7)
		c.draw_line(pos - Vector2(0, 90), pos + Vector2(60, -160), Color("9a9aac"), 7)
		c.draw_rect(r.grow(16), Color("5b3b2a"))
		for i in 7:
			var bar := Rect2(r.position + Vector2(i * r.size.x / 7, 0), Vector2(r.size.x / 7 + 1, r.size.y))
			c.draw_rect(bar, Color.WHITE if flash > 0.1 else BARS[i])
		var target := g.nearest_player(pos)
		var look: Vector2 = (target.pos - pos).normalized() * 9 if target else Vector2.ZERO
		for x in [-52, 52]:
			c.draw_circle(pos + Vector2(x, -14), 31, Color("111118"))
			c.draw_circle(pos + Vector2(x, -14) + look, 13, Color.WHITE)
			c.draw_line(pos + Vector2(x * 1.6, -62), pos + Vector2(x * 0.45, -42), Color("111118"), 10)
		c.draw_rect(Rect2(pos + Vector2(-45, 40), Vector2(90, 18)), Color("111118"))
		var w := 900.0
		var bar_at := Vector2(960 - w / 2, 1022)
		c.draw_rect(Rect2(bar_at, Vector2(w, 26)), Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(bar_at, Vector2(w * maxf(0, hp) / max_hp, 26)), Color("e8413c"))
