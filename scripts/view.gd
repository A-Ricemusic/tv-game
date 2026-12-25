class_name View
extends Node2D
## Draws everything: world -> darkness -> HUD -> CRT filter.

var g: Game
var font := SystemFont.new()
var world := Node2D.new()
var dark := ColorRect.new()
var over := Node2D.new()
var crt := ColorRect.new()

func _ready() -> void:
	font.font_names = PackedStringArray(["DIN Condensed", "Avenir Next Condensed", "Roboto Condensed", "Arial Narrow", "sans-serif"])
	font.font_weight = 700
	world.draw.connect(draw_world)
	add_child(world)
	dark.size = Vector2(1920, 1080)
	dark.material = ShaderMaterial.new()
	dark.material.shader = load("res://shaders/dark.gdshader")
	add_child(dark)
	over.draw.connect(draw_over)
	add_child(over)
	var layer := CanvasLayer.new()
	add_child(layer)
	crt.size = Vector2(1920, 1080)
	crt.material = ShaderMaterial.new()
	crt.material.shader = load("res://shaders/crt.gdshader")
	layer.add_child(crt)

func refresh() -> void:
	world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (0.0 if g.paused else g.shake)
	crt.material.set_shader_parameter("noise_amount", g.static_noise)
	crt.material.set_shader_parameter("hurt", g.hurt_flash)
	dark.visible = is_horror()
	if dark.visible:
		var lights := PackedVector4Array()
		for p in g.players:
			if p.alive(): lights.append(Vector4(p.pos.x, p.pos.y, p.facing.x, p.facing.y))
		dark.material.set_shader_parameter("count", lights.size())
		while lights.size() < 4: lights.append(Vector4.ZERO)
		dark.material.set_shader_parameter("lights", lights)
	world.queue_redraw()
	over.queue_redraw()

func is_horror() -> bool:
	return g.state == Game.State.PLAY and g.channel != null and g.channel.number == 13

func text(c: CanvasItem, s: String, at: Vector2, size: int, color: Color, centered := false) -> void:
	if centered:
		at.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2
	c.draw_string(font, at + Vector2(3, 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.55 * color.a))
	c.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func draw_world() -> void:
	var c := world
	if g.channel == null:
		draw_title_backdrop()
		return
	var ch := g.channel
	c.draw_rect(Rect2(-60, -60, 2040, 1200), ch.dark.darkened(0.55))
	c.draw_rect(Game.ARENA, ch.dark)
	ch.draw(g, c)
	c.draw_rect(Game.ARENA, Color(ch.light, 0.85), false, 6)
	for h in g.hearts: heart(c, h, 26 + sin(g.clock * 6) * 4, Color("ff5c7a"))
	for o in g.orbs:
		if o.life > 1.5 or fmod(o.life, 0.2) > 0.1:
			c.draw_circle(o.pos, 18, Color(1, 0.88, 0.35, 0.25))
			c.draw_circle(o.pos, 9, Color("ffe884"))
	for e in g.enemies: draw_enemy(c, e)
	for p in g.players:
		if p.alive(): draw_player(c, p)
	for q in g.particles:
		var s: float = 13.0 * minf(1.0, q.life * 2.5)
		c.draw_rect(Rect2(q.pos - Vector2.ONE * s / 2, Vector2.ONE * s), q.color)

func draw_enemy(c: CanvasItem, e: Enemy) -> void:
	if e.spawn > 0.0:
		var k := clampf(e.spawn / 0.9, 0, 1)
		c.draw_arc(e.pos, e.radius + 45 * k, 0, TAU, 28, Color(1, 0.35, 0.4, 0.9 - 0.5 * k), 4)
		return
	var tint: Color = [Color("e9ecff"), Color("ff7a52"), Color("b48cff")][e.kind]
	if e.frozen: tint = Color("8fb4ff")
	if e.winding_up():
		c.draw_line(e.pos, e.pos + e.aim * 480, Color(1, 0.4, 0.25, 0.35), 14)
		if fmod(e.timer, 0.12) > 0.06: tint = Color.WHITE
	# A clump of TV static that re-rolls several times a second.
	c.draw_circle(e.pos, e.radius, Color(tint.darkened(0.65), 0.95))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(e.seed * 1000) + (0 if e.frozen else int(g.clock * 14))
	for i in int(e.radius * 0.9):
		var at := e.pos + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * e.radius * 1.1
		c.draw_rect(Rect2(at - Vector2(5, 4), Vector2(10, 8)), tint.darkened(rng.randf() * 0.6))
	eyes(c, e)

