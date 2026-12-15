extends Node3D
## Inertial motion in the plane of the desk, in millimetres. No navigation
## coordinates are needed. Only the casting rocks, never the player's marker.

const FOOT := 23.
const DIAMETER := 32.
const FLOOR_COINS := [0, 1, 3]
const TOP := 2
const SLIP := [.74, 1., 1.19, .86]

var _desk
var _vessel: MeshInstance3D
var _contact: MeshInstance3D
var _shadow: Transform3D
var _quill: MeshInstance3D
var _nib: Transform3D
var _coins: MultiMeshInstance3D
var _rest: Array[Transform3D]
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _spin := PackedFloat32Array()
var _turn := PackedFloat32Array()
var _height := 0.
var _lift := 0.
var _elapsed := -1.
# X is the heel of the casting, Y is the needle, Z is the quill.
var _angles := Vector3.ZERO
var _rates := Vector3.ZERO
var _load := Vector2.ZERO


func setup(desk) -> void:
	_desk = desk
	_vessel = desk.boat.get_node("Vessel")
	_contact = desk._boat_contact
	_shadow = _contact.transform
	_quill = desk._stationery.get_node("Quill")
	_nib = _quill.transform
	_rest = desk._stationery.coin_rest
	_coins = desk._stationery.loose_change()
	_coins.name = "Loose change"
	_coins.hide()
	add_child(_coins)
	_pos.resize(_rest.size())
	_vel.resize(_rest.size())
	_spin.resize(_rest.size())
	_turn.resize(_rest.size())


func _reset() -> void:
	_elapsed = -1.
	_angles = Vector3.ZERO
	_rates = Vector3.ZERO
	_load = Vector2.ZERO
	_height = 0.
	_lift = 0.
	_vel.fill(Vector2.ZERO)
	_spin.fill(0.)
	_turn.fill(0.)
	for i in _rest.size():
		var p := _rest[i].origin
		_pos[i] = Vector2(p.x, p.z)
		_coins.multimesh.set_instance_transform(i, _rest[i])
	_coins.hide()
	_desk._stationery.get_node("Coins").show()
	_quill.transform = _nib
	_desk._materials.set_swell(0., 0., 0.)
	if _desk._held != -2:
		_vessel.transform = Transform3D.IDENTITY
		_contact.transform = _shadow


func apply_motion(speed: float, roll: float, impact: float, elapsed: float, soft: bool) -> void:
	if speed == 0. and roll == 0. and impact == 0.:
		if _elapsed >= 0.:
			_reset()
		return
	if _elapsed < 0. or elapsed < _elapsed:
		_reset()
		_elapsed = 0.
		_desk._stationery.get_node("Coins").hide()
		_coins.show()
	# Bound the integration step even during fast travel and low frame rates.
	var dt := minf(elapsed - _elapsed, .25)
	var steps := ceili(dt * 120.)
	var pressure := Vector2(roll, impact)
	var previous := _load
	for i in steps:
		var force := _load.lerp(pressure, float(i + 1) / steps)
		# The top coin breaks contact only on the leading edge of a blow.
		if previous.y < .54 and force.y >= .54 and not soft:
			_lift = 475.
		_advance(force.x, force.y, dt / steps)
		previous = force
	_elapsed = elapsed
	_load = pressure
	# Fade the residual travel of springs before the camera settles at the table.
	var gain := smoothstep(0., .57, maxf(speed, maxf(absf(roll), impact))) * (.17 if soft else 1.)
	var heel := clampf(_angles.x, -.32, .32)
	var pitch := .034 * speed * sin(elapsed * 3.7) - .09 * impact
	_rock(Vector3(heel, 0., pitch) * gain)
	_slide(gain)
	var flutter := sin(13. * elapsed) * impact * .025
	var sway := clampf(_angles.z + flutter, -.19, .19) * gain
	_quill.basis = Basis(Vector3.FORWARD, sway) * _nib.basis
	_desk._materials.set_swell(
		clampf(_angles.y, -.85, .85) * gain,
		clampf(.33 * roll + .24 * impact + flutter, -.38, .38) * gain,
		(.11 * absf(roll) + .29 * impact) * gain
	)


func _advance(roll: float, impact: float, dt: float) -> void:
	# Three different spring periods let the needle overshoot and the harder
	# brass foot settle first. The nib stays in the neck of the inkwell.
	var target := (Vector3(.19, -.45, .14) * roll).lerp(Vector3(.32, -.82, .185), impact)
	_rates += ((target - _angles) * Vector3(192, 79, 144) - _rates * Vector3(14, 5, 7)) * dt
	_angles += _rates * dt
	if _height > 0. or _lift > 0.:
		_lift -= 5200. * dt
		_height += _lift * dt
		if _height <= 0.:
			_height = 0.
			_lift = -_lift * .32 if _lift < -90. else 0.
	var acceleration := Vector2(1120. * roll, 1030. * impact)
	for i in _rest.size():
		var home := _rest[i].origin
		var offset := _pos[i] - Vector2(home.x, home.z)
		var force: Vector2 = acceleration * SLIP[i]
		_vel[i] += (force - offset * 21. - _vel[i] * 6.) * dt
		_pos[i] += _vel[i] * dt
		_turn[i] += (-_turn[i] * 10. - _spin[i] * 22. - _vel[i].x * .054) * dt
		_spin[i] += _turn[i] * dt
	for i in FLOOR_COINS:
		for j in FLOOR_COINS:
			if j > i:
				_collide(i, j)
	# Keep the loose coin supported by the rim of the one below.
	var delta := _pos[TOP] - _pos[1]
	_pos[TOP] = _pos[1] + delta.limit_length(15.)


func _collide(i: int, j: int) -> void:
	var gap := _pos[j] - _pos[i]
	if gap.length_squared() >= DIAMETER * DIAMETER:
		return
	var normal := gap.normalized()
	var half := .5 * (DIAMETER - gap.length()) * normal
	_pos[i] -= half
	_pos[j] += half
	var closing := (_vel[i] - _vel[j]).dot(normal)
	if closing > 0.:
		var impulse := normal * (.73 * closing)
		_vel[i] -= impulse
		_vel[j] += impulse
		var twist := clampf(normal.cross(_vel[i] - _vel[j]), -closing, closing) * .012
		_turn[i] += twist
		_turn[j] += twist


func _slide(gain: float) -> void:
	for i in _rest.size():
		var pose := _rest[i]
		var goal := Vector3(_pos[i].x, pose.origin.y, _pos[i].y)
		pose.origin = pose.origin.lerp(goal, gain)
		pose.basis = Basis(Vector3.UP, _spin[i] * gain) * pose.basis
		if i == TOP and _height > 0.:
			pose.origin.y += _height * gain
			var tilt := minf(_height * .05, .73) * gain
			pose.basis = Basis(Vector3.BACK, tilt) * pose.basis
		_coins.multimesh.set_instance_transform(i, pose)


func _rock(lean: Vector3) -> void:
	if _desk._held == -2:
		return
	# Convert the downhill direction into the current model space every frame,
	# including while the river lesson places and turns the piece.
	var angle := lean.length()
	var downhill: Vector3 = _desk.boat.basis.orthonormalized().inverse() * lean.normalized()
	var pivot := downhill * FOOT
	var tilt := Basis(Vector3.UP.cross(downhill), angle) if angle > 0. else Basis.IDENTITY
	_vessel.transform = Transform3D(tilt, pivot - tilt * pivot)
	# Move the darkest part of the shadow to the loaded edge of the foot.
	_contact.scale = Vector3.ONE * (1. - angle * .75)
	_contact.position = _shadow.origin + pivot * angle * .81
