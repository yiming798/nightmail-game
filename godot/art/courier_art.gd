extends Node2D
## Original vector-drawn courier. Feet are at local (0, 0).
## Public inputs: facing (+/-1), speed (world pixels/second), carrying_mail.

@export var facing: float = 1.0
@export var speed: float = 0.0
@export var carrying_mail: bool = true
@export var coat_color: Color = Color("#345b77")
@export var pose: String = "walk" # walk / climb / pull / tune / jump / hand

const OUTLINE := Color("#41474a")
const SKIN := Color("#d5a68b")
const LIGHT := Color("#ecdfc5")
const LEATHER := Color("#ab7059")
var _phase: float = 0.0
var _breath_phase: float = 0.0

func _process(delta: float) -> void:
	var cadence := lerpf(4.6, 9.0, clampf(absf(speed) / 180.0, 0.0, 1.0))
	if pose == "pull":
		cadence = 3.8
	elif pose == "tune":
		cadence = 2.8
	_phase = fmod(_phase + delta * cadence, TAU)
	_breath_phase = fmod(_breath_phase + delta * 1.7, TAU)
	queue_redraw()

func _poly(points: Array, fill: Color, edge: Color = OUTLINE, thickness: float = 0.95) -> void:
	var p := PackedVector2Array(points)
	draw_colored_polygon(p, fill)
	if edge.a > 0.0:
		p.append(p[0])
		draw_polyline(p, edge, thickness, true)

func _limb(a: Vector2, joint: Vector2, b: Vector2, color: Color, width: float) -> void:
	var curve := PackedVector2Array([a, a.lerp(joint, 0.7), joint, joint.lerp(b, 0.3), b])
	draw_polyline(curve, OUTLINE, width + 1.4, true)
	draw_polyline(curve, color, width, true)
	draw_circle(joint, width * 0.46, color)

func _arm(shoulder: Vector2, elbow: Vector2, hand: Vector2, color: Color) -> void:
	var direction := (hand - elbow).normalized()
	var cuff := hand - direction * 3.2
	_limb(shoulder, elbow, cuff, color, 4.5)
	var across := Vector2(-direction.y, direction.x) * 2.3
	draw_line(cuff - across, cuff + across, color.lerp(LIGHT, 0.36), 1.5, true)
	draw_circle(hand, 2.55, OUTLINE)
	draw_circle(hand + Vector2(-0.25, -0.25), 2.05, SKIN)
	draw_line(hand + Vector2(-1.0, -1.2), hand + Vector2(0.8, -1.4), Color("#edc8a9"), 0.8, true)

func _boot(ankle: Vector2, far: bool = false) -> void:
	var leather := Color("#65594c") if far else Color("#786250")
	_poly([ankle + Vector2(-3.4, -2.0), ankle + Vector2(2.7, -2.0), ankle + Vector2(4, 0), ankle + Vector2(7.2, 1), ankle + Vector2(7.8, 2.5), ankle + Vector2(-3.8, 2.5)], leather)
	draw_line(ankle + Vector2(-3.7, 2.8), ankle + Vector2(7.5, 2.8), OUTLINE, 1.1, true)
	draw_line(ankle + Vector2(-2, -1.4), ankle + Vector2(2.5, -1.1), Color("#ad9477"), 0.85, true)
	draw_line(ankle + Vector2(2.5, 0), ankle + Vector2(5, 0.8), Color("#b59b7d"), 0.75, true)

func _bag(at: Vector2, on_back: bool = false) -> void:
	var w := 14.0 if on_back else 11.0
	_poly([at, at + Vector2(w, 1), at + Vector2(w - 0.5, 12), at + Vector2(1.5, 12.6), at + Vector2(-0.5, 10)], LEATHER)
	_poly([at + Vector2(w - 2, 2), at + Vector2(w, 1), at + Vector2(w - 0.5, 12), at + Vector2(w - 2.5, 11)], Color("#885e51"), Color.TRANSPARENT)
	_poly([at + Vector2(-0.6, -1.0), at + Vector2(w + 0.3, 0.3), at + Vector2(w - 0.7, 4.3), at + Vector2(1, 4.6)], Color("#c18a69"))
	draw_polyline(PackedVector2Array([at + Vector2(1.4, 6), at + Vector2(2.4, 10.6), at + Vector2(w - 2.6, 10.2)]), Color("#d0aa85"), 0.7, true)
	draw_line(at + Vector2(1, 0), at + Vector2(w - 1, 1), Color("#e1b48a"), 0.8, true)
	draw_line(at + Vector2(w * 0.5, 3), at + Vector2(w * 0.5, 7), Color("#735849"), 2.2, true)
	draw_rect(Rect2(at + Vector2(w * 0.5 - 1.2, 4.6), Vector2(2.4, 2)), Color("#dcc49a"), false, 0.8)

