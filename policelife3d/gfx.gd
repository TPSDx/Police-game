extends RefCounted
# Графика Police Life: City Patrol.
# Всё создаётся кодом (процедурные текстуры и меши, слитые в малое число draw-call'ов для Android).
# Готовые модели .glb положить в res://assets/ пока нельзя подключить автоматически — см. README.

static var _c = {}
const R = [-75, -25, 25, 75]

# ---------- слитый меш с цветом вершин ----------
class M:
	var st = SurfaceTool.new()
	var cnt = 0
	var bx = BoxMesh.new()
	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	func put(m: Mesh, xf: Transform3D, col: Color) -> void:
		var a = m.surface_get_arrays(0)
		var vs = a[Mesh.ARRAY_VERTEX]
		var ns = a[Mesh.ARRAY_NORMAL]
		var ix = a[Mesh.ARRAY_INDEX]
		if ix == null or ix.size() == 0:
			ix = PackedInt32Array(range(vs.size()))
		var nb = xf.basis.inverse().transposed()
		for i in ix:
			st.set_color(col)
			st.set_normal((nb * ns[i]).normalized())
			st.add_vertex(xf * vs[i])
		cnt += ix.size()
	func box(pos: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
		put(bx, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos), col)
	func cyl(pos: Vector3, rt: float, rb: float, h: float, col: Color, seg := 8, scl := Vector3.ONE, rot := Vector3.ZERO) -> void:
		var c = CylinderMesh.new()
		c.top_radius = rt
		c.bottom_radius = rb
		c.height = h
		c.radial_segments = seg
		c.rings = 1
		put(c, Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos), col)
	func sph(pos: Vector3, dia: Vector3, col: Color, seg := 10) -> void:
		var s = SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = seg
		s.rings = seg / 2
		put(s, Transform3D(Basis.from_scale(dia), pos), col)
	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n = (b - a).cross(c - a).normalized()
		for v in [a, b, c]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)
		cnt += 3
	# выпуклый многоугольник (z,y), выдавленный по оси X на ±hw
	func prism(poly: Array, hw: float, col: Color) -> void:
		var k = poly.size()
		for i in range(1, k - 1):
			tri(Vector3(hw, poly[0].y, poly[0].x), Vector3(hw, poly[i].y, poly[i].x), Vector3(hw, poly[i + 1].y, poly[i + 1].x), col)
			tri(Vector3(-hw, poly[0].y, poly[0].x), Vector3(-hw, poly[i + 1].y, poly[i + 1].x), Vector3(-hw, poly[i].y, poly[i].x), col)
		for i in k:
			var j = (i + 1) % k
			var a = Vector3(-hw, poly[i].y, poly[i].x)
			var b = Vector3(hw, poly[i].y, poly[i].x)
			var c = Vector3(hw, poly[j].y, poly[j].x)
			var d = Vector3(-hw, poly[j].y, poly[j].x)
			tri(a, b, c, col)
			tri(a, c, d, col)
	func mesh() -> ArrayMesh:
		return st.commit()

static func mi(m: M, material: Material, shadow := true) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = m.mesh()
	n.material_override = material
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func vmat(rough := 0.7, metal := 0.0, dbl := false, unshaded := false) -> StandardMaterial3D:
	var k = "v%s%s%s%s" % [rough, metal, dbl, unshaded]
	if _c.has(k):
		return _c[k]
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	if dbl:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_c[k] = m
	return m

static func cmat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var k = "c%s%s%s" % [c.to_html(), rough, metal]
	if _c.has(k):
		return _c[k]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_c[k] = m
	return m

static func tmat(t: Texture2D, s: float, rough := 0.85) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = t
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(s, s, s)
	m.roughness = rough
	return m

static func lab(root: Node, text: String, pos: Vector3, ry: float, px: float, col := Color.WHITE, fs := 64) -> Label3D:
	var l = Label3D.new()
	l.text = text
	l.font_size = fs
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 10
	l.position = pos
	l.rotation_degrees = Vector3(0, ry, 0)
	root.add_child(l)
	return l

static func slab(root: Node, pos: Vector3, size: Vector3, material: Material, is_solid: bool) -> Node3D:
	var n: Node3D = StaticBody3D.new() if is_solid else Node3D.new()
	if is_solid:
		var cs = CollisionShape3D.new()
		var sh = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		n.add_child(cs)
	var m = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = material
	n.add_child(m)
	n.position = pos
	root.add_child(n)
	return n

static func solid(root: Node, pos: Vector3, size: Vector3) -> void:
	var b = StaticBody3D.new()
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = pos
	root.add_child(b)

static func vr(n: Node, d: float) -> void:
	if n is GeometryInstance3D:
		n.visibility_range_end = d
	for c in n.get_children():
		vr(c, d)

# ---------- текстуры ----------
static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func tex_asphalt() -> ImageTexture:
	if _c.has("t_asp"):
		return _c["t_asp"]
	var n = FastNoiseLite.new()
	n.frequency = 0.15
	var img = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var v = 0.2 + 0.05 * n.get_noise_2d(x, y) + float(((x * 73856093) ^ (y * 19349663)) % 100) / 100.0 * 0.03
			img.set_pixel(x, y, Color(v, v, v * 1.06))
	_c["t_asp"] = _tex(img)
	return _c["t_asp"]

static func tex_grass() -> ImageTexture:
	if _c.has("t_gr"):
		return _c["t_gr"]
	var n = FastNoiseLite.new()
	n.frequency = 0.2
	var img = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var v = n.get_noise_2d(x, y) * 0.5 + 0.5
			img.set_pixel(x, y, Color(0.14 + v * 0.08, 0.3 + v * 0.14, 0.12 + v * 0.05))
	_c["t_gr"] = _tex(img)
	return _c["t_gr"]

static func tex_sidewalk() -> ImageTexture:
	if _c.has("t_sw"):
		return _c["t_sw"]
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.56, 0.57, 0.6))
	img.fill_rect(Rect2i(0, 0, 64, 2), Color(0.4, 0.41, 0.44))
	img.fill_rect(Rect2i(0, 0, 2, 64), Color(0.4, 0.41, 0.44))
	img.fill_rect(Rect2i(0, 32, 64, 2), Color(0.4, 0.41, 0.44))
	img.fill_rect(Rect2i(32, 0, 2, 64), Color(0.4, 0.41, 0.44))
	_c["t_sw"] = _tex(img)
	return _c["t_sw"]

