extends RefCounted
# Grietas del techo con luz que se cuela (solo plantas cubiertas) y partículas de ambiente.
const T = 3.0
# color de la luz que entra, por bioma (índices de D.BIOMES)
const LUZ := {0: Color(1.0, 0.86, 0.62), 1: Color(0.56, 0.94, 0.86), 2: Color(1.0, 0.62, 0.34), 6: Color(0.74, 0.82, 1.0), 7: Color(1.0, 0.42, 0.18), 8: Color(0.72, 0.94, 0.44)}

static var _haz: Shader
static var _mancha: Shader
static var _punto: GradientTexture2D

# ---------- grietas
static func grietas(nivel: Node3D, F, planta: int):
	var color: Color = LUZ.get(F.biome, Color(0.9, 0.9, 1.0))
	for r in F.rooms:
		var R = Azar.new(Azar.hash2(int(r.id) * 131 + 17, planta * 977 + 3))
		var n := 2 if (r.x1 - r.x0 + 1) * (r.y1 - r.y0 + 1) >= 16 else 1
		var puestas := []
		for intento in 12:
			if puestas.size() >= n:
				break
			var x: float = R.r(r.x0 + 0.8, r.x1 + 0.2) * T
			var z: float = R.r(r.y0 + 0.8, r.y1 + 0.2) * T
			if F.cell_at(x, z) != r.id or puestas.any(func(p): return p.distance_to(Vector2(x, z)) < 7.0):
				continue
			puestas.append(Vector2(x, z))
			grieta(nivel, Vector3(x, 0, z), F.hgt[int(z / T) * F.W + int(x / T)], color, R, 1.0)
	# alguna grieta pequeña en los pasillos
	for k in F.H:
		for i in F.W:
			if F.at(i, k) < 1000:
				continue
			var R = Azar.new(Azar.hash2(i * 733 + planta, k * 271 + 5))
			if R.f() < 0.07:
				grieta(nivel, Vector3((i + 0.5) * T, 0, (k + 0.5) * T), F.hgt[k * F.W + i], color, R, 0.6)

