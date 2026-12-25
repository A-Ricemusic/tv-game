class_name Player
extends RefCounted

const RADIUS := 30.0
const SPEED := 470.0
const DASH_SPEED := 1650.0
const DASH_TIME := 0.18
const DASH_COOLDOWN := 0.5
const MAX_HEARTS := 4
const COLORS: Array[Color] = [Color("ffd34d"), Color("4de1ff"), Color("ff6fae"), Color("8dff6a")]

var device := ""  # "wasd", "arrows" or "pad<N>"
var color := Color.WHITE
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := Vector2.RIGHT
var hearts := MAX_HEARTS
var dash_time := 0.0
var cooldown := 0.0
var invulnerable := 0.0
var dash_buffer := 0.0
var trail: Array[Vector2] = []

func alive() -> bool:
	return hearts > 0

func dashing() -> bool:
	return dash_time > 0.0

func step(dt: float, move: Vector2, grip: float, push: Vector2, arena: Rect2) -> bool:
	## Moves the player. Returns true on the frame a dash starts.
	var started := false
	cooldown = maxf(0.0, cooldown - dt)
	invulnerable = maxf(0.0, invulnerable - dt)
	dash_buffer = maxf(0.0, dash_buffer - dt)
	if move.length() > 0.15 and not dashing():
		facing = move.normalized()
	if dash_buffer > 0.0 and cooldown <= 0.0 and not dashing():
		dash_buffer = 0.0
		dash_time = DASH_TIME
		cooldown = DASH_COOLDOWN
		started = true
	if dashing():
		dash_time -= dt
		vel = facing * DASH_SPEED
		if dash_time <= 0.0:
			vel = facing * SPEED
			# A short grace period so a dash never ends in an unavoidable hit.
			invulnerable = maxf(invulnerable, 0.12)
		pos += vel * dt
	else:
		vel = vel.lerp(move * SPEED, 1.0 - exp(-grip * dt))
		pos += (vel + push) * dt
	pos = pos.clamp(arena.position + Vector2.ONE * RADIUS, arena.end - Vector2.ONE * RADIUS)
	trail.push_front(pos)
	if trail.size() > 9:
		trail.pop_back()
	return started
