class_name RiderRig
extends Node3D
## Articulated 3D motorcycle rider rig that adapts riding posture to
## Scooter, Underbone, Sport GP, or Motocross ergonomics, grips moving handlebars,
## tucks into airflow at high speed, and hangs off/extends knees when leaning.

var _hips_pivot: Node3D
var _torso_pivot: Node3D
var _head_pivot: Node3D
var _thigh_l: Node3D
var _thigh_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _forearm_l: Node3D
var _forearm_r: Node3D

var _base_seat_pos: Vector3 = Vector3(0.0, 0.74, 0.24)
var _base_peg_l: Vector3 = Vector3(-0.21, 0.31, 0.12)
var _base_peg_r: Vector3 = Vector3(0.21, 0.31, 0.12)
var _base_grip_l: Vector3 = Vector3(-0.28, 0.88, -0.34)
var _base_grip_r: Vector3 = Vector3(0.28, 0.88, -0.34)
var _fork_pivot_pos: Vector3 = Vector3(0.0, 0.58, -0.42)

var _style: String = "scooter" # "scooter", "underbone", "sport_gp", "motocross"
var _smooth_tuck: float = 0.0
var _smooth_hang: float = 0.0


func build_rider(
	style: String,
	suit_primary: Color,
	suit_accent: Color,
	seat_pos: Vector3,
	peg_pos: Vector3,
	grip_pos: Vector3,
	fork_pivot_pos: Vector3
) -> void:
	for c in get_children():
		c.queue_free()

	_style = style
	_base_seat_pos = seat_pos
	_base_peg_l = Vector3(-absf(peg_pos.x), peg_pos.y, peg_pos.z)
	_base_peg_r = Vector3(absf(peg_pos.x), peg_pos.y, peg_pos.z)
	_base_grip_l = Vector3(-absf(grip_pos.x), grip_pos.y, grip_pos.z)
	_base_grip_r = Vector3(absf(grip_pos.x), grip_pos.y, grip_pos.z)
	_fork_pivot_pos = fork_pivot_pos

	var mat_suit := _mat(suit_primary.lerp(Color(0.10, 0.11, 0.13), 0.58), 0.10, 0.65)
	var mat_armor := _mat(Color(0.09, 0.09, 0.11), 0.18, 0.48)
	var mat_accent := ProceduralPBR.make_automotive_paint(suit_accent, 0.35, 0.25)
	var mat_helmet := ProceduralPBR.make_automotive_paint(suit_primary, 0.60, 0.14)
	var mat_visor := StandardMaterial3D.new()
	mat_visor.albedo_color = Color(0.05, 0.06, 0.09)
	mat_visor.metallic = 0.88
	mat_visor.roughness = 0.08
	mat_visor.clearcoat_enabled = true
	mat_visor.clearcoat = 1.0

	_hips_pivot = Node3D.new()
	_hips_pivot.name = "RiderHips"
	_hips_pivot.position = _base_seat_pos
	add_child(_hips_pivot)

	# Sculpted Pelvis & Riding Pants Seat
	_add_capsule(_hips_pivot, "Pelvis", 0.115, 0.24, Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_armor)

	# Upper Torso Pivot
	_torso_pivot = Node3D.new()
	_torso_pivot.name = "RiderTorso"
	_torso_pivot.position = Vector3(0.0, 0.10, 0.01)
	_hips_pivot.add_child(_torso_pivot)

	# Sculpted Jacket / Racing Suit Chest & Aero Speed Hump
	var torso_mesh := MeshInstance3D.new()
	torso_mesh.mesh = ProceduralPBR.create_loft_mesh([
		{"z": -0.02, "y": 0.05, "rx": 0.125, "ry": 0.095, "squash_bot": 0.85},
		{"z": -0.03, "y": 0.24, "rx": 0.155, "ry": 0.115, "squash_bot": 0.85},
		{"z": -0.02, "y": 0.42, "rx": 0.175, "ry": 0.115, "squash_bot": 0.85},
		{"z": -0.01, "y": 0.49, "rx": 0.105, "ry": 0.080, "squash_bot": 0.90},
	], 18)
	torso_mesh.rotation.x = deg_to_rad(-10.0)
	torso_mesh.material_override = mat_suit
	_torso_pivot.add_child(torso_mesh)

	# Chest stripe / accent & Sport GP Aero Speed Hump
	var chest_panel := MeshInstance3D.new()
	chest_panel.mesh = ProceduralPBR.create_loft_mesh([
		{"z": -0.10, "y": 0.22, "rx": 0.11, "ry": 0.05, "squash_bot": 0.8},
		{"z": -0.11, "y": 0.39, "rx": 0.13, "ry": 0.04, "squash_bot": 0.8},
	], 14)
	chest_panel.material_override = mat_accent
	_torso_pivot.add_child(chest_panel)

	if _style == "sport_gp" or _style == "underbone":
		var hump := MeshInstance3D.new()
		hump.mesh = ProceduralPBR.create_loft_mesh([
			{"z": 0.08, "y": 0.34, "rx": 0.075, "ry": 0.05, "squash_bot": 0.7},
			{"z": 0.10, "y": 0.45, "rx": 0.065, "ry": 0.06, "squash_bot": 0.7},
			{"z": 0.07, "y": 0.50, "rx": 0.04, "ry": 0.03, "squash_bot": 0.8},
		], 14)
		hump.material_override = mat_accent
		_torso_pivot.add_child(hump)

	# Head & Full-Face Helmet (or MX Helmet + Peak + Goggles)
	_head_pivot = Node3D.new()
	_head_pivot.name = "RiderHead"
	_head_pivot.position = Vector3(0.0, 0.52, -0.03)
	_torso_pivot.add_child(_head_pivot)

	_add_capsule(_head_pivot, "Neck", 0.052, 0.12, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, mat_armor)

	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.125
	sm.height = 0.26
	sm.radial_segments = 20
	sm.rings = 10
	shell.mesh = sm
	shell.position = Vector3(0.0, 0.13, -0.01)
	shell.scale = Vector3(0.92, 1.0, 1.12)
	shell.material_override = mat_helmet
	_head_pivot.add_child(shell)

	# Sculpted Chin Bar
	var chin := MeshInstance3D.new()
	chin.mesh = ProceduralPBR.create_loft_mesh([
		{"z": -0.17, "y": 0.07, "rx": 0.065, "ry": 0.042, "squash_bot": 0.8},
		{"z": -0.07, "y": 0.08, "rx": 0.102, "ry": 0.052, "squash_bot": 0.8},
	], 14)
	chin.material_override = mat_helmet
	_head_pivot.add_child(chin)

	# Tinted Iridescent Visor (or MX Goggles + Peak)
	if _style == "motocross":
		var peak := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.16, 0.016, 0.14)
		peak.mesh = pbm
		peak.position = Vector3(0.0, 0.22, -0.15)
		peak.rotation.x = deg_to_rad(14.0)
		peak.material_override = mat_accent
		_head_pivot.add_child(peak)

		var goggles := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.16, 0.058, 0.06)
		goggles.mesh = gm
		goggles.position = Vector3(0.0, 0.14, -0.13)
		goggles.material_override = mat_visor
		_head_pivot.add_child(goggles)
	else:
		var visor := MeshInstance3D.new()
		var vm := SphereMesh.new()
		vm.radius = 0.118
		vm.height = 0.14
		vm.radial_segments = 16
		vm.rings = 8
		visor.mesh = vm
		visor.position = Vector3(0.0, 0.135, -0.036)
		visor.scale = Vector3(0.93, 0.82, 1.08)
		visor.material_override = mat_visor
		_head_pivot.add_child(visor)

		# Rear Helmet Aero Spoiler
		var spoiler := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.13, 0.03, 0.09)
		spoiler.mesh = spm
		spoiler.position = Vector3(0.0, 0.19, 0.11)
		spoiler.rotation.x = deg_to_rad(18.0)
		spoiler.material_override = mat_accent
		_head_pivot.add_child(spoiler)

	# Articulated Arms (Upper Arm + Forearm + Glove)
	_arm_l = _create_limb_segment("UpperArmL", 0.052, 0.29, mat_suit)
	_arm_l.position = Vector3(-0.185, 0.43, -0.02)
	_torso_pivot.add_child(_arm_l)
	_forearm_l = _create_limb_segment("ForearmL", 0.044, 0.27, mat_armor)
	_arm_l.add_child(_forearm_l)
	_forearm_l.position = Vector3(0.0, -0.27, 0.0)
	_add_capsule(_forearm_l, "GloveL", 0.040, 0.09, Vector3(0.0, -0.26, 0.0), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_armor)

	_arm_r = _create_limb_segment("UpperArmR", 0.052, 0.29, mat_suit)
	_arm_r.position = Vector3(0.185, 0.43, -0.02)
	_torso_pivot.add_child(_arm_r)
	_forearm_r = _create_limb_segment("ForearmR", 0.044, 0.27, mat_armor)
	_arm_r.add_child(_forearm_r)
	_forearm_r.position = Vector3(0.0, -0.27, 0.0)
	_add_capsule(_forearm_r, "GloveR", 0.040, 0.09, Vector3(0.0, -0.26, 0.0), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_armor)

	# Articulated Legs (Thigh + Knee Slider + Shin + Racing Boot)
	_thigh_l = _create_limb_segment("ThighL", 0.068, 0.36, mat_suit)
	_thigh_l.position = Vector3(-0.11, 0.03, -0.02)
	_hips_pivot.add_child(_thigh_l)
	_add_capsule(_thigh_l, "KneeSliderL", 0.058, 0.08, Vector3(-0.02, -0.34, 0.0), Vector3.ZERO, mat_accent)
	_shin_l = _create_limb_segment("ShinL", 0.052, 0.36, mat_armor)
	_shin_l.position = Vector3(0.0, -0.34, 0.0)
	_thigh_l.add_child(_shin_l)
	_add_capsule(_shin_l, "BootL", 0.048, 0.16, Vector3(0.0, -0.34, -0.04), Vector3(deg_to_rad(86.0), 0.0, 0.0), mat_armor)

	_thigh_r = _create_limb_segment("ThighR", 0.068, 0.36, mat_suit)
	_thigh_r.position = Vector3(0.11, 0.03, -0.02)
	_hips_pivot.add_child(_thigh_r)
	_add_capsule(_thigh_r, "KneeSliderR", 0.058, 0.08, Vector3(0.02, -0.34, 0.0), Vector3.ZERO, mat_accent)
	_shin_r = _create_limb_segment("ShinR", 0.052, 0.36, mat_armor)
	_shin_r.position = Vector3(0.0, -0.34, 0.0)
	_thigh_r.add_child(_shin_r)
	_add_capsule(_shin_r, "BootR", 0.048, 0.16, Vector3(0.0, -0.34, -0.04), Vector3(deg_to_rad(86.0), 0.0, 0.0), mat_armor)

	update_pose(0.0, 0.0, 0.0, 0.0, 0.016)