# una grieta en zigzag: borde negro, fondo encendido, cortina de luz, mancha en el suelo, foco y polvo
static func grieta(padre: Node3D, c: Vector3, h: float, color: Color, R, k: float):
	var raiz = Node3D.new()
	raiz.position = c
	padre.add_child(raiz)
	var dir := Vector2.from_angle(R.f() * TAU)
	var lado := dir.orthogonal()
	var largo: float = R.r(2.2, 3.2) * k
	var pts := []
	for i in 8:
		var t := i / 7.0 - 0.5
		pts.append(dir * t * largo + lado * (R.r(-0.22, 0.22) * k if i > 0 and i < 7 else 0.0))
	var inclina := Vector2.from_angle(R.f() * TAU) * h * 0.18   # hacia dónde cae la luz
	var ramas := []
	for i in [2, 5]:
		var a: Vector2 = pts[i]
		var b: Vector2 = a + lado * R.r(0.25, 0.6) * k * (1.0 if i == 2 else -1.0) + dir * R.r(-0.3, 0.3) * k
		ramas.append([a, a.lerp(b, 0.5) + dir * R.r(-0.1, 0.1), b])

	var negro = ImmediateMesh.new()
	var vivo = ImmediateMesh.new()
	negro.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	vivo.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for linea in [pts] + ramas:
		for i in linea.size() - 1:
			var gordo := 1.0 - absf((i + 0.5) / (linea.size() - 1) - 0.5) * 1.5 if linea == pts else 0.35
			_tira(negro, linea[i], linea[i + 1], 0.19 * gordo * k + 0.04, h - 0.012)
			_tira(vivo, linea[i], linea[i + 1], 0.075 * gordo * k + 0.012, h - 0.022)
	negro.surface_end()
	vivo.surface_end()
	_nodo(raiz, negro, _plano(Color(0.015, 0.012, 0.01)))
	_nodo(raiz, vivo, _plano(color * 3.2))

	if _haz == null:
		_haz = Shader.new()
		_haz.code = "shader_type spatial;\nrender_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;\nuniform vec3 c;uniform float fuerza;\nvoid fragment(){float a=UV.y;float u=UV.x;float s=.55+.45*sin(u*11.+TIME*.35)*sin(u*4.3-TIME*.2);float cerca=smoothstep(.4,3.,length(VERTEX));ALBEDO=c*s*fuerza*pow(max(0.,1.-a),1.4)*smoothstep(0.,.04,a+.02)*cerca;}"
		_mancha = Shader.new()
		_mancha.code = "shader_type spatial;\nrender_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;\nuniform vec3 c;\nvoid fragment(){float d=abs(UV.y-.5)*2.;ALBEDO=c*pow(max(0.,1.-d),2.)*.11*(.9+.1*sin(TIME*.8+UV.x*9.));}"
	var haz = ImmediateMesh.new()
	var mancha = ImmediateMesh.new()
	haz.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	mancha.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var largo_u := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var u0 := largo_u
		largo_u += a.distance_to(b)
		var af: Vector2 = a * 1.35 + inclina
		var bf: Vector2 = b * 1.35 + inclina
		for s in [-0.4, 0.0, 0.4]:   # tres cortinas que se abren al bajar
			var o: Vector2 = lado * s * k
			_quad(haz, [Vector3(a.x, h - 0.03, a.y), Vector3(b.x, h - 0.03, b.y), Vector3(bf.x + o.x, 0.03, bf.y + o.y), Vector3(af.x + o.x, 0.03, af.y + o.y)],
				[Vector2(u0, 0), Vector2(largo_u, 0), Vector2(largo_u, 1), Vector2(u0, 1)])
		var an := lado * 0.75 * k
		_quad(mancha, [Vector3(af.x - an.x, 0.04, af.y - an.y), Vector3(bf.x - an.x, 0.04, bf.y - an.y), Vector3(bf.x + an.x, 0.04, bf.y + an.y), Vector3(af.x + an.x, 0.04, af.y + an.y)],
			[Vector2(u0, 0), Vector2(largo_u, 0), Vector2(largo_u, 1), Vector2(u0, 1)])
	haz.surface_end()
	mancha.surface_end()
	var mh = ShaderMaterial.new()
	mh.shader = _haz
	mh.set_shader_parameter("c", Vector3(color.r, color.g, color.b))
	mh.set_shader_parameter("fuerza", 0.075)
	_nodo(raiz, haz, mh)
	var mm = ShaderMaterial.new()
	mm.shader = _mancha
	mm.set_shader_parameter("c", Vector3(color.r, color.g, color.b))
	_nodo(raiz, mancha, mm)

	# la luz de verdad sigue la misma inclinación que el haz
	var foco = SpotLight3D.new()
	foco.light_color = color
	foco.light_energy = 3.2 * k
	foco.spot_range = h + 4.0
	foco.spot_angle = 34.0
	foco.spot_attenuation = 0.8
	foco.distance_fade_enabled = true
	foco.distance_fade_begin = 36.0
	foco.distance_fade_length = 10.0
	raiz.add_child(foco)
	foco.position = Vector3(0, h - 0.15, 0)
	foco.basis = Basis.looking_at(Vector3(inclina.x, -h, inclina.y).normalized(), Vector3.FORWARD)
	var techo = OmniLight3D.new()
	techo.light_color = color
	techo.light_energy = 0.7 * k
	techo.omni_range = 2.6
	techo.position = Vector3(0, h - 0.35, 0)
	techo.distance_fade_enabled = true
	techo.distance_fade_begin = 30.0
	techo.distance_fade_length = 8.0
	raiz.add_child(techo)

	var polvo = particulas(int(36 * k), Vector3(largo * 0.35, h * 0.45, largo * 0.35), Color(color, 0.75), Vector3(0, -0.05, 0), 0.035, 6.0)
	polvo.position = Vector3(inclina.x * 0.5, h * 0.5, inclina.y * 0.5)
	polvo.visibility_range_end = 30.0
	raiz.add_child(polvo)