func _head() -> void:
	_poly([Vector2(-4.5, -45.9), Vector2(3.4, -47), Vector2(6.5, -44), Vector2(7, -42), Vector2(9, -40.8), Vector2(7.1, -39.6), Vector2(6.1, -36.9), Vector2(2.8, -35.4), Vector2(-3.4, -37.5), Vector2(-5.2, -41)], SKIN)
	_poly([Vector2(-4, -43.2), Vector2(-0.7, -41), Vector2(0, -36.2), Vector2(-3.4, -37.5)], Color("#ba8c77"), Color.TRANSPARENT)
	_poly([Vector2(-5.2, -45), Vector2(-0.5, -45.5), Vector2(-2.5, -41), Vector2(-4.5, -39)], Color("#655b51"), Color.TRANSPARENT)
	draw_circle(Vector2(-1.9, -40.5), 1.8, SKIN)
	draw_arc(Vector2(-1.7, -40.3), 0.9, 2.0, 4.9, 6, Color("#a87e6b"), 0.7, true)
	draw_line(Vector2(3.7, -43.1), Vector2(5.8, -42.8), Color("#66534b"), 0.7, true)
	draw_circle(Vector2(5.2, -41.6), 0.72, OUTLINE)
	draw_line(Vector2(5.8, -38.4), Vector2(7, -38.6), Color("#9e7465"), 0.7, true)
	draw_line(Vector2(0.2, -44.4), Vector2(3.2, -44.8), Color("#ecc5a5"), 1.0, true)
	_poly([Vector2(-6.6, -46.7), Vector2(-5, -49.2), Vector2(-1.5, -50.5), Vector2(3.7, -50.1), Vector2(6.8, -48.2), Vector2(7.3, -46.1), Vector2(0.2, -44.9), Vector2(-5.5, -45.1)], coat_color.darkened(0.16))
	_poly([Vector2(-5.6, -45.9), Vector2(3.2, -46.1), Vector2(9.2, -45.5), Vector2(9.7, -44.4), Vector2(5.6, -44.1), Vector2(-4.9, -44.7)], Color("#314b59"), OUTLINE, 0.8)
	draw_polyline(PackedVector2Array([Vector2(-4.8, -48.2), Vector2(-1.2, -49.4), Vector2(3.8, -49)]), coat_color.lerp(LIGHT, 0.4), 0.9, true)
	draw_line(Vector2(-4, -45.5), Vector2(3, -45.6), Color("#b7a88a"), 0.7, true)