func set_head_visible(vis: bool) -> void:
	if _head_pivot:
		_head_pivot.visible = vis


func update_pose(speed_kmh: float, lean_deg: float, steer_rad: float, weight_shift: float, delta: float) -> void:
	if _hips_pivot == null or _torso_pivot == null:
		return

	var speed_t: float = clampf(speed_kmh / 120.0, 0.0, 1.0)
	var lean_norm: float = clampf(lean_deg / 45.0, -1.0, 1.0)
	_smooth_tuck = lerpf(_smooth_tuck, speed_t, clampf(delta * 6.0, 0.0, 1.0))
	_smooth_hang = lerpf(_smooth_hang, lean_norm, clampf(delta * 9.0, 0.0, 1.0))

	# Ergonomic base tuck angle by motorcycle discipline
	var base_pitch_deg: float = -16.0
	var max_tuck_deg: float = -34.0
	var hang_offset_m: float = 0.04
	if _style == "sport_gp":
		base_pitch_deg = -34.0
		max_tuck_deg = -56.0
		hang_offset_m = 0.12
	elif _style == "underbone":
		base_pitch_deg = -22.0
		max_tuck_deg = -44.0
		hang_offset_m = 0.08
	elif _style == "motocross":
		base_pitch_deg = -20.0
		max_tuck_deg = -30.0
		hang_offset_m = 0.05

	var pitch_deg: float = lerpf(base_pitch_deg, max_tuck_deg, _smooth_tuck) + weight_shift * 16.0
	_hips_pivot.position = _base_seat_pos + Vector3(_smooth_hang * hang_offset_m, 0.0, _smooth_tuck * 0.05)
	_torso_pivot.rotation = Vector3(
		deg_to_rad(pitch_deg),
		-_smooth_hang * 0.14,
		-_smooth_hang * 0.22
	)

	if _head_pivot:
		# Keep rider eyes looking forward/into the corner horizon
		_head_pivot.rotation = Vector3(
			deg_to_rad(-pitch_deg * 0.65),
			_smooth_hang * 0.28,
			_smooth_hang * 0.12
		)

	# Aim legs cleanly onto footpegs / floorboards (+ MotoGP knee-out on corner side)
	var knee_out_l: float = maxf(0.0, -_smooth_hang) * (0.42 if _style == "sport_gp" else 0.18)
	var knee_out_r: float = maxf(0.0, _smooth_hang) * (0.42 if _style == "sport_gp" else 0.18)
	_aim_leg(_thigh_l, _shin_l, _base_peg_l, -0.09 - knee_out_l)
	_aim_leg(_thigh_r, _shin_r, _base_peg_r, 0.09 + knee_out_r)

	# Compute live rotated handlebar grip world-like targets relative to bike root
	var rel_l: Vector3 = _base_grip_l - _fork_pivot_pos
	var rel_r: Vector3 = _base_grip_r - _fork_pivot_pos
	var fork_rot := Basis(Vector3.UP, steer_rad)
	var grip_l_now: Vector3 = _fork_pivot_pos + fork_rot * rel_l
	var grip_r_now: Vector3 = _fork_pivot_pos + fork_rot * rel_r

	_aim_arm(_arm_l, _forearm_l, grip_l_now, -0.08)
	_aim_arm(_arm_r, _forearm_r, grip_r_now, 0.08)


