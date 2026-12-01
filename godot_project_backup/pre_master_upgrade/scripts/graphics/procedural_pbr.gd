class_name ProceduralPBR
extends RefCounted
## Shared procedural PBR texture & sculpted 3D mesh generator for MOTO LIFE.
## Caches FastNoiseLite normal/roughness maps once for zero-stutter Android performance,
## and builds smooth lofted fairings, fuel tanks, curved exhaust pipes, and triplanar terrain materials.

static var _cache: Dictionary = {}


static func _get_noise_normal(key: String, freq: float, depth: float, size_px: int = 128) -> NoiseTexture2D:
	var full_key: String = "nrm_%s" % key
	if _cache.has(full_key):
		return _cache[full_key] as NoiseTexture2D

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = freq
	noise.fractal_octaves = 3

	var tex := NoiseTexture2D.new()
	tex.width = size_px
	tex.height = size_px
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = depth
	tex.noise = noise
	_cache[full_key] = tex
	return tex


static func _get_noise_gray(key: String, freq: float, size_px: int = 128) -> NoiseTexture2D:
	var full_key: String = "gry_%s" % key
	if _cache.has(full_key):
		return _cache[full_key] as NoiseTexture2D

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR if key == "asphalt" else FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = freq
	noise.fractal_octaves = 3

	var tex := NoiseTexture2D.new()
	tex.width = size_px
	tex.height = size_px
	tex.seamless = true
	tex.noise = noise
	_cache[full_key] = tex
	return tex


static func make_automotive_paint(col: Color, metallic_flake: float = 0.55, rough: float = 0.18) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic_flake
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 0.90
	m.clearcoat_roughness = 0.12
	m.rim_enabled = true
	m.rim = 0.16
	m.rim_tint = 0.35
	return m


static func make_carbon_material() -> StandardMaterial3D:
	if _cache.has("mat_carbon"):
		return _cache["mat_carbon"] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.14, 0.15, 0.17)
	m.metallic = 0.25
	m.roughness = 0.28
	m.clearcoat_enabled = true
	m.clearcoat = 0.65
	m.clearcoat_roughness = 0.20
	m.normal_enabled = true
	m.normal_texture = _get_noise_normal("carbon", 0.35, 1.8, 64)
	m.uv1_scale = Vector3(6.0, 6.0, 6.0)
	_cache["mat_carbon"] = m
	return m