static func _tira(m: ImmediateMesh, a: Vector2, b: Vector2, ancho: float, y: float):
	var n := (b - a).normalized().orthogonal() * ancho / 2
	_quad(m, [Vector3(a.x - n.x, y, a.y - n.y), Vector3(b.x - n.x, y, b.y - n.y), Vector3(b.x + n.x, y, b.y + n.y), Vector3(a.x + n.x, y, a.y + n.y)],
		[Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])

static func _quad(m: ImmediateMesh, p: Array, uv: Array):
	for i in [0, 1, 2, 0, 2, 3]:
		m.surface_set_uv(uv[i])
		m.surface_add_vertex(p[i])

static func _plano(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _nodo(padre: Node, malla: Mesh, mat: Material):
	var mi = MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)

# ---------- partículas
static func particulas(n: int, caja: Vector3, color: Color, gravedad: Vector3, tam: float, vida: float, aditivo := true) -> GPUParticles3D:
	if _punto == null:
		var g = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_punto = GradientTexture2D.new()
		_punto.gradient = g
		_punto.width = 32
		_punto.height = 32
		_punto.fill = GradientTexture2D.FILL_RADIAL
		_punto.fill_from = Vector2(0.5, 0.5)
		_punto.fill_to = Vector2(1.0, 0.5)
	var p = GPUParticles3D.new()
	p.amount = maxi(1, n)
	p.lifetime = vida
	p.preprocess = vida
	p.randomness = 0.6
	p.local_coords = false
	p.visibility_aabb = AABB(-caja - Vector3.ONE * 4, caja * 2 + Vector3.ONE * 8)
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = caja
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.14
	pm.gravity = gravedad
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	var rampa = Gradient.new()
	rampa.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	rampa.colors = PackedColorArray([Color(color, 0), color, color, Color(color, 0)])
	var gt = GradientTexture1D.new()
	gt.gradient = rampa
	pm.color_ramp = gt
	p.process_material = pm
	var q = QuadMesh.new()
	q.size = Vector2.ONE * tam
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if aditivo else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# pegadas a la cámara se veían como fogonazos blancos: se apagan de cerca
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 3.0
	if tam >= 0.5:   # los jirones grandes no cortan en seco contra el suelo
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 1.2
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _punto
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

# motas que acompañan a la cámara: polvo, brasas, esporas, nieve, luciérnagas o jirones de niebla
class Motas extends Node3D:
	func _process(_dt):
		var cam = get_viewport().get_camera_3d()
		if cam:
			for h in get_children():
				h.global_position = cam.global_position + h.get_meta("sube", Vector3.ZERO)

