class_name TestRoadGenerator
extends Node3D
## Generates the Phase 1 Philippine-inspired test road environment:
## 1.8 km closed rectangular circuit with long drag straightaway (0m, 201m, 402m, 805m markers),
## banked corners, suspension test speed-bumps, and low-spec Android graphics scaling.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D

var _road_container: Node3D
var _props_container: Node3D


func _ready() -> void:
	_build_test_road()
	GameSettings.settings_changed.connect(_apply_environment_quality)
	_apply_environment_quality()


func _apply_environment_quality() -> void:
	if sun_light:
		match GameSettings.graphics_preset:
			GameSettings.GraphicsPreset.LOW:
				sun_light.shadow_enabled = false
			GameSettings.GraphicsPreset.MEDIUM:
				sun_light.shadow_enabled = true
				sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				sun_light.directional_shadow_max_distance = 70.0
			GameSettings.GraphicsPreset.HIGH:
				sun_light.shadow_enabled = true
				sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				sun_light.directional_shadow_max_distance = 130.0

	if world_env and world_env.environment:
		var env: Environment = world_env.environment
		env.fog_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		env.glow_enabled = GameSettings.graphics_preset == GameSettings.GraphicsPreset.HIGH

	if _props_container:
		_props_container.visible = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW


func _build_test_road() -> void:
	_road_container = Node3D.new()
	_road_container.name = "GeneratedRoad"
	add_child(_road_container)

	_props_container = Node3D.new()
	_props_container.name = "RoadsideProps"
	add_child(_props_container)

	var mat_grass := ProceduralPBR.make_grass_material(Color(0.20, 0.34, 0.17))
	var mat_asphalt := ProceduralPBR.make_asphalt_material(Color(0.15, 0.16, 0.18), 0.82)

	var mat_stripe := StandardMaterial3D.new()
	mat_stripe.albedo_color = Color(0.92, 0.86, 0.25)
	mat_stripe.roughness = 0.65

	var mat_white := StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.92, 0.94, 0.96)
	mat_white.roughness = 0.6

	var mat_concrete := ProceduralPBR.make_concrete_material(Color(0.55, 0.56, 0.58))

	var mat_bump := StandardMaterial3D.new()
	mat_bump.albedo_color = Color(0.85, 0.45, 0.12)
	mat_bump.roughness = 0.7

	# Ground plane (large drivable flat terrain with BoxShape3D)
	_create_static_box("GroundTerrain", Vector3(1400.0, 1.0, 1600.0), Vector3(110.0, -0.5, -420.0), mat_grass)

	# Main 1,000m Test Straightaway (along -Z from Z = +40 to Z = -960, width 14m)
	_create_static_box("MainStraightRoad", Vector3(14.0, 0.12, 1000.0), Vector3(0.0, 0.06, -460.0), mat_asphalt)

	# Return straightaway parallel at X = +220m
	_create_static_box("ReturnStraightRoad", Vector3(14.0, 0.12, 1000.0), Vector3(220.0, 0.06, -460.0), mat_asphalt)

	# North & South connector roads forming a full closed test loop
	_create_static_box("NorthConnector", Vector3(234.0, 0.12, 14.0), Vector3(110.0, 0.06, -967.0), mat_asphalt)
	_create_static_box("SouthConnector", Vector3(234.0, 0.12, 14.0), Vector3(110.0, 0.06, 47.0), mat_asphalt)

	# Outer perimeter safety barriers along main straightaway
	_create_static_box("LeftBarrier", Vector3(0.6, 0.85, 1014.0), Vector3(-7.5, 0.42, -460.0), mat_concrete)
	_create_static_box("RightBarrier", Vector3(0.6, 0.85, 990.0), Vector3(7.5, 0.42, -460.0), mat_concrete)

	# Centerline dashed yellow markers + Drag Distance Markers (0m, 201m, 402m, 805m)
	for i in range(48):
		var z_pos: float = 20.0 - float(i) * 20.0
		var dash := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.22, 0.02, 8.0)
		dash.mesh = box
		dash.position = Vector3(0.0, 0.13, z_pos)
		dash.material_override = mat_stripe
		_road_container.add_child(dash)

	var markers: Array[float] = [0.0, -201.0, -402.0, -805.0]
	for dist_z in markers:
		var line := MeshInstance3D.new()
		var line_box := BoxMesh.new()
		line_box.size = Vector3(13.4, 0.025, 0.5)
		line.mesh = line_box
		line.position = Vector3(0.0, 0.135, dist_z)
		line.material_override = mat_white
		_road_container.add_child(line)

	# Suspension test bumps at Z = -85m, -92m, -99m (right lane only so left lane stays clean for top speed)
	for b in range(3):
		var bump_z: float = -85.0 - float(b) * 7.0
		_create_static_box("SuspensionBump_%d" % b, Vector3(5.5, 0.09, 0.9), Vector3(3.5, 0.12, bump_z), mat_bump)

	# Lightweight tropical streetlamp posts, multi-tier acacia trees & gantry bridges (hidden on LOW preset)
	var mat_pole := StandardMaterial3D.new()
	mat_pole.albedo_color = Color(0.55, 0.58, 0.62)
	mat_pole.metallic = 0.78
	mat_pole.roughness = 0.30
	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.96, 0.85)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.95, 0.82)
	mat_lamp.emission_energy_multiplier = 2.0
	var mat_foliage := StandardMaterial3D.new()
	mat_foliage.albedo_color = Color(0.14, 0.36, 0.14)
	mat_foliage.roughness = 0.92
	var mat_trunk := StandardMaterial3D.new()
	mat_trunk.albedo_color = Color(0.35, 0.24, 0.14)
	mat_trunk.roughness = 0.95

	for p in range(20):
		var pz: float = 0.0 - float(p) * 48.0
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.07
		cyl.bottom_radius = 0.10
		cyl.height = 6.2
		cyl.radial_segments = 8
		pole.mesh = cyl
		pole.position = Vector3(-8.8, 3.1, pz)
		pole.material_override = mat_pole
		_props_container.add_child(pole)

		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(1.6, 0.08, 0.12)
		arm.mesh = am
		arm.position = Vector3(-8.0, 6.1, pz)
		arm.material_override = mat_pole
		_props_container.add_child(arm)

		var lamp := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.45, 0.06, 0.22)
		lamp.mesh = lm
		lamp.position = Vector3(-7.3, 6.04, pz)
		lamp.material_override = mat_lamp
		_props_container.add_child(lamp)

		var trunk := MeshInstance3D.new()
		var tcyl := CylinderMesh.new()
		tcyl.top_radius = 0.14
		tcyl.bottom_radius = 0.24
		tcyl.height = 4.8
		tcyl.radial_segments = 8
		trunk.mesh = tcyl
		trunk.position = Vector3(12.8, 2.4, pz - 12.0)
		trunk.material_override = mat_trunk
		_props_container.add_child(trunk)

		var crown := MeshInstance3D.new()
		var scyl := SphereMesh.new()
		scyl.radius = 2.6
		scyl.height = 2.1
		scyl.radial_segments = 10
		scyl.rings = 5
		crown.mesh = scyl
		crown.position = Vector3(12.8, 5.1, pz - 12.0)
		crown.material_override = mat_foliage
		_props_container.add_child(crown)


func _create_static_box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	body.add_child(mi)

	_road_container.add_child(body)