static func make_asphalt_material(tint: Color = Color(0.16, 0.17, 0.19), rough: float = 0.84) -> StandardMaterial3D:
	var key: String = "asph_%s_%.2f" % [tint.to_html(false), rough]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.roughness_texture = _get_noise_gray("asphalt", 0.22, 128)
	m.normal_enabled = true
	m.normal_scale = 0.85
	m.normal_texture = _get_noise_normal("asphalt", 0.24, 3.2, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_cache[key] = m
	return m


static func make_dirt_material(tint: Color = Color(0.45, 0.29, 0.18), is_mud: bool = false) -> StandardMaterial3D:
	var key: String = "dirt_%s_%s" % [tint.to_html(false), str(is_mud)]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = 0.06 if is_mud else 0.0
	m.roughness = 0.24 if is_mud else 0.92
	if is_mud:
		m.clearcoat_enabled = true
		m.clearcoat = 0.55
		m.clearcoat_roughness = 0.18
	m.normal_enabled = true
	m.normal_scale = 0.6 if is_mud else 1.15
	m.normal_texture = _get_noise_normal("dirt", 0.14, 4.5, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.28, 0.28, 0.28)
	_cache[key] = m
	return m


static func make_grass_material(tint: Color = Color(0.20, 0.34, 0.16)) -> StandardMaterial3D:
	var key: String = "grass_%s" % tint.to_html(false)
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.95
	m.normal_enabled = true
	m.normal_scale = 0.7
	m.normal_texture = _get_noise_normal("grass", 0.16, 2.8, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.22, 0.22, 0.22)
	_cache[key] = m
	return m


static func make_concrete_material(tint: Color = Color(0.44, 0.46, 0.49)) -> StandardMaterial3D:
	var key: String = "conc_%s" % tint.to_html(false)
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.86
	m.normal_enabled = true
	m.normal_scale = 0.55
	m.normal_texture = _get_noise_normal("concrete", 0.18, 2.4, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_cache[key] = m
	return m


static func make_tire_material(is_knobby: bool = false) -> StandardMaterial3D:
	var key: String = "tire_%s" % str(is_knobby)
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.08, 0.09) if not is_knobby else Color(0.11, 0.10, 0.09)
	m.roughness = 0.78 if not is_knobby else 0.88
	m.normal_enabled = true
	m.normal_scale = 0.65 if not is_knobby else 1.25
	m.normal_texture = _get_noise_normal("tire_grain", 0.42, 2.2, 128)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(4.0, 4.0, 4.0)
	_cache[key] = m
	return m


## Builds a smooth lofted 3D body mesh along Z.
## Each station dictionary: { "z": float, "y": float, "rx": float, "ry": float, "squash_bot": float }
static func create_loft_mesh(stations: Array[Dictionary], ring_segments: int = 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings: Array[Array] = []
	var centers: Array[Vector3] = []

	for s in stations:
		var z: float = float(s.get("z", 0.0))
		var yc: float = float(s.get("y", 0.0))
		var rx: float = maxf(0.004, float(s.get("rx", 0.1)))
		var ry: float = maxf(0.004, float(s.get("ry", 0.1)))
		var squash_bot: float = float(s.get("squash_bot", 1.0))

		centers.append(Vector3(0.0, yc, z))
		var ring: Array[Vector3] = []
		for k in range(ring_segments):
			var ang: float = float(k) * TAU / float(ring_segments)
			var vx: float = cos(ang) * rx
			var sin_a: float = sin(ang)
			var vy: float = yc + sin_a * ry * (squash_bot if sin_a < 0.0 else 1.0)
			ring.append(Vector3(vx, vy, z))
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(ring_segments):
			var kn: int = (k + 1) % ring_segments
			var p00: Vector3 = r0[k]
			var p01: Vector3 = r0[kn]
			var p10: Vector3 = r1[k]
			var p11: Vector3 = r1[kn]

			st.set_uv(Vector2(float(k) / float(ring_segments), float(i) / float(rings.size())))
			st.add_vertex(p00)
			st.add_vertex(p01)
			st.add_vertex(p10)

			st.add_vertex(p01)
			st.add_vertex(p11)
			st.add_vertex(p10)

	# Front cap (-Z)
	var front_c: Vector3 = centers[0]
	var front_r: Array = rings[0]
	for k in range(ring_segments):
		var kn: int = (k + 1) % ring_segments
		st.add_vertex(front_c)
		st.add_vertex(front_r[kn])
		st.add_vertex(front_r[k])

	# Rear cap (+Z)
	var rear_c: Vector3 = centers[centers.size() - 1]
	var rear_r: Array = rings[rings.size() - 1]
	for k in range(ring_segments):
		var kn: int = (k + 1) % ring_segments
		st.add_vertex(rear_c)
		st.add_vertex(rear_r[k])
		st.add_vertex(rear_r[kn])

	st.generate_normals()
	return st.commit()


## Sweeps a smooth tubular pipe (e.g. curved exhaust headers, frame tubes) along 3D polyline points.
static func create_tube_mesh(points: Array[Vector3], radius_start: float, radius_end: float, radial_segs: int = 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if points.size() < 2:
		return st.commit()

	var rings: Array[Array] = []
	var n: int = points.size()
	for i in range(n):
		var t: float = float(i) / float(max(1, n - 1))
		var r: float = lerpf(radius_start, radius_end, t)
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == n - 1:
			tangent = (points[i] - points[i - 1]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.FORWARD

		var up_ref: Vector3 = Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var binormal: Vector3 = up_ref.cross(tangent).normalized()
		var normal: Vector3 = tangent.cross(binormal).normalized()

		var ring: Array[Vector3] = []
		for k in range(radial_segs):
			var ang: float = float(k) * TAU / float(radial_segs)
			var offset: Vector3 = (binormal * cos(ang) + normal * sin(ang)) * r
			ring.append(points[i] + offset)
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(radial_segs):
			var kn: int = (k + 1) % radial_segs
			st.add_vertex(r0[k])
			st.add_vertex(r0[kn])
			st.add_vertex(r1[k])
			st.add_vertex(r0[kn])
			st.add_vertex(r1[kn])
			st.add_vertex(r1[k])

	st.generate_normals()
	return st.commit()