func eyes(c: CanvasItem, e: Enemy) -> void:
	for x in [-0.35, 0.35]:
		c.draw_circle(e.pos + Vector2(x, -0.1) * e.radius, e.radius * 0.24, Color("14141f"))
		c.draw_circle(e.pos + Vector2(x, -0.1) * e.radius, e.radius * 0.11, Color("ff3b4e"))

func draw_player(c: CanvasItem, p: Player) -> void:
	if p.dashing() or p.cooldown > Player.DASH_COOLDOWN - 0.3:
		for i in p.trail.size():
			c.draw_circle(p.trail[i], 28.0 - i * 2.5, Color(p.color, 0.32 - i * 0.03))
	if p.invulnerable > 0.0 and not p.dashing() and fmod(g.clock, 0.16) < 0.06: return
	draw_tv(c, p.pos, 1.0, p.color, p.facing, p.cooldown <= 0.0)

func draw_tv(c: CanvasItem, at: Vector2, k: float, color: Color, look: Vector2, ready: bool) -> void:
	c.draw_circle(at + Vector2(4, 30) * k, 24 * k, Color(0, 0, 0, 0.25))
	for x in [-17, 17]:
		c.draw_line(at + Vector2(0, -24) * k, at + Vector2(x, -50) * k, color, 5 * k)
		c.draw_circle(at + Vector2(x, -50) * k, 5 * k, Color.WHITE if ready else color.darkened(0.4))
	c.draw_rect(Rect2(at - Vector2(36, 28) * k, Vector2(72, 56) * k), color)
	c.draw_rect(Rect2(at - Vector2(29, 21) * k, Vector2(58, 42) * k), Color("12182b"))
	for x in [-12, 12]:
		c.draw_rect(Rect2(at + (Vector2(x - 4, -9) + look * 6) * k, Vector2(8, 17) * k), Color("d9fff7"))

func heart(c: CanvasItem, at: Vector2, s: float, color: Color) -> void:
	c.draw_circle(at + Vector2(-0.45, -0.3) * s, s * 0.52, color)
	c.draw_circle(at + Vector2(0.45, -0.3) * s, s * 0.52, color)
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.93, -0.08) * s, at + Vector2(0.93, -0.08) * s, at + Vector2(0, 1.0) * s]), color)

func draw_title_backdrop() -> void:
	var c := world
	c.draw_rect(Rect2(-60, -60, 2040, 1200), Color("11142b"))
	for i in 7:
		var x := fposmod(i * 300 + g.clock * 40, 2100) - 150
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 150, 0), Vector2(x - 150, 1080), Vector2(x - 300, 1080)]), Color(Channel.Finale.BARS[i], 0.12))

func draw_over() -> void:
	var c := over
	if is_horror() and g.intro <= 0.0:
		for e in g.enemies:
			if e.spawn <= 0.0: eyes(c, e)
	match g.state:
		Game.State.TITLE: draw_title(c)
		Game.State.PLAY: draw_hud(c)
		Game.State.WON:
			draw_hud(c)
			banner(c, "OFF THE AIR!", "Season %d complete" % (g.season + 1), "Press dash for a tougher season")
		Game.State.OVER:
			draw_hud(c)
			banner(c, "SIGNAL LOST", "Score %d     Best %d" % [g.score, g.best], "Press dash to play again     Esc / B for the title")
	if g.paused: banner(c, "PAUSED", "Press dash or P to continue", "Esc / B to quit to the title")