func _draw() -> void:
	if pose == "climb":
		_draw_climbing()
		return
	var moving := clampf(absf(speed) / 110.0, 0.0, 1.0)
	if pose in ["pull", "tune", "hand"]:
		moving = 0.0
	var cycle := sin(_phase)
	var stride := cycle * 6.3 * moving
	var bob := Vector2(moving * 0.7, -absf(cos(_phase)) * 0.75 * moving + sin(_breath_phase) * 0.25 * (1.0 - moving))
	var far_ankle := Vector2(-5 - stride, -3.4 - maxf(cos(_phase), 0.0) * 2.7 * moving)
	var near_ankle := Vector2(3 + stride, -3.4 - maxf(-cos(_phase), 0.0) * 2.7 * moving)
	if pose == "jump":
		bob = Vector2(0.5, -0.6)
		far_ankle = Vector2(-9, -6)
		near_ankle = Vector2(8, -3.4)
	elif pose == "pull":
		bob += Vector2(-1.0 - cycle * 0.6, 0.5 + cycle * 0.6)
		far_ankle.x = -7
		near_ankle.x = 5
	var mirror := Vector2(1.0 if facing >= 0.0 else -1.0, 1.0)
	if pose != "jump":
		draw_set_transform(Vector2(1.5, 0.5), 0, Vector2(1, 0.15))
		draw_circle(Vector2.ZERO, 11, Color(0.19, 0.24, 0.25, 0.16))
	draw_set_transform(Vector2.ZERO, 0, mirror)
	_limb(Vector2(-3, -19) + bob, Vector2(-4 - stride * 0.3, -11), far_ankle, Color("#344953"), 5.2)
	_boot(far_ankle, true)
	_limb(Vector2(3, -19) + bob, Vector2(5 + stride * 0.3, -11.5), near_ankle, Color("#3f5360"), 5.7)
	_boot(near_ankle)
	draw_set_transform(bob, 0, mirror)
	var far_hand := Vector2(1 - stride * 0.6, -19.5)
	var near_hand := Vector2(7 + stride * 0.6, -20.5)
	var far_elbow := Vector2(-2.4 - stride * 0.26, -25.4)
	var near_elbow := Vector2(6.8 + stride * 0.23, -25.5)
	if pose == "pull":
		far_hand = Vector2(12, -38 + cycle * 3.4)
		near_hand = Vector2(9.5, -35 + cycle * 3.4)
		far_elbow = Vector2(4.5, -34 + cycle)
		near_elbow = Vector2(10, -29 + cycle * 1.5)
	elif pose == "tune":
		far_hand = Vector2(14, -29)
		near_hand = Vector2(15 + cycle * 0.8, -28 + cos(_phase) * 0.7)
		far_elbow = Vector2(6.5, -24)
		near_elbow = Vector2(10, -23.5)
	elif pose == "hand":
		far_hand = Vector2(10, -26)
		near_hand = Vector2(22, -28)
		far_elbow = Vector2(3, -23)
		near_elbow = Vector2(12, -25)
	elif pose == "jump":
		far_hand = Vector2(-4, -38)
		near_hand = Vector2(12, -36)
		far_elbow = Vector2(-8, -32)
		near_elbow = Vector2(12.5, -29)
	_arm(Vector2(-3, -32), far_elbow, far_hand, coat_color.darkened(0.13))
	_poly([Vector2(-6, -34), Vector2(-1, -35.4), Vector2(4.5, -34.3), Vector2(7, -29), Vector2(7.5, -23), Vector2(8, -17.5), Vector2(-1, -16.8), Vector2(-8.4, -18), Vector2(-7.4, -27)], coat_color)
	_poly([Vector2(-5.8, -33), Vector2(-2.6, -34), Vector2(-1.1, -27), Vector2(-2.4, -18.4), Vector2(-6.8, -19.2)], coat_color.lerp(LIGHT, 0.16), Color.TRANSPARENT)
	_poly([Vector2(5.6, -30), Vector2(7, -25), Vector2(7.6, -18.3), Vector2(3.8, -18)], coat_color.darkened(0.15), Color.TRANSPARENT)
	draw_polyline(PackedVector2Array([Vector2(1.4, -30), Vector2(2.6, -24), Vector2(2, -18.2)]), coat_color.lightened(0.19), 0.75, true)
	draw_line(Vector2(-5.8, -19), Vector2(0, -18.4), coat_color.lerp(LIGHT, 0.28), 0.8, true)
	draw_line(Vector2(-4, -24), Vector2(-0.5, -24.5), coat_color.darkened(0.25), 0.9, true)
	for y in [-28.0, -23.5]:
		draw_circle(Vector2(2, y), 0.7, Color("#c1ae86"))
	_poly([Vector2(-3.4, -35.4), Vector2(0.5, -36.3), Vector2(3.9, -34.3), Vector2(1.3, -30.5), Vector2(-1.2, -32.4)], LIGHT, OUTLINE, 0.7)
	_poly([Vector2(0, -32.5), Vector2(2, -32.2), Vector2(0.7, -26.3), Vector2(-1.5, -27.5)], Color("#bb8064"), Color.TRANSPARENT)
	_head()
	if carrying_mail:
		draw_line(Vector2(-5.4, -33.5), Vector2(9, -20), Color("#695344"), 2.8, true)
		draw_line(Vector2(-5.8, -33.7), Vector2(8.5, -20.5), Color("#c3a283"), 0.7, true)
		_bag(Vector2(3, -22 + sin(_phase - 0.45) * moving * 0.65))
	_arm(Vector2(4.2, -31.5), near_elbow, near_hand, coat_color.lerp(LIGHT, 0.09))
	if pose == "hand":
		_poly([Vector2(18, -33), Vector2(31, -32.5), Vector2(31, -25), Vector2(18, -25.5)], LIGHT, Color("#8e8673"), 0.7)
		draw_polyline(PackedVector2Array([Vector2(18, -33), Vector2(24.5, -28.6), Vector2(31, -32.5)]), Color("#ad9b80"), 0.7, true)
		draw_rect(Rect2(27.7, -31.6, 2, 2.2), Color("#8b9b92"))
	draw_set_transform(Vector2.ZERO)

