class_name MotorcycleCamera
extends Node3D
## Dual-mode motorcycle camera controller supporting Third-Person Chase Cam
## (with speed-based FOV, horizon-leveled lag, and adjustable distance)
## and First-Person Rider Cam mounted at helmet height.

enum CameraMode { THIRD_PERSON = 0, FIRST_PERSON = 1 }

@export var target_bike_path: NodePath
@export var first_person_anchor_path: NodePath

@onready var camera: Camera3D = $Camera3D

var mode: CameraMode = CameraMode.THIRD_PERSON
var _bike: MotorcycleController
var _fp_anchor: Node3D
var _orbit_yaw_offset: float = 0.0
var _smooth_pos: Vector3
var _smooth_yaw: float = 0.0


func _ready() -> void:
	_bike = get_node_or_null(target_bike_path) as MotorcycleController
	_fp_anchor = get_node_or_null(first_person_anchor_path) as Node3D
	if _bike:
		_smooth_pos = _bike.global_position
		_smooth_yaw = _bike.global_rotation.y

	InputManager.camera_switch_requested.connect(toggle_camera_mode)


func toggle_camera_mode() -> void:
	mode = CameraMode.FIRST_PERSON if mode == CameraMode.THIRD_PERSON else CameraMode.THIRD_PERSON
	_orbit_yaw_offset = 0.0
	if _bike and _bike.bike_builder:
		_bike.bike_builder.set_rider_head_visible(mode != CameraMode.FIRST_PERSON)


func get_mode_name() -> String:
	return "1st Person" if mode == CameraMode.FIRST_PERSON else "3rd Person"


func _physics_process(delta: float) -> void:
	if _bike == null or camera == null:
		return

	if _bike.bike_builder:
		_bike.bike_builder.set_rider_head_visible(mode != CameraMode.FIRST_PERSON)

	var speed_t: float = clampf(_bike.speed_kmh / 115.0, 0.0, 1.0)

	if mode == CameraMode.FIRST_PERSON and _fp_anchor != null:
		# Helmet / cockpit perspective with stabilized horizon + subtle lean carry-through
		global_position = _fp_anchor.global_position
		var bike_basis: Basis = _bike.global_transform.basis
		var target_quat: Quaternion = bike_basis.get_rotation_quaternion()
		var current_quat: Quaternion = global_transform.basis.get_rotation_quaternion()
		var slerp_rate: float = clampf(delta * 18.0 * GameSettings.camera_sensitivity, 0.0, 1.0)
		global_transform.basis = Basis(current_quat.slerp(target_quat, slerp_rate))
		camera.position = Vector3.ZERO
		camera.rotation = Vector3(deg_to_rad(-4.0), 0.0, 0.0)
		camera.fov = lerpf(camera.fov, lerpf(74.0, 86.0, speed_t), clampf(delta * 6.0, 0.0, 1.0))
	else:
		# Third-person chase camera with smooth horizontal follow and subtle lean tilt
		var follow_rate: float = clampf(delta * 14.0, 0.0, 1.0)
		_smooth_pos = _smooth_pos.lerp(_bike.global_position, follow_rate)

		var bike_fwd: Vector3 = -_bike.global_transform.basis.z
		var flat_fwd: Vector3 = Vector3(bike_fwd.x, 0.0, bike_fwd.z)
		if flat_fwd.length_squared() > 0.001:
			var target_yaw: float = atan2(-flat_fwd.x, -flat_fwd.z) + _orbit_yaw_offset
			_smooth_yaw = lerp_angle(_smooth_yaw, target_yaw, clampf(delta * 6.5 * GameSettings.camera_sensitivity, 0.0, 1.0))

		global_position = _smooth_pos
		global_rotation = Vector3(0.0, _smooth_yaw, 0.0)

		var dist: float = GameSettings.camera_distance
		var height: float = lerpf(1.38, 1.62, (dist - 2.4) / 2.8)
		camera.position = Vector3(0.0, height, dist)
		camera.look_at(_smooth_pos + Vector3(0.0, 0.72, 0.0), Vector3.UP)
		# Slight horizon roll for dynamic speed feel
		camera.rotation.z = deg_to_rad(-_bike.lean_angle_deg * 0.14)
		camera.fov = lerpf(camera.fov, lerpf(66.0, 78.0, speed_t), clampf(delta * 5.0, 0.0, 1.0))
