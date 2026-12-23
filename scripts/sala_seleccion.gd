extends Node3D
# Cripta donde posa el personaje que se está eligiendo: grietas con luz, antorchas, polvo y brasas.
const Geo = preload("res://scripts/geo.gd")
const Ambiente = preload("res://scripts/ambiente.gd")
const PUESTO := Vector3(2.45, 0.22, 0)

func _ready():
	var suelo = Geo.new()
	var muro = Geo.new()
	var techo = Geo.new()
	var W := 9.0
	var F := -7.0
	var H := 7.0
	for i in range(-3, 3):
		for k in range(-3, 4):
			_q(suelo, Vector3(i * 3, 0, k * 3), Vector3(0, 0, 3), Vector3(3, 0, 0), 0.85)
			_q(techo, Vector3(i * 3, H, k * 3), Vector3(3, 0, 0), Vector3(0, 0, 3), 0.5)
	for i in range(-3, 3):
		for y in 3:
			var alto := minf(3.0, H - y * 3)
			_q(muro, Vector3(i * 3, y * 3, F), Vector3(3, 0, 0), Vector3(0, alto, 0), 1.0 - y * 0.25)
			_q(muro, Vector3(-W, y * 3, i * 3 + 3), Vector3(0, 0, -3), Vector3(0, alto, 0), 0.85 - y * 0.2)
			_q(muro, Vector3(W, y * 3, i * 3), Vector3(0, 0, 3), Vector3(0, alto, 0), 0.85 - y * 0.2)
	for par in [[suelo, "0_floor"], [muro, "0_wall"], [techo, "0_ceil"]]:
		var tex: String = par[1]
		if not FileAccess.file_exists("res://datos/texturas/%s.png" % tex):
			tex = "0_wall"
		var st = SurfaceTool.new()
		st.create_from(par[0].malla(), 0)
		st.generate_tangents()
		_nodo(st.commit(), Nivel.material(tex))
	var g = Geo.new()
	var piedra := Color(0.13, 0.12, 0.11)
	# peana del personaje
	g.cyl(1.0, 1.15, 0.12, 14, piedra, PUESTO.x, 0.06, PUESTO.z)
	g.cyl(0.85, 0.92, 0.1, 14, piedra * 1.25, PUESTO.x, 0.17, PUESTO.z)
	for x in [-6.6, -2.2, 4.9, 8.2]:
		g.mx("g_pilar", x, 0, F + 0.9, 0, 1.0)
		g.mx("g_pilar", x, 4.0, F + 0.9, 0, 1.0)
	for x in [0.2, 4.0]:
		g.mx("k_est1" if x < 1 else "k_est4", x, 2.6, F + 0.35, 0, 1.0)
	g.mx("a_candelabro", 0.7, 0, -1.6, 0, 1.0)
	g.mx("a_candelabro", 4.3, 0, -1.4, 0, 1.0)
	g.mx("ataud", 6.3, 0, -4.2, 0.5, 1.1)
	g.mx("tumbaA", -5.4, 0, -4.6, -0.3, 1.0)
	g.mx("calavera", 1.3, 0, 0.9, -0.7, 0.45)
	g.mx("costillas", 4.2, 0, 0.3, 2.1, 0.55)
	g.mx("escombro", -3.4, 0, -5.2, 1.0, 1.0)
	g.mx("d_jaula", 6.0, 3.4, -5.0, 0.4, 0.9)
	for k in 14:   # cadena de la jaula
		g.tor(0.09, 0.022, TAU, 0x4a4d52, 6.0, 4.9 + k * 0.16, -5.0, 0, PI / 2 if k % 2 else 0.0, 0)
	for q in [[1.5, -2.2], [3.6, -2.5], [1.2, 0.2], [3.9, 0.7], [-1.0, -3.0]]:
		g.mx("v_velas", q[0], 0, q[1], q[0] * 3.0, 0.45)
		_fuego(Vector3(q[0], 0.42, q[1]), 0.5)
	for x in [-4.4, 2.0, 6.8]:
		g.mx("v_apared", x, 2.0, F + 0.05, 0, 1.2)
		_fuego(Vector3(x, 2.5, F + 0.3), 1.6)
	_nodo(g.malla(), Nivel.material("grunge"))
	var R = Azar.new(41)
	Ambiente.grieta(self, Vector3(2.5, 0, -0.2), H, Color(0.78, 0.85, 1.0), R, 1.0)
	Ambiente.grieta(self, Vector3(-1.6, 0, -3.8), H, Color(1.0, 0.82, 0.55), R, 0.9)
	Ambiente.grieta(self, Vector3(6.2, 0, -3.0), H, Color(0.7, 0.78, 1.0), R, 0.7)
	var polvo = Ambiente.particulas(320, Vector3(7, 2.5, 5), Color(0.8, 0.76, 0.66, 0.28), Vector3(0, -0.025, 0), 0.032, 8.0)
	polvo.position = Vector3(1, 2.5, -1.5)
	add_child(polvo)
	var brasas = Ambiente.particulas(70, Vector3(6, 0.4, 3), Color(1.0, 0.45, 0.12, 0.9), Vector3(0.02, 0.2, 0), 0.028, 6.0)
	brasas.position = Vector3(1, 0.5, -2)
	add_child(brasas)
	var niebla = Ambiente.particulas(45, Vector3(7, 0.15, 4), Color(0.45, 0.5, 0.62, 0.09), Vector3.ZERO, 1.9, 9.0, false)
	niebla.position = Vector3(0, 0.25, -2)
	add_child(niebla)
	var frente = OmniLight3D.new()
	frente.light_color = Color(1.0, 0.78, 0.56)
	frente.light_energy = 1.4
	frente.omni_range = 5.0
	frente.position = PUESTO + Vector3(-1.2, 2.0, 2.0)
	add_child(frente)

func _q(g, o: Vector3, a: Vector3, b: Vector3, c: float):
	var P = [o, o + a, o + a + b, o + b]
	var uv = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		g.p.append(P[i])
		g.u.append(uv[i])
		g.c.append(Color(c, c, c))

func _nodo(malla: Mesh, mat: Material):
	var mi = MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	add_child(mi)

func _fuego(pos: Vector3, fuerza: float):
	var llama = Ambiente.particulas(int(110 * fuerza), Vector3.ONE * 0.03 * fuerza, Color(1.0, 0.55, 0.16, 0.17), Vector3(0, 0.6, 0), 0.11 * fuerza, 0.55)
	llama.position = pos
	llama.randomness = 0.0   # emisión regular, sin ráfagas
	llama.fixed_fps = 0
	add_child(llama)
	var l = OmniLight3D.new()
	l.light_color = Color(1.0, 0.56, 0.24)
	l.omni_range = 3.0 + fuerza * 2.0
	l.light_energy = fuerza
	l.position = pos + Vector3(0, 0.15, 0.2)
	add_child(l)

static func entorno() -> Environment:
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.01, 0.014)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.34, 0.42)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_hdr_threshold = 1.35
	e.fog_enabled = true
	e.fog_light_color = Color(0.05, 0.045, 0.06)
	e.fog_density = 0.035
	return e