func _draw_climbing() -> void:
	var movement := clampf(absf(speed) / 80.0, 0.0, 1.0)
	var stride := sin(_phase) * 7.0 * movement
	var sway := Vector2(sin(_phase) * movement * 0.6, sin(_breath_phase) * 0.2)
	var left_foot := Vector2(-8, -3.4 - maxf(stride, 0) * 0.8)
	var right_foot := Vector2(5, -3.4 - maxf(-stride, 0) * 0.8)
	draw_set_transform(Vector2.ZERO)
	_limb(Vector2(-4, -19) + sway, Vector2(-8.5, -11 - maxf(stride, 0) * 0.6), left_foot, Color("#3e525c"), 5.2)
	_limb(Vector2(4, -19) + sway, Vector2(9, -11 - maxf(-stride, 0) * 0.6), right_foot, Color("#3e525c"), 5.2)
	_boot(left_foot, true)
	_boot(right_foot)
	draw_set_transform(sway)
	_poly([Vector2(-7, -34), Vector2(-2, -35.5), Vector2(5, -34.8), Vector2(7.5, -30), Vector2(8, -18), Vector2(-1, -17), Vector2(-8.5, -18.5)], coat_color)
	draw_line(Vector2(-5.8, -31), Vector2(-6.4, -20), coat_color.lerp(LIGHT, 0.26), 1.1, true)
	draw_line(Vector2(-6, -19), Vector2(6, -18.5), coat_color.lerp(LIGHT, 0.2), 0.8, true)
	_arm(Vector2(-6, -31), Vector2(-12.4, -34 + stride * 0.2), Vector2(-12, -41 + stride * 0.65), coat_color.darkened(0.04))
	_arm(Vector2(6, -31), Vector2(13, -34 - stride * 0.2), Vector2(12, -41 - stride * 0.65), coat_color.lerp(LIGHT, 0.08))
	_poly([Vector2(-4.7, -44.7), Vector2(4.6, -44.5), Vector2(5, -37.5), Vector2(1, -35.5), Vector2(-4.3, -37)], Color("#b38d76"))
	draw_circle(Vector2(-5, -40.2), 1.6, SKIN)
	draw_circle(Vector2(5, -40.2), 1.6, SKIN)
	_poly([Vector2(-6.7, -46.2), Vector2(-4.8, -49.5), Vector2(-1.5, -50.5), Vector2(4, -49.9), Vector2(6.7, -46.6), Vector2(5.7, -41.9), Vector2(-5.8, -42.2)], coat_color.darkened(0.17))
	draw_polyline(PackedVector2Array([Vector2(-5.4, -47.4), Vector2(-1.3, -49.2), Vector2(3.7, -48.8)]), coat_color.lerp(LIGHT, 0.35), 1, true)
	draw_line(Vector2(-5.5, -42.7), Vector2(5.3, -42.5), Color("#829092"), 1, true)
	_poly([Vector2(-4, -35.8), Vector2(4, -35.6), Vector2(3, -33), Vector2(-3, -33.5)], LIGHT, Color.TRANSPARENT)
	if carrying_mail:
		draw_line(Vector2(-5, -34), Vector2(-5, -22), Color("#c0a080"), 2, true)
		draw_line(Vector2(5, -34), Vector2(5, -22), Color("#79624e"), 2, true)
		_bag(Vector2(-7, -31), true)
	draw_set_transform(Vector2.ZERO)