static func tex_floor() -> ImageTexture:
	if _c.has("t_fl"):
		return _c["t_fl"]
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.78, 0.8, 0.84))
	img.fill_rect(Rect2i(0, 0, 32, 32), Color(0.3, 0.36, 0.5))
	img.fill_rect(Rect2i(32, 32, 32, 32), Color(0.3, 0.36, 0.5))
	_c["t_fl"] = _tex(img)
	return _c["t_fl"]

static func tex_facade(kind: int) -> Array:
	var key = "f%d" % kind
	if _c.has(key):
		return _c[key]
	var S = 512
	var cell = 128
	var wall = [Color(0.58, 0.3, 0.24), Color(0.8, 0.74, 0.62), Color(0.28, 0.33, 0.4), Color(0.86, 0.8, 0.55)][kind]
	var frame = [Color(0.9, 0.9, 0.88), Color(0.55, 0.5, 0.45), Color(0.12, 0.14, 0.17), Color(0.95, 0.95, 0.92)][kind]
	var glass = [Color(0.12, 0.18, 0.26), Color(0.14, 0.2, 0.28), Color(0.25, 0.4, 0.55), Color(0.13, 0.18, 0.25)][kind]
	var a = Image.create(S, S, false, Image.FORMAT_RGBA8)
	a.fill(wall)
	var e = Image.create(S, S, false, Image.FORMAT_RGBA8)
	e.fill(Color(0, 0, 0))
	var r = RandomNumberGenerator.new()
	r.seed = 100 + kind
	if kind == 0:
		for y in range(0, S, 8):
			a.fill_rect(Rect2i(0, y, S, 1), wall.darkened(0.2))
	for cy in 4:
		for cx in 4:
			var ox = cx * cell
			var oy = cy * cell
			var ww = 88 if kind != 2 else 118
			var wh = 84 if kind != 2 else 90
			var wx = ox + (20 if kind != 2 else 5)
			var wy = oy + 22
			a.fill_rect(Rect2i(ox, oy + cell - 6, cell, 6), wall.darkened(0.25))
			a.fill_rect(Rect2i(wx - 5, wy - 5, ww + 10, wh + 10), frame)
			var lit = r.randf() < (0.4 if kind == 2 else 0.33)
			a.fill_rect(Rect2i(wx, wy, ww, wh), Color(0.95, 0.8, 0.5) if lit else glass)
			if lit:
				e.fill_rect(Rect2i(wx, wy, ww, wh), Color(0.9, 0.65, 0.3))
			else:
				a.fill_rect(Rect2i(wx, wy, ww, wh / 3), glass.lightened(0.18))
			a.fill_rect(Rect2i(wx + ww / 2 - 1, wy, 3, wh), frame)
			a.fill_rect(Rect2i(wx - 8, wy + wh + 5, ww + 16, 5), frame.lightened(0.15))
	_c[key] = [_tex(a), _tex(e)]
	return _c[key]

static func facade_mat(kind: int) -> StandardMaterial3D:
	var key = "fm%d" % kind
	if _c.has(key):
		return _c[key]
	var t = tex_facade(kind)
	var m = tmat(t[0], 1.0 / 16.0, 0.75)
	m.emission_enabled = true
	m.emission_texture = t[1]
	m.emission_energy_multiplier = 1.5
	_c[key] = m
	return m

# ---------- небо и свет ----------
static func setup_environment(root: Node3D) -> Dictionary:
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16, 0.3, 0.56)
	sm.sky_horizon_color = Color(0.96, 0.62, 0.42)
	sm.ground_horizon_color = Color(0.9, 0.6, 0.45)
	sm.ground_bottom_color = Color(0.2, 0.2, 0.26)
	sm.sky_curve = 0.18
	sm.sun_angle_max = 25.0
	sm.sun_curve = 0.2
	sky.sky_material = sm
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.86, 0.66, 0.52)
	e.fog_density = 0.004
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_hdr_threshold = 1.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.06
	var we = WorldEnvironment.new()
	we.environment = e
	root.add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -58, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 85.0
	root.add_child(sun)
	var fnl = FastNoiseLite.new()
	fnl.frequency = 0.012
	fnl.fractal_octaves = 4
	var nt = ImageTexture.create_from_image(fnl.get_seamless_image(256, 256))
	var sh = Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D noise : filter_linear, repeat_enable;