func banner(c: CanvasItem, big: String, mid: String, small: String) -> void:
	c.draw_rect(Rect2(0, 340, 1920, 400), Color(0.02, 0.02, 0.06, 0.85))
	text(c, big, Vector2(960, 510), 170, Color("ffd34d"), true)
	text(c, mid, Vector2(960, 605), 64, Color.WHITE, true)
	text(c, small, Vector2(960, 685), 46, Color("a9b3dd"), true)

func draw_hud(c: CanvasItem) -> void:
	var ch := g.channel
	for i in g.players.size():
		var p := g.players[i]
		var x := 80.0 + i * 210
		c.draw_rect(Rect2(x, 52, 34, 28), p.color if p.alive() else p.color.darkened(0.65))
		for h in Player.MAX_HEARTS:
			heart(c, Vector2(x + 58 + h * 34, 66), 14, Color("ff5c7a") if h < p.hearts else Color(1, 1, 1, 0.15))
	text(c, "%06d" % g.score, Vector2(1690, 95), 76, Color.WHITE)
	if g.combo > 1:
		text(c, "x%d" % g.combo, Vector2(1560, 95), 76, Color("ffd34d"))
	text(c, "CH %02d  %s" % [ch.number, ch.title], Vector2(960, 72), 52, ch.light, true)
	if ch.number != 99:
		c.draw_rect(Rect2(760, 90, 400, 12), Color(1, 1, 1, 0.15))
		c.draw_rect(Rect2(760, 90, 400 * clampf(g.channel_left / Game.CHANNEL_TIME, 0, 1), 12), ch.light)
	for q in g.popups: text(c, q.text, q.pos - Vector2(0, 40), 42, Color(1, 0.95, 0.6, minf(1, q.life * 2)), true)
	if g.intro > 0.0 and g.state == Game.State.PLAY and not g.paused:
		var a := clampf(g.intro * 3, 0, 1)
		c.draw_rect(Rect2(0, 370, 1920, 330), Color(0, 0, 0, 0.72 * a))
		text(c, "CH %02d" % ch.number, Vector2(960, 460), 76, Color(ch.light, a), true)
		text(c, ch.title, Vector2(960, 590), 140, Color(1, 1, 1, a), true)
		text(c, ch.rule, Vector2(960, 664), 54, Color(ch.light, a), true)

func draw_title(c: CanvasItem) -> void:
	text(c, "TV GAME", Vector2(960, 330), 280, Color("ffd34d"), true)
	text(c, "You're trapped in the television. Every channel has its own rules.", Vector2(960, 415), 52, Color("dfe5ff"), true)
	for i in 4:
		var at := Vector2(960 + (i - 1.5) * 300, 600)
		if i < g.players.size():
			var p := g.players[i]
			draw_tv(c, at + Vector2(0, sin(g.clock * 5 + i) * 8), 2.2, p.color, Vector2.from_angle(g.clock * 1.5 + i), true)
			text(c, {"wasd": "WASD + SPACE", "arrows": "ARROWS + ENTER"}.get(p.device, "CONTROLLER"), at + Vector2(0, 125), 38, p.color, true)
		else:
			c.draw_rect(Rect2(at - Vector2(80, 62), Vector2(160, 124)), Color(1, 1, 1, 0.14), false, 4)
			text(c, "OPEN", at + Vector2(0, 14), 40, Color(1, 1, 1, 0.3), true)
	var prompt := "Press SPACE, ENTER or controller A to join"
	if not g.players.is_empty(): prompt = "Press again to start, or grab another controller to join"
	text(c, prompt, Vector2(960, 835), 62, Color(1, 1, 1, 0.75 + 0.25 * sin(g.clock * 5)), true)
	text(c, "Move to dodge. DASH straight through blobs to destroy them.", Vector2(960, 915), 46, Color("a9b3dd"), true)
	text(c, "Best %d        P pause    M mute    F window    Esc quit" % g.best, Vector2(960, 1000), 38, Color("8089b5"), true)