static func motas(bioma: int) -> Node3D:
	var raiz = Motas.new()
	var capas := []
	var caja := Vector3(11, 2.2, 11)
	match bioma:
		0: capas = [[260, Color(0.85, 0.76, 0.58, 0.5), Vector3(0, -0.03, 0), 0.028, 7.0]]
		1: capas = [[220, Color(0.55, 0.9, 0.85, 0.45), Vector3(0, -0.08, 0), 0.03, 6.0], [40, Color(0.4, 0.7, 0.8, 0.12), Vector3.ZERO, 0.9, 8.0]]
		2: capas = [[200, Color(1.0, 0.5, 0.2, 0.8), Vector3(0.03, 0.22, 0), 0.03, 5.0], [160, Color(0.45, 0.4, 0.38, 0.5), Vector3(0, -0.07, 0), 0.04, 6.0]]
		3: capas = [[160, Color(0.7, 0.8, 0.95, 0.4), Vector3(0.05, 0, 0.02), 0.03, 7.0], [60, Color(0.55, 0.62, 0.75, 0.07), Vector3(0.04, 0, 0), 2.2, 9.0]]
		4: capas = [[90, Color(0.75, 1.0, 0.45, 0.9), Vector3(0, 0.02, 0), 0.045, 6.0], [140, Color(0.6, 0.6, 0.4, 0.4), Vector3(0, -0.06, 0), 0.035, 7.0]]
		5: capas = [[700, Color(0.9, 0.95, 1.0, 0.85), Vector3(0.12, -0.45, 0.04), 0.04, 5.0]]
		6: capas = [[240, Color(0.75, 0.78, 0.95, 0.45), Vector3(0, -0.03, 0), 0.028, 7.0]]
		7: capas = [[320, Color(1.0, 0.42, 0.1, 0.9), Vector3(0.02, 0.35, 0), 0.035, 4.0], [40, Color(0.5, 0.2, 0.1, 0.1), Vector3(0, 0.1, 0), 1.4, 6.0]]
		8: capas = [[200, Color(0.6, 0.9, 0.3, 0.6), Vector3(0, 0.03, 0), 0.035, 7.0], [50, Color(0.35, 0.55, 0.18, 0.1), Vector3.ZERO, 1.8, 9.0]]
	for q in capas:
		var p = particulas(q[0], caja, q[1], q[2], q[3], q[4], q[3] < 0.5)
		if bioma == 5:
			p.set_meta("sube", Vector3(0, 1.5, 0))
		p.visibility_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 300, 4000))
		raiz.add_child(p)
	# puntos brillantes que se encienden y se desvanecen (luciérnagas, ascuas frías, esporas)
	var luz: Array = BRILLOS[bioma]
	_suelta(raiz, _luciernagas(luz[0], luz[1], luz[2]), Vector3.ZERO)
	if bioma in [3, 4, 5]:   # al aire libre: polvo en el aire y bruma rastrera
		_suelta(raiz, particulas(260, Vector3(11, 2.2, 11), Color(0.82, 0.8, 0.7, 0.4), Vector3(0.03, -0.02, 0.01), 0.025, 7.0), Vector3.ZERO)
		var tono: Color = [Color(0.56, 0.66, 0.82), Color(0.5, 0.66, 0.52), Color(0.78, 0.84, 0.94)][bioma - 3]
		_suelta(raiz, particulas(90, Vector3(20, 0.3, 20), Color(tono, 0.11), Vector3(0.03, 0, 0.015), 5.5, 9.0, false), Vector3(0, -1.15, 0))
	return raiz

# por bioma: color (pasado de 1 para que brille), cuántos y tamaño
const BRILLOS := [
	[Color(1.5, 1.3, 0.8), 36, 0.06], [Color(0.6, 2.0, 1.8), 45, 0.07], [Color(2.4, 1.0, 0.3), 45, 0.06],
	[Color(1.6, 2.3, 0.6), 80, 0.09], [Color(1.7, 2.4, 0.5), 110, 0.1], [Color(1.2, 1.7, 2.6), 55, 0.07],
	[Color(1.3, 1.2, 2.0), 30, 0.06], [Color(2.6, 1.1, 0.2), 55, 0.07], [Color(1.2, 2.4, 0.4), 75, 0.08]]

static func _suelta(raiz: Node3D, p: GPUParticles3D, desplazado: Vector3):
	p.set_meta("sube", desplazado)
	p.visibility_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 300, 4000))
	raiz.add_child(p)

static func _luciernagas(color: Color, n: int, tam: float) -> GPUParticles3D:
	var p := particulas(n, Vector3(12, 1.5, 12), color, Vector3.ZERO, tam, 4.5)
	p.randomness = 1.0
	var pm: ParticleProcessMaterial = p.process_material
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.35
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.42, 0.6, 0.82, 1.0])
	g.colors = PackedColorArray([Color(color, 0), color, Color(color, 0.15), color, Color(color, 0.5), Color(color, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	gt.use_hdr = true
	pm.color_ramp = gt
	return p