void fragment() {
	vec2 uv = UV * 3.0 + vec2(TIME * 0.004, TIME * 0.002);
	float n = texture(noise, uv).r * 0.65 + texture(noise, uv * 2.3 + 0.3).r * 0.35;
	float a = smoothstep(0.5, 0.78, n);
	float edge = distance(UV, vec2(0.5)) * 2.0;
	a *= 1.0 - smoothstep(0.5, 1.0, edge);
	ALBEDO = mix(vec3(0.95, 0.62, 0.5), vec3(1.0, 0.93, 0.85), n);
	ALPHA = a * 0.85;
}"""
	var cm = ShaderMaterial.new()
	cm.shader = sh
	cm.set_shader_parameter("noise", nt)
	var cl = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(1800, 1800)
	cl.mesh = pm
	cl.material_override = cm
	cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cl.position = Vector3(0, 230, 0)
	root.add_child(cl)
	return {"clouds": cl, "sun": sun}

# ---------- город ----------
static func bcen(i: int) -> Vector3:
	return Vector3((i % 3 - 1) * 50, 0, (i / 3 - 1) * 50)

static func build_city(root: Node3D) -> void:
	var rg = RandomNumberGenerator.new()
	rg.seed = 42
	slab(root, Vector3(0, 0, 0), Vector3(420, 0.1, 420), tmat(tex_grass(), 0.25, 0.95), true)
	var am = tmat(tex_asphalt(), 0.2, 0.9)
	for k in R:
		slab(root, Vector3(k, 0.005, 0), Vector3(14, 0.1, 230), am, false)
		slab(root, Vector3(0, 0.0, k), Vector3(230, 0.1, 14), am, false)
	var d = M.new()
	var gl = M.new()
	var swm = tmat(tex_sidewalk(), 0.5, 0.8)
	var trees = []
	var names = ["КАФЕ", "АПТЕКА", "ТЕХНО", "ПЕКАРНЯ", "БАНК", "ОТЕЛЬ", "КИНО", "МАРКЕТ"]
	var awn = [Color(0.8, 0.2, 0.2), Color(0.2, 0.45, 0.75), Color(0.2, 0.6, 0.4), Color(0.85, 0.65, 0.15)]
	for i in 9:
		var c = bcen(i)
		if i == 2:
			slab(root, c + Vector3(0, 0.06, 0), Vector3(36, 0.12, 36), tmat(tex_grass(), 0.25, 0.95), true)
			slab(root, c + Vector3(0, 0.065, 0), Vector3(3, 0.12, 36), swm, false)
			slab(root, c + Vector3(0, 0.067, 0), Vector3(36, 0.12, 3), swm, false)
			var pond = CylinderMesh.new()
			pond.top_radius = 5.0
			pond.bottom_radius = 5.0
			pond.height = 0.14
			var pm = MeshInstance3D.new()
			pm.mesh = pond
			pm.material_override = cmat(Color(0.12, 0.35, 0.55), 0.05, 0.6)
			pm.position = c + Vector3(0, 0.07, 0)
			root.add_child(pm)
			for t in 16:
				var p = c + Vector3(rg.randf_range(-15, 15), 0.12, rg.randf_range(-15, 15))
				if absf(p.x - c.x) > 2.5 and absf(p.z - c.z) > 2.5 and p.distance_to(c) > 7.0:
					trees.append(p)
		else:
			slab(root, c + Vector3(0, 0.06, 0), Vector3(36, 0.12, 36), swm, true)
		if i != 2 and i != 7:
			add_building(root, c, rg, d, gl, names, awn)
		var tp = [Vector3(17, 0.12, -9), Vector3(-17, 0.12, 9), Vector3(9, 0.12, 17), Vector3(-9, 0.12, -17)]
		if i != 2:
			for p in tp:
				trees.append(c + p)
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				var lp = c + Vector3(sx * 16.8, 0, sz * 16.8)
				d.cyl(lp + Vector3(0, 3.1, 0), 0.06, 0.09, 6.0, Color(0.15, 0.16, 0.18), 6)
				var arm = Vector3(sx * 0.7, 0, 0)
				d.box(lp + Vector3(arm.x * 1.0, 6.0, 0), Vector3(1.4, 0.08, 0.08), Color(0.15, 0.16, 0.18))
				gl.box(lp + Vector3(arm.x * 2.0, 5.92, 0), Vector3(0.6, 0.1, 0.32), Color(1.0, 0.86, 0.55))
		if i != 7:
			var bz = rg.randf_range(-8, 8)
			d.box(c + Vector3(16.9, 0.55, bz), Vector3(0.5, 0.08, 1.6), Color(0.45, 0.3, 0.18))
			d.box(c + Vector3(17.15, 0.85, bz), Vector3(0.08, 0.5, 1.6), Color(0.45, 0.3, 0.18))
			d.cyl(c + Vector3(16.8, 0.5, bz + 3.0), 0.25, 0.25, 0.9, Color(0.18, 0.3, 0.2), 8)
			d.cyl(c + Vector3(16.6, 0.4, bz - 3.0), 0.1, 0.12, 0.7, Color(0.8, 0.1, 0.1), 8)
	# светофоры на перекрёстках
	for a in R:
		for b in R:
			var p = Vector3(a + 7.8, 0, b - 7.8)
			d.cyl(p + Vector3(0, 2.6, 0), 0.07, 0.07, 5.2, Color(0.15, 0.16, 0.18), 6)
			d.box(p + Vector3(-0.8, 5.0, 0), Vector3(1.6, 0.08, 0.08), Color(0.15, 0.16, 0.18))
			d.box(p + Vector3(-1.6, 4.7, 0), Vector3(0.3, 0.9, 0.25), Color(0.08, 0.08, 0.1))
			gl.sph(p + Vector3(-1.6, 5.0, 0.14), Vector3(0.2, 0.2, 0.2), Color(0.35, 0.05, 0.05))
			gl.sph(p + Vector3(-1.6, 4.7, 0.14), Vector3(0.2, 0.2, 0.2), Color(0.4, 0.32, 0.05))
			gl.sph(p + Vector3(-1.6, 4.4, 0.14), Vector3(0.2, 0.2, 0.2), Color(0.2, 1.0, 0.35))
	# остановка у центра
	var bs = bcen(4) + Vector3(-17.5, 0, 0)
	d.box(bs + Vector3(0, 2.4, 0), Vector3(1.6, 0.12, 3.6), Color(0.2, 0.25, 0.35))
	d.box(bs + Vector3(0.7, 1.2, 0), Vector3(0.06, 2.4, 3.6), Color(0.45, 0.65, 0.8))
	d.box(bs + Vector3(0, 0.5, 0), Vector3(0.5, 0.08, 2.6), Color(0.45, 0.3, 0.18))
	gl.box(bs + Vector3(-0.7, 1.4, 0), Vector3(0.06, 1.6, 1.8), Color(0.8, 0.9, 1.0))
	root.add_child(mi(d, vmat(0.7, 0.05)))
	root.add_child(mi(gl, vmat(1.0, 0.0, false, true), false))
	build_trees(root, trees)
	build_markings(root)

static func build_trees(root: Node3D, spots: Array) -> void:
	var r = RandomNumberGenerator.new()
	r.seed = 3
	var tm = CylinderMesh.new()
	tm.top_radius = 0.12
	tm.bottom_radius = 0.2
	tm.height = 3.0
	tm.radial_segments = 6
	tm.rings = 1
	var cm = SphereMesh.new()
	cm.radius = 0.5
	cm.height = 1.0
	cm.radial_segments = 8
	cm.rings = 4
	var mt = MultiMesh.new()
	mt.transform_format = MultiMesh.TRANSFORM_3D
	mt.mesh = tm
	mt.instance_count = spots.size()
	var mc = MultiMesh.new()
	mc.transform_format = MultiMesh.TRANSFORM_3D
	mc.use_colors = true
	mc.mesh = cm
	mc.instance_count = spots.size() * 3
	var body = StaticBody3D.new()
	for i in spots.size():
		var p = spots[i]
		var hg = r.randf_range(0.9, 1.3)
		mt.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, hg, 1)), p + Vector3(0, 1.5 * hg, 0)))
		for k in 3:
			var s = r.randf_range(2.6, 3.6) * hg
			mc.set_instance_transform(i * 3 + k, Transform3D(Basis.from_scale(Vector3(s, s * 0.85, s)), p + Vector3(r.randf_range(-0.8, 0.8), 3.4 * hg + k * 0.5, r.randf_range(-0.8, 0.8))))
			mc.set_instance_color(i * 3 + k, Color(0.14 + r.randf() * 0.1, 0.4 + r.randf() * 0.2, 0.15 + r.randf() * 0.1))
		var cs = CollisionShape3D.new()
		var sh = CylinderShape3D.new()
		sh.radius = 0.3
		sh.height = 3.0
		cs.shape = sh
		cs.position = p + Vector3(0, 1.5, 0)
		body.add_child(cs)
	root.add_child(body)
	var a = MultiMeshInstance3D.new()
	a.multimesh = mt
	a.material_override = cmat(Color(0.32, 0.22, 0.14), 0.95)
	root.add_child(a)
	var b = MultiMeshInstance3D.new()
	b.multimesh = mc
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	b.material_override = m
	root.add_child(b)

static func build_markings(root: Node3D) -> void:
	var xs = []
	var cols = []
	for k in R:
		for p in range(-110, 111, 5):
			var ok = true
			for q in R:
				if absf(p - q) < 9.5:
					ok = false
			if ok:
				xs.append(Transform3D(Basis(), Vector3(k, 0.07, p)))
				xs.append(Transform3D(Basis.from_euler(Vector3(0, PI / 2, 0)), Vector3(p, 0.071, k)))
	for a in R:
		for b in R:
			for s in 8:
				var o = -5.6 + s * 1.6
				xs.append(Transform3D(Basis(), Vector3(a + o, 0.072, b - 9.0)))
				xs.append(Transform3D(Basis(), Vector3(a + o, 0.072, b + 9.0)))
				xs.append(Transform3D(Basis.from_euler(Vector3(0, PI / 2, 0)), Vector3(a - 9.0, 0.073, b + o)))
				xs.append(Transform3D(Basis.from_euler(Vector3(0, PI / 2, 0)), Vector3(a + 9.0, 0.073, b + o)))
	var bm = BoxMesh.new()
	bm.size = Vector3(0.22, 0.02, 2.2)
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = cmat(Color(0.9, 0.88, 0.8), 0.8)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)

static func add_building(root: Node3D, c: Vector3, r: RandomNumberGenerator, d: M, gl: M, names: Array, awn: Array) -> void:
	var kind = r.randi() % 4
	var w = 4.0 * (4 + r.randi() % 3)
	var dp = 4.0 * (4 + r.randi() % 3)
	var h = 4.0 * (3 + r.randi() % 5)
	var px = snappedf(c.x - w / 2.0, 4.0) + w / 2.0
	var pz = snappedf(c.z - dp / 2.0, 4.0) + dp / 2.0
	slab(root, Vector3(px, h / 2.0, pz), Vector3(w, h, dp), facade_mat(kind), true)
	d.box(Vector3(px, h + 0.15, pz), Vector3(w + 0.2, 0.3, dp + 0.2), Color(0.22, 0.22, 0.24))
	d.box(Vector3(px, h - 0.2, pz), Vector3(w + 0.5, 0.4, dp + 0.5), Color(0.75, 0.73, 0.68))
	for s in [-1, 1]:
		d.box(Vector3(px, h + 0.6, pz + s * (dp / 2.0 - 0.05)), Vector3(w + 0.2, 0.6, 0.25), Color(0.4, 0.4, 0.42))
		d.box(Vector3(px + s * (w / 2.0 - 0.05), h + 0.6, pz), Vector3(0.25, 0.6, dp), Color(0.4, 0.4, 0.42))
	for k in 2 + r.randi() % 2:
		d.box(Vector3(px + r.randf_range(-w / 2.0 + 3, w / 2.0 - 3), h + 0.9, pz + r.randf_range(-dp / 2.0 + 3, dp / 2.0 - 3)), Vector3(2.2, 1.0, 1.6), Color(0.6, 0.62, 0.65))
	if r.randf() < 0.5:
		var tp = Vector3(px + w / 2.0 - 3.5, h + 0.3, pz - dp / 2.0 + 3.5)
		for lx in [-0.8, 0.8]:
			for lz in [-0.8, 0.8]:
				d.cyl(tp + Vector3(lx, 0.8, lz), 0.05, 0.05, 1.6, Color(0.2, 0.2, 0.22), 5)
		d.cyl(tp + Vector3(0, 2.4, 0), 1.2, 1.2, 2.2, Color(0.45, 0.3, 0.2), 12)
		d.cyl(tp + Vector3(0, 3.8, 0), 0.0, 1.3, 0.7, Color(0.3, 0.22, 0.18), 12)
	d.cyl(Vector3(px - w / 2.0 + 2.0, h + 3.0, pz + dp / 2.0 - 2.0), 0.04, 0.06, 5.0, Color(0.2, 0.2, 0.22), 5)
	gl.sph(Vector3(px - w / 2.0 + 2.0, h + 5.5, pz + dp / 2.0 - 2.0), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.2, 0.2))
	if h >= 20.0:
		slab(root, Vector3(px, h + 2.3, pz), Vector3(w * 0.62, 4.0, dp * 0.62), facade_mat(kind), false)
		d.box(Vector3(px, h + 4.45, pz), Vector3(w * 0.62 + 0.3, 0.3, dp * 0.62 + 0.3), Color(0.22, 0.22, 0.24))
	for s in [-1, 1]:
		var zz = pz + s * (dp / 2.0 + 0.07)
		var glow = [Color(1.0, 0.82, 0.5), Color(0.75, 0.9, 1.0), Color(1.0, 0.7, 0.45)][r.randi() % 3]
		gl.box(Vector3(px, 1.7, zz), Vector3(w * 0.86, 2.6, 0.1), glow * 0.85)
		for q in int(w * 0.86 / 3.0):
			d.box(Vector3(px - w * 0.43 + 1.5 + q * 3.0, 1.7, zz + s * 0.02), Vector3(0.12, 2.6, 0.12), Color(0.12, 0.12, 0.14))
		d.box(Vector3(px + w * 0.3, 1.2, zz + s * 0.05), Vector3(1.6, 2.4, 0.14), Color(0.3, 0.18, 0.1))
		d.box(Vector3(px, 3.55, zz + s * 0.7), Vector3(w * 0.86, 0.1, 1.5), awn[r.randi() % awn.size()], Vector3(0.22 * s, 0, 0))
		lab(root, names[r.randi() % names.size()], Vector3(px, 4.4, zz + s * 0.03), 0.0 if s > 0 else 180.0, 0.016, Color(1, 1, 1), 72)
	for s in [-1, 1]:
		var xx = px + s * (w / 2.0 + 0.07)
		gl.box(Vector3(xx, 1.7, pz), Vector3(0.1, 2.6, dp * 0.86), Color(0.8, 0.9, 1.0) * 0.7)

# ---------- участок ----------
static func build_station(root: Node3D) -> void:
	var wm = cmat(Color(0.86, 0.9, 0.95), 0.9)
	var d = M.new()
	var gl = M.new()
	var blue = Color(0.15, 0.35, 0.7)
	slab(root, Vector3(0, 0.1, 50), Vector3(26, 0.05, 26), tmat(tex_floor(), 0.5, 0.35), false)
	slab(root, Vector3(-7.5, 2.25, 37), Vector3(11, 4.5, 0.4), wm, true)
	slab(root, Vector3(7.5, 2.25, 37), Vector3(11, 4.5, 0.4), wm, true)
	slab(root, Vector3(0, 3.9, 37), Vector3(4, 1.2, 0.4), wm, true)
	slab(root, Vector3(0, 2.25, 63), Vector3(26.4, 4.5, 0.4), wm, true)
	slab(root, Vector3(13, 2.25, 50), Vector3(0.4, 4.5, 26.4), wm, true)
	slab(root, Vector3(-13, 2.25, 50), Vector3(0.4, 4.5, 26.4), wm, true)
	slab(root, Vector3(0, 4.7, 50), Vector3(26.8, 0.4, 26.8), cmat(Color(0.22, 0.3, 0.45), 0.8), false)
	slab(root, Vector3(6, 1.5, 45.5), Vector3(0.3, 3, 9), wm, true)
	slab(root, Vector3(6, 1.5, 58.5), Vector3(0.3, 3, 9), wm, true)
	slab(root, Vector3(9.5, 1.5, 41), Vector3(7, 3, 0.3), wm, true)
	# отделка стен
	d.box(Vector3(-7.5, 1.1, 37.22), Vector3(11, 0.25, 0.03), blue)
	d.box(Vector3(7.5, 1.1, 37.22), Vector3(11, 0.25, 0.03), blue)
	d.box(Vector3(0, 1.1, 62.78), Vector3(26, 0.25, 0.03), blue)
	d.box(Vector3(12.78, 1.1, 50), Vector3(0.03, 0.25, 26), blue)
	d.box(Vector3(-12.78, 1.1, 50), Vector3(0.03, 0.25, 26), blue)
	d.box(Vector3(0, 0.6, 36.78), Vector3(26.4, 0.9, 0.03), blue)
	d.box(Vector3(-7.5, 2.3, 36.76), Vector3(4.5, 1.8, 0.05), Color(0.1, 0.14, 0.2))
	d.box(Vector3(7.5, 2.3, 36.76), Vector3(4.5, 1.8, 0.05), Color(0.1, 0.14, 0.2))
	d.box(Vector3(0, 4.0, 36.7), Vector3(6.4, 0.9, 0.12), Color(0.06, 0.1, 0.22))
	d.box(Vector3(0, 0.12, 35.6), Vector3(7, 0.12, 2.0), Color(0.6, 0.6, 0.62))
	for s in [-1, 1]:
		d.cyl(Vector3(s * 4.8, 3.0, 35.0), 0.05, 0.05, 6.0, Color(0.7, 0.7, 0.72), 6)
		d.box(Vector3(s * 4.8 + s * 0.6, 5.3, 35.0), Vector3(1.2, 0.8, 0.03), Color(0.85, 0.85, 0.9) if s < 0 else Color(0.2, 0.35, 0.75))
	gl.sph(Vector3(-3.6, 4.15, 36.6), Vector3(0.5, 0.5, 0.1), Color(0.95, 0.76, 0.2))
	# потолочные светильники
	for x in [-8, 0, 8]:
		for z in [42, 50, 58]:
			gl.box(Vector3(x, 4.46, z), Vector3(2.4, 0.05, 0.6), Color(1.0, 0.98, 0.92))
	# стойка
	d.box(Vector3(-6, 0.55, 45), Vector3(6, 1.1, 1), Color(0.15, 0.3, 0.6))
	d.box(Vector3(-6, 1.13, 45), Vector3(6.3, 0.07, 1.3), Color(0.6, 0.42, 0.25))
	gl.box(Vector3(-7.5, 1.5, 45.1), Vector3(0.6, 0.4, 0.04), Color(0.6, 0.85, 1.0))
	solid(root, Vector3(-6, 0.55, 45), Vector3(6, 1.1, 1))
	# рабочие столы
	for p in [Vector3(-9, 0, 52), Vector3(-9, 0, 56), Vector3(-4.5, 0, 54)]:
		d.box(p + Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 1.1), Color(0.45, 0.48, 0.55))
		d.box(p + Vector3(0, 0.82, 0), Vector3(2.3, 0.05, 1.2), Color(0.7, 0.55, 0.4))
		gl.box(p + Vector3(0, 1.25, 0.3), Vector3(0.7, 0.45, 0.04), Color(0.55, 0.8, 1.0))
		d.box(p + Vector3(0, 0.5, 1.1), Vector3(0.5, 0.08, 0.5), Color(0.1, 0.1, 0.12))
		d.box(p + Vector3(0, 0.8, 1.35), Vector3(0.5, 0.6, 0.08), Color(0.1, 0.1, 0.12))
		solid(root, p + Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 1.1))
	# главный компьютер
	d.box(Vector3(0, 0.4, 58), Vector3(3, 0.8, 1.4), Color(0.28, 0.32, 0.4))
	d.box(Vector3(0, 0.82, 58), Vector3(3.1, 0.05, 1.5), Color(0.1, 0.12, 0.16))
	gl.box(Vector3(0, 1.35, 58.5), Vector3(1.8, 1.0, 0.1), Color(0.35, 0.8, 1.0))
	gl.box(Vector3(-1.2, 1.2, 58.3), Vector3(0.7, 0.45, 0.05), Color(0.55, 0.8, 1.0))
	gl.box(Vector3(1.2, 1.2, 58.3), Vector3(0.7, 0.45, 0.05), Color(0.55, 0.8, 1.0))
	d.box(Vector3(0, 0.87, 57.5), Vector3(1.0, 0.04, 0.35), Color(0.05, 0.05, 0.06))
	d.box(Vector3(0, 0.5, 59.6), Vector3(0.6, 0.08, 0.6), Color(0.1, 0.1, 0.12))
	d.box(Vector3(0, 0.95, 59.9), Vector3(0.6, 0.8, 0.08), Color(0.1, 0.1, 0.12))
	solid(root, Vector3(0, 0.4, 58), Vector3(3, 0.8, 1.4))
	# шкафы, доска, растения, флаг
	for z in [47.0, 48.4, 49.8]:
		d.box(Vector3(-12.4, 0.75, z), Vector3(0.6, 1.5, 1.2), Color(0.5, 0.53, 0.58))
	solid(root, Vector3(-12.4, 0.75, 48.4), Vector3(0.6, 1.5, 3.6))
	d.box(Vector3(-5.5, 2.3, 62.74), Vector3(4.2, 1.8, 0.06), Color(0.45, 0.32, 0.2))
	d.box(Vector3(-6.5, 2.2, 62.68), Vector3(0.9, 1.2, 0.02), Color(0.95, 0.95, 0.9))
	d.box(Vector3(-5.2, 2.2, 62.68), Vector3(0.9, 1.2, 0.02), Color(0.95, 0.95, 0.9))
	d.box(Vector3(-3.9, 2.2, 62.68), Vector3(0.9, 1.2, 0.02), Color(0.95, 0.95, 0.9))
	lab(root, "РАЗЫСКИВАЕТСЯ", Vector3(-5.5, 3.0, 62.66), 180.0, 0.006, Color(0.7, 0.1, 0.1), 64)
	for p in [Vector3(-11.4, 0, 38.6), Vector3(11.4, 0, 38.6), Vector3(-11.4, 0, 61.4)]:
		d.cyl(p + Vector3(0, 0.3, 0), 0.3, 0.22, 0.6, Color(0.55, 0.3, 0.2), 8)
		d.sph(p + Vector3(0, 1.0, 0), Vector3(0.9, 0.9, 0.9), Color(0.2, 0.55, 0.25))
	# кабинет начальника
	d.box(Vector3(9.5, 0.4, 59), Vector3(3, 0.8, 1.2), Color(0.35, 0.22, 0.12))
	d.box(Vector3(9.5, 0.82, 59), Vector3(3.1, 0.05, 1.3), Color(0.25, 0.16, 0.1))
	gl.box(Vector3(9.5, 1.2, 59.3), Vector3(0.7, 0.45, 0.04), Color(0.55, 0.8, 1.0))
	d.box(Vector3(9.5, 0.5, 60.5), Vector3(0.7, 0.1, 0.7), Color(0.12, 0.12, 0.14))
	d.box(Vector3(12.6, 1.0, 55), Vector3(0.4, 2.0, 3.0), Color(0.3, 0.2, 0.12))
	for k in 6:
		d.box(Vector3(12.38, 1.3 + (k % 3) * 0.4, 53.8 + k * 0.4), Vector3(0.04, 0.3, 0.2), Color(0.8, 0.2 + k * 0.1, 0.2))
	solid(root, Vector3(9.5, 0.4, 59), Vector3(3, 0.8, 1.2))
	lab(root, "Кабинет начальника", Vector3(9.5, 2.6, 41.2), 0.0, 0.01, Color(1, 1, 1), 64)
	lab(root, "Отдел цифровых расследований", Vector3(0, 2.8, 62.7), 180.0, 0.01, Color(0.6, 0.85, 1.0), 64)
	lab(root, "ПОЛИЦИЯ", Vector3(0, 4.05, 36.62), 180.0, 0.012, Color(1, 1, 1), 128)
	root.add_child(mi(d, vmat(0.6, 0.05)))
	root.add_child(mi(gl, vmat(1.0, 0.0, false, true), false))
	for p in [Vector3(0, 3.8, 50), Vector3(9.5, 2.6, 50)]:
		var lt = OmniLight3D.new()
		lt.position = p
		lt.omni_range = 22 if p.x == 0 else 9
		lt.light_energy = 1.3
		root.add_child(lt)

# ---------- люди ----------
static func _hum(shirt: Color, pants: Color, hair: Color, skin: Color, cop: bool, fem: bool, acc: int) -> Dictionary:
	var key = "h%s%s%s%s%s%s%d" % [shirt.to_html(), pants.to_html(), hair.to_html(), skin.to_html(), str(cop), str(fem), acc]
	if _c.has(key):
		return _c[key]
	var navy = Color(0.04, 0.08, 0.2)
	var blk = Color(0.06, 0.06, 0.07)
	var gold = Color(0.95, 0.76, 0.2)
	var t = M.new()
	var wx = 1.12 if fem else 1.25
	t.cyl(Vector3(0, 0, 0), 0.15, 0.15, 0.17, pants, 10, Vector3(wx, 1, 0.8))
	t.cyl(Vector3(0, 0.31, 0), 0.17, 0.14, 0.5, shirt, 10, Vector3(wx, 1, 0.72))
	for s in [-1, 1]:
		t.sph(Vector3(s * 0.2, 0.52, 0), Vector3(0.11, 0.11, 0.11), shirt)
		t.sph(Vector3(s * 0.038, 0.755, -0.092), Vector3(0.022, 0.022, 0.02), Color(0.08, 0.08, 0.1))
		t.sph(Vector3(s * 0.088, 0.745, 0), Vector3(0.025, 0.05, 0.035), skin)
	t.cyl(Vector3(0, 0.6, 0), 0.045, 0.05, 0.09, skin, 8)
	t.sph(Vector3(0, 0.745, 0), Vector3(0.17, 0.22, 0.2), skin)
	t.sph(Vector3(0, 0.725, -0.1), Vector3(0.03, 0.035, 0.035), skin)
	t.sph(Vector3(0, 0.7, -0.092), Vector3(0.05, 0.012, 0.02), Color(0.6, 0.3, 0.3))
	t.sph(Vector3(0, 0.775, 0.015), Vector3(0.185, 0.17, 0.215), hair)
	if fem:
		t.sph(Vector3(0, 0.66, 0.075), Vector3(0.17, 0.3, 0.13), hair)
	if cop:
		t.cyl(Vector3(0, 0.83, 0), 0.1, 0.1, 0.06, navy, 10)
		t.cyl(Vector3(0, 0.795, 0), 0.105, 0.105, 0.035, blk, 10)
		t.box(Vector3(0, 0.805, -0.115), Vector3(0.17, 0.012, 0.09), blk, Vector3(0.1, 0, 0))
		t.sph(Vector3(0, 0.83, -0.1), Vector3(0.025, 0.025, 0.01), gold)
		t.cyl(Vector3(0, 0.075, 0), 0.155, 0.155, 0.045, blk, 10, Vector3(wx, 1, 0.8))
		t.box(Vector3(0, 0.075, -0.125), Vector3(0.05, 0.04, 0.01), gold)
		t.box(Vector3(0.2, -0.03, 0.0), Vector3(0.055, 0.15, 0.1), blk)
		t.box(Vector3(0.2, 0.07, 0.02), Vector3(0.03, 0.05, 0.07), Color(0.2, 0.2, 0.22))
		t.box(Vector3(-0.1, 0.46, -0.1), Vector3(0.045, 0.08, 0.035), Color(0.15, 0.15, 0.17))
		t.sph(Vector3(-0.085, 0.38, -0.115), Vector3(0.04, 0.045, 0.012), gold)
		t.box(Vector3(0, 0.4, -0.125), Vector3(0.035, 0.21, 0.012), navy)
		t.box(Vector3(0.085, 0.4, -0.115), Vector3(0.06, 0.02, 0.01), Color(0.95, 0.95, 0.95))
	elif acc == 1:
		t.box(Vector3(0, 0.35, 0.15), Vector3(0.26, 0.34, 0.12), Color(0.2, 0.25, 0.35))
	elif acc == 2:
		t.cyl(Vector3(0, 0.83, 0), 0.1, 0.1, 0.05, Color(0.2, 0.25, 0.4), 10)
		t.box(Vector3(0, 0.805, -0.115), Vector3(0.16, 0.012, 0.08), Color(0.2, 0.25, 0.4))
	var ua = M.new()
	ua.cyl(Vector3(0, -0.145, 0), 0.045, 0.04, 0.29, shirt, 8)
	ua.sph(Vector3.ZERO, Vector3(0.095, 0.095, 0.095), shirt)
	var fa = M.new()
	fa.cyl(Vector3(0, -0.135, 0), 0.038, 0.032, 0.27, shirt, 8)
	fa.sph(Vector3.ZERO, Vector3(0.08, 0.08, 0.08), shirt)
	fa.sph(Vector3(0, -0.295, 0), Vector3(0.09, 0.1, 0.07), skin)
	var th = M.new()
	th.cyl(Vector3(0, -0.225, 0), 0.085, 0.062, 0.45, pants, 8)
	var sh = M.new()
	sh.cyl(Vector3(0, -0.215, 0), 0.06, 0.043, 0.43, pants, 8)
	sh.sph(Vector3.ZERO, Vector3(0.12, 0.12, 0.12), pants)
	sh.sph(Vector3(0, -0.46, -0.05), Vector3(0.105, 0.085, 0.27), blk)
	var out = {"torso": t.mesh(), "ua": ua.mesh(), "fa": fa.mesh(), "th": th.mesh(), "sh": sh.mesh()}
	_c[key] = out
	return out

static func _mi(mesh: Mesh) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = vmat(0.75, 0.0)
	return n

static func human(shirt: Color, pants: Color, hair: Color, skin := Color("e0b48f"), cop := false, fem := false, acc := 0) -> Node3D:
	var ms = _hum(shirt, pants, hair, skin, cop, fem, acc)
	var h = Node3D.new()
	var hips = Node3D.new()
	hips.position = Vector3(0, 0.95, 0)
	h.add_child(hips)
	var torso = Node3D.new()
	hips.add_child(torso)
	torso.add_child(_mi(ms.torso))
	var j = {"hips": hips, "torso": torso, "ph": 0.0, "s": 0.0}
	for s in [-1, 1]:
		var tag = "l" if s < 0 else "r"
		var sd = Node3D.new()
		sd.position = Vector3(s * 0.215, 0.5, 0)
		torso.add_child(sd)
		sd.add_child(_mi(ms.ua))
		var el = Node3D.new()
		el.position = Vector3(0, -0.29, 0)
		sd.add_child(el)
		el.add_child(_mi(ms.fa))
		var hp = Node3D.new()
		hp.position = Vector3(s * 0.095, 0, 0)
		hips.add_child(hp)
		hp.add_child(_mi(ms.th))
		var kn = Node3D.new()
		kn.position = Vector3(0, -0.45, 0)
		hp.add_child(kn)
		kn.add_child(_mi(ms.sh))
		j["s" + tag] = sd
		j["e" + tag] = el
		j["h" + tag] = hp
		j["k" + tag] = kn
	h.set_meta("j", j)
	return h

static func animate(h: Node3D, spd: float, dt: float) -> void:
	var j = h.get_meta("j")
	j.s = lerpf(j.s, spd, minf(1.0, 10.0 * dt))
	var sp = j.s
	var k = clampf(sp / 1.6, 0.0, 1.0)
	var rn = clampf((sp - 2.4) / 3.6, 0.0, 1.0)
	j.ph += dt * (3.0 + sp * 1.7)
	var p = j.ph
	var A = lerpf(0.5, 0.95, rn) * k
	var K = lerpf(0.5, 1.5, rn) * k
	j.hl.rotation.x = sin(p) * A
	j.hr.rotation.x = -sin(p) * A
	j.kl.rotation.x = -maxf(0.0, cos(p)) * K
	j.kr.rotation.x = -maxf(0.0, -cos(p)) * K
	j.sl.rotation.x = -sin(p) * A * 0.9
	j.sr.rotation.x = sin(p) * A * 0.9
	var eb = (0.2 + rn * 0.9) * k
	j.el.rotation.x = eb
	j.er.rotation.x = eb
	j.torso.rotation.x = -0.2 * rn * k
	j.hips.position.y = 0.95 + absf(sin(p)) * 0.03 * k

# ---------- автомобили ----------
static func _wheel_mesh() -> ArrayMesh:
	if _c.has("wheel"):
		return _c["wheel"]
	var m = M.new()
	m.cyl(Vector3.ZERO, 0.34, 0.34, 0.24, Color(0.05, 0.05, 0.06), 14, Vector3.ONE, Vector3(0, 0, PI / 2))
	m.cyl(Vector3.ZERO, 0.2, 0.2, 0.26, Color(0.75, 0.77, 0.8), 10, Vector3.ONE, Vector3(0, 0, PI / 2))
	_c["wheel"] = m.mesh()
	return _c["wheel"]

static func car(police: bool, paint: Color) -> Node3D:
	var root = Node3D.new()
	var body = M.new()
	var glass = M.new()
	var lamps = M.new()
	var dark = Color(0.06, 0.07, 0.09)
	body.prism([Vector2(-2.1, 0.32), Vector2(-2.1, 0.72), Vector2(-1.9, 0.8), Vector2(-1.0, 0.9), Vector2(0.0, 0.92), Vector2(1.6, 0.94), Vector2(2.1, 0.88), Vector2(2.1, 0.32)], 0.93, paint)
	glass.prism([Vector2(-1.05, 0.9), Vector2(-0.45, 1.4), Vector2(0.75, 1.42), Vector2(1.45, 0.93)], 0.82, Color(0.1, 0.14, 0.2))
	body.box(Vector3(0, 1.44, 0.15), Vector3(1.66, 0.05, 1.3), paint)
	body.box(Vector3(0, 1.15, 0.1), Vector3(1.68, 0.5, 0.08), paint)
	body.box(Vector3(0, 0.42, -2.12), Vector3(1.9, 0.18, 0.12), Color(0.15, 0.16, 0.18))
	body.box(Vector3(0, 0.42, 2.12), Vector3(1.9, 0.18, 0.12), Color(0.15, 0.16, 0.18))
	body.box(Vector3(0, 0.62, -2.11), Vector3(1.0, 0.14, 0.05), dark)
	body.box(Vector3(0, 0.45, 2.13), Vector3(0.5, 0.12, 0.02), Color(0.95, 0.95, 0.95))
	for s in [-1, 1]:
		body.box(Vector3(s * 0.98, 1.0, -0.6), Vector3(0.1, 0.08, 0.14), paint)
		body.box(Vector3(s * 0.935, 0.62, -0.55), Vector3(0.025, 0.45, 0.02), dark)
		body.box(Vector3(s * 0.935, 0.62, 0.75), Vector3(0.025, 0.45, 0.02), dark)
		lamps.box(Vector3(s * 0.65, 0.68, -2.13), Vector3(0.32, 0.12, 0.04), Color(1.0, 0.96, 0.8))
		lamps.box(Vector3(s * 0.72, 0.7, 2.12), Vector3(0.4, 0.1, 0.04), Color(1.0, 0.1, 0.1))
		if police:
			body.box(Vector3(s * 0.94, 0.62, 0.2), Vector3(0.02, 0.22, 2.8), Color(0.1, 0.25, 0.65))
	if police:
		body.box(Vector3(0, 1.5, 0.15), Vector3(1.0, 0.06, 0.34), dark)
	root.add_child(mi(body, vmat(0.3, 0.55, true)))
	root.add_child(mi(glass, vmat(0.05, 0.9, true)))
	root.add_child(mi(lamps, vmat(1.0, 0.0, true, true), false))
	var spin = []
	var front = []
	for sx in [-1, 1]:
		for sz in [-1.3, 1.35]:
			var pv = Node3D.new()
			pv.position = Vector3(sx * 0.9, 0.34, sz)
			root.add_child(pv)
			var sp = Node3D.new()
			pv.add_child(sp)
			var wm = MeshInstance3D.new()
			wm.mesh = _wheel_mesh()
			wm.material_override = vmat(0.8, 0.0)
			sp.add_child(wm)
			spin.append(sp)
			if sz < 0:
				front.append(pv)
	var j = {"spin": spin, "front": front, "police": police}
	if police:
		lab(root, "ПОЛИЦИЯ", Vector3(0.95, 0.65, 0.2), 90.0, 0.004, Color.WHITE, 56)
		lab(root, "ПОЛИЦИЯ", Vector3(-0.95, 0.65, 0.2), -90.0, 0.004, Color.WHITE, 56)
		var rm = StandardMaterial3D.new()
		rm.albedo_color = Color(0.35, 0.04, 0.04)
		rm.emission_enabled = true
		rm.emission = Color(1.0, 0.1, 0.1)
		rm.emission_energy_multiplier = 0.0
		var bm = StandardMaterial3D.new()
		bm.albedo_color = Color(0.04, 0.08, 0.35)
		bm.emission_enabled = true
		bm.emission = Color(0.1, 0.3, 1.0)
		bm.emission_energy_multiplier = 0.0
		for s in [-1, 1]:
			var lens = MeshInstance3D.new()
			var bx = BoxMesh.new()
			bx.size = Vector3(0.46, 0.1, 0.3)
			lens.mesh = bx
			lens.material_override = rm if s < 0 else bm
			lens.position = Vector3(s * 0.25, 1.56, 0.15)
			lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(lens)
		var lr = OmniLight3D.new()
		lr.position = Vector3(-0.25, 1.9, 0.15)
		lr.light_color = Color(1.0, 0.15, 0.15)
		lr.omni_range = 8.0
		lr.visible = false
		root.add_child(lr)
		var lb = OmniLight3D.new()
		lb.position = Vector3(0.25, 1.9, 0.15)
		lb.light_color = Color(0.2, 0.4, 1.0)
		lb.omni_range = 8.0
		lb.visible = false
		root.add_child(lb)
		var spots = []
		for s in [-1, 1]:
			var sl = SpotLight3D.new()
			sl.position = Vector3(s * 0.65, 0.75, -2.2)
			sl.spot_range = 35.0
			sl.spot_angle = 32.0
			sl.light_energy = 2.5
			sl.visible = false
			root.add_child(sl)
			spots.append(sl)
		j["rm"] = rm
		j["bm"] = bm
		j["lr"] = lr
		j["lb"] = lb
		j["spots"] = spots
	root.set_meta("j", j)
	return root

static func car_update(c: Node3D, spd: float, steer: float, dt: float, siren: bool, t: float) -> void:
	var j = c.get_meta("j")
	for w in j.spin:
		w.rotation.x -= spd * dt / 0.34
	for f in j.front:
		f.rotation.y = lerpf(f.rotation.y, -steer * 0.5, minf(1.0, 10.0 * dt))
	if j.police:
		var fl = int(t * 6.0) % 2 == 0
		j.rm.emission_energy_multiplier = 4.0 if (siren and fl) else 0.0
		j.bm.emission_energy_multiplier = 4.0 if (siren and not fl) else 0.0
		j.lr.visible = siren and fl
		j.lb.visible = siren and not fl
		for s in j.spots:
			s.visible = siren

static func parked_cars(root: Node3D) -> void:
	var r = RandomNumberGenerator.new()
	r.seed = 9
	var pal = [Color(0.75, 0.15, 0.15), Color(0.15, 0.25, 0.5), Color(0.9, 0.8, 0.2), Color(0.2, 0.5, 0.4), Color(0.8, 0.8, 0.82), Color(0.12, 0.12, 0.14), Color(0.5, 0.2, 0.55)]
	for k in R:
		for side in [-1, 1]:
			for rep in 2:
				var p = r.randf_range(-66, 66)
				var ok = true
				for q in R:
					if absf(p - q) < 10.0:
						ok = false
				if k == 25 and absf(p - 8.0) < 9.0:
					ok = false
				if not ok:
					continue
				for ns in [r.randf() < 0.5]:
					var pos = Vector3(k + side * 5.0, 0.1, p) if ns else Vector3(p, 0.1, k + side * 5.0)
					var ry = (0.0 if side > 0 else PI) if ns else (PI / 2 if side > 0 else -PI / 2)
					var b = StaticBody3D.new()
					var cs = CollisionShape3D.new()
					var sh = BoxShape3D.new()
					sh.size = Vector3(1.9, 1.3, 4.2)
					cs.shape = sh
					cs.position = Vector3(0, 0.8, 0)
					b.add_child(cs)
					var v = car(false, pal[r.randi() % pal.size()])
					b.add_child(v)
					vr(v, 120.0)
					root.add_child(b)
					b.position = pos
					b.rotation.y = ry