func _aim_arm(upper: Node3D, lower: Node3D, target_local_to_rig: Vector3, elbow_out_x: float) -> void:
	if upper == null or lower == null:
		return
	var shoulder_pos: Vector3 = _hips_pivot.position + _torso_pivot.position + _torso_pivot.basis * upper.position
	var to_hand: Vector3 = target_local_to_rig - shoulder_pos
	var dist: float = clampf(to_hand.length(), 0.16, 0.54)
	var dir_world: Vector3 = to_hand.normalized()
	var dir_torso: Vector3 = (_torso_pivot.basis.inverse() * dir_world).normalized()

	var bend: float = clampf(acos(clampf(dist / 0.56, -1.0, 1.0)), 0.14, 1.15)
	var up_safe: Vector3 = Vector3.FORWARD if absf(dir_torso.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var look := Basis.looking_at(dir_torso, up_safe)
	upper.basis = look * Basis(Vector3.RIGHT, PI * 0.5 - bend * 0.85) * Basis(Vector3.FORWARD, elbow_out_x * 1.2)
	lower.rotation = Vector3(bend * 1.68, 0.0, 0.0)


func _aim_leg(thigh: Node3D, shin: Node3D, target_peg: Vector3, knee_splay_z: float) -> void:
	if thigh == null or shin == null:
		return
	var hip_world: Vector3 = _hips_pivot.position + thigh.position
	var to_peg: Vector3 = target_peg - hip_world
	var dist: float = clampf(to_peg.length(), 0.22, 0.68)
	var dir: Vector3 = to_peg.normalized()
	var bend: float = clampf(acos(clampf(dist / 0.72, -1.0, 1.0)), 0.28, 1.28)
	var up_safe: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var look := Basis.looking_at(dir, up_safe)
	thigh.basis = look * Basis(Vector3.RIGHT, PI * 0.5 + bend * 0.90) * Basis(Vector3.FORWARD, knee_splay_z)
	shin.rotation = Vector3(-bend * 1.76, 0.0, 0.0)


func _create_limb_segment(node_name: String, radius: float, length: float, mat: Material) -> Node3D:
	var piv := Node3D.new()
	piv.name = node_name
	_add_capsule(piv, node_name + "_Mesh", radius, length, Vector3(0.0, -length * 0.5, 0.0), Vector3.ZERO, mat)
	return piv


func _add_capsule(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = maxf(height, radius * 2.0 + 0.01)
	cap.radial_segments = 12
	cap.rings = 4
	mi.mesh = cap
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)


func _mat(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	return m
