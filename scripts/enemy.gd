class_name Enemy
extends RefCounted

enum Kind { FUZZ, ZIP, BLOCK }

var kind := Kind.FUZZ
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var radius := 30.0
var spawn := 0.9  # telegraph time before it becomes solid
var timer := 0.0
var aim := Vector2.RIGHT
var speed := 170.0
var frozen := false
var dead := false
var seed := randf() * 10.0

func _init(k: Kind, at: Vector2, level: float) -> void:
	kind = k
	pos = at
	match k:
		Kind.FUZZ:
			speed = 165.0 + level * 14.0
		Kind.ZIP:
			radius = 26.0
			speed = 130.0
			timer = randf_range(1.0, 2.0)
		Kind.BLOCK:
			radius = 46.0
			speed = 95.0 + level * 8.0

func step(dt: float, target: Vector2, push: Vector2, arena: Rect2) -> void:
	if spawn > 0.0:
		spawn -= dt
		return
	if frozen:
		return
	var to := (target - pos).normalized()
	if kind == Kind.ZIP:
		timer -= dt
		if timer > 0.6:
			vel = vel.lerp(to * speed, 4.0 * dt)
			aim = to
		elif timer > 0.0:
			vel = vel.lerp(Vector2.ZERO, 10.0 * dt)  # wind-up, aim is locked
		elif timer > -0.45:
			vel = aim * 1050.0
		else:
			timer = randf_range(1.5, 2.4)
	else:
		vel = vel.lerp(to * speed, 3.0 * dt)
	pos += (vel + push * 0.6) * dt
	pos = pos.clamp(arena.position + Vector2.ONE * radius, arena.end - Vector2.ONE * radius)

func winding_up() -> bool:
	return kind == Kind.ZIP and spawn <= 0.0 and timer <= 0.6 and timer > 0.0
