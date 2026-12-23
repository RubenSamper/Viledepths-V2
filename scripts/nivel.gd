class_name Nivel
extends Node3D
# Construye en 3D una planta generada por Gen: port de buildLevel(), buildShop(), flora(), hangings()
# y buildLand() (gfx.js, paisaje.js, eventos.js).
const Geo = preload("res://scripts/geo.gd")
const Ambiente = preload("res://scripts/ambiente.gd")
const PIT_H = 3.6
const T = 3.0
const D4 = [[1, 0], [-1, 0], [0, 1], [0, -1]]
const BONE2 = 0x9a8760
const IRON = 0x4a4d52
const STEEL = 0x8d939a
const RUST = 0x5b3a26
const BLK = 0x0b0909

var j               # Juego (puede ser null en las pruebas)
var F: Gen
var B: Dictionary   # bioma, con ring/far/soil... del original
var rejas := {}     # id de sala -> Array de rejas
var reja_de := {}   # índice en F.doors -> su reja
var pinchos := []   # [datos, nodo]
var cofres := []    # {id, tapa, k}
var runas_premio := {}   # id de sala -> runas del altar del cofre
var antorchas := [] # {pos, sala, pw}
var G               # decorado fundido
var llamas := []
var inst := {}
var portal: Node3D
var arco: Node3D
var runas_pozo: ShaderMaterial
var gemas := []
var abierto := 0.0
var pozo_abierto := false
var cielo: MeshInstance3D
var tierra: Node3D
var halo: Node3D
var luces := []
var clave: SpotLight3D
var t_luz := 0.0
var sala_clave = null
var tiempo := 0.0

static var _salas = null
static var _mats := {}
static var _shaders := {}

static func salas() -> Dictionary:
	if _salas == null:
		_salas = D.cargar("salas")
	return _salas

# ---------- materiales
static func _tex(n: String) -> Texture2D:
	var r = "res://datos/texturas/%s.png" % n
	if ResourceLoader.exists(r):
		return load(r)
	if not FileAccess.file_exists(r):
		return null
	var img = Image.load_from_file(r)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func material(tex: String, rugoso := 0.82) -> StandardMaterial3D:
	var k = "%s/%s" % [tex, rugoso]
	if _mats.has(k):
		return _mats[k]
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _tex(tex)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	var n = _tex(tex + "_n")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
	var e = _tex(tex + "_e")
	if e:
		m.emission_enabled = true
		m.emission_texture = e
		m.emission_energy_multiplier = 2.2
	m.roughness = rugoso
	m.metallic_specular = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[k] = m
	return m

static func shader(codigo: String) -> ShaderMaterial:
	if not _shaders.has(codigo):
		var s = Shader.new()
		s.code = codigo
		_shaders[codigo] = s
	var m = ShaderMaterial.new()
	m.shader = _shaders[codigo]
	return m

static func plano_color(c: Color, a := 1.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, a)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if a < 1:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _nodo(malla: Mesh, mat: Material, padre: Node = null, sombra := true) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(padre if padre else self).add_child(mi)
	return mi

func _llama(x: float, y: float, z: float, s: float, color = null):
	llamas.append([x, y, z, s, D.col(B.torch) if color == null else (color if color is Color else D.col(color))])

func _vela(x: float, y: float, z: float, h: float):
	G.mx("v_velas" if h > 0.5 else "v_vela", x, y, z, fmod(x * 7.3 + z * 3.1, 6.28), h / 0.87 if h > 0.5 else maxf(0.2, h / 0.87))
	_llama(x, y + h, z, 0.16)

func _antorcha(x: float, y: float, z: float, sala: int, pw: float):
	antorchas.append({"pos": Vector3(x, y, z), "sala": sala, "pw": pw})

func _sol(i: int, k: int) -> bool:
	return F.at(i, k) == -1

func _poner(m: String, x: float, z: float, ry: float, esc: float, y := 0.0, sy := 1.0):
	inst.get_or_add(m, []).append([x, y, z, ry, esc, sy])

func _planta() -> int:
	return j.planta if j != null else 1

func _piedra(k: float) -> Color:
	var c = Color(B.stone[0] / 255.0, B.stone[1] / 255.0, B.stone[2] / 255.0).srgb_to_linear() * k
	c.a = 1
	return c

# ---------- planta
func construir(gen: Gen):
	F = gen
	B = salas().biomas[F.biome]
	G = Geo.new()
	llamas = []
	inst = {}
	_estatua()
	var Q = {}
	for k in ["wall", "floor", "ceil", "bone"]:
		Q[k] = Geo.new()
	if F.out:
		_exterior(Q)
	elif B.has("kit"):
		_fortaleza(Q)
	else:
		_interior(Q)
	_fosos(Q)
	_flora()
	_colgantes()
	for m in inst:
		_instancias(m, inst[m])
	if F.out:
		_cielo()
		_paisaje()
	for k in Q:
		if Q[k].vacia():
			continue
		var tex = "%d_%s" % [F.biome, k]
		if not FileAccess.file_exists("res://datos/texturas/%s.png" % tex):
			tex = "%d_wall" % F.biome
		var rug = 0.82
		if k == "floor":
			rug = 0.55 if F.biome == 1 else (0.95 if F.out and not B.has("snow") else 0.7)
		var st = SurfaceTool.new()
		st.create_from(Q[k].malla(), 0)
		st.generate_tangents()
		_nodo(st.commit(), material(tex, rug))
	_puertas()
	for r in F.rooms:
		_nervios(r)
		for c in r.cols.duplicate():
			_columna(r, c)
		_pinchos(r)
	_antorchas_pared()
	_adornos()
	_salida()
	if not G.vacia():
		_nodo(G.malla(), material("grunge"))
	if F.biome == 1:
		_agua()
	_llamas()
	_luces()
	if not F.out:
		Ambiente.grietas(self, F, _planta())

# ---------- suelo, paredes y techo
func _quad(q, o: Vector3, a: Vector3, b: Vector3, uv: Array, c: Array):
	var P = [o, o + a, o + a + b, o + b]
	for i in [0, 1, 2, 0, 2, 3]:
		q.p.append(P[i])
		q.u.append(uv[i])
		q.c.append(Color(c[i], c[i], c[i]))

func _exterior(Q: Dictionary):
	var rio: Dictionary = F.get_meta("rio", {})
	var ruina: Dictionary = F.get_meta("ruina", {})
	var mojado = func(i, k) -> int:
		if i < 0 or k < 0 or i >= F.W or k >= F.H:
			return 0
		return 1 if rio.has(k * F.W + i) else (2 if ruina.has(k * F.W + i) else 0)
	var cerca = func(i, k, d) -> bool:
		for a in range(-d, d + 1):
			for b in range(-d, d + 1):
				if not _sol(i + a, k + b):
					return true
		return false
	for k in range(-5, F.H + 5):
		for i in range(-5, F.W + 5):
			var libre = not _sol(i, k)
			if not (libre or cerca.call(i, k, 5)):
				continue
			var x = i * T
			var z = k * T
			var c := 1.0
			if libre:
				for d in D4:
					if _sol(i + d[0], k + d[1]):
						c = 0.78
			else:
				c = 0.55 if cerca.call(i, k, 1) else 0.4
			if not (libre and F.pits.has(k * F.W + i)) and mojado.call(i, k) != 1:
				_quad(Q.floor, Vector3(x, 0, z), Vector3(0, 0, T), Vector3(T, 0, 0),
					[Vector2(i, k) * 0.5, Vector2(i, k + 1) * 0.5, Vector2(i + 1, k + 1) * 0.5, Vector2(i + 1, k) * 0.5], [c, c, c, c])
			var R = Azar.new(Azar.hash2(i * 977 + 5000, k * 131 + _planta()))
			var cx = x + T / 2
			var cz = z + T / 2
			if libre:
				for d in D4:
					var a = d[0]
					var b = d[1]
					if not _sol(i + a, k + b):
						continue
					var w2 = mojado.call(i + a, k + b)
					if w2 == 2:
						continue
					if w2 == 1:
						if R.f() < 0.45:
							_poner("roca", cx + a * (T / 2 - 0.1) + (0.0 if a else R.r(-1, 1)), cz + b * (T / 2 - 0.1) + (R.r(-1, 1) if a else 0.0), R.f() * 6, R.r(0.45, 0.8), -0.2)
						continue
					var ex = cx + a * (T / 2 + 0.2)
					var ez = cz + b * (T / 2 + 0.2)
					if B.edge == "valla":
						_poner("vallaR" if R.f() < 0.15 else "valla", ex, ez, PI / 2 if a else 0.0, 0.88)
					else:
						for o in [-0.75, 0.75]:
							_poner("roca", ex + a * 0.35 + (0.0 if a else o), ez + b * 0.35 + (o if a else 0.0), R.f() * 6, R.r(0.75, 1.35), -0.15)
				continue
			if mojado.call(i, k):
				continue
			if cerca.call(i, k, 1):
				var m: String = R.pick(B.ring)
				var arbol = m.contains("arbol") or m.contains("pino") or m.contains("nieve")
				_poner(m, cx + R.r(-0.5, 0.5), cz + R.r(-0.5, 0.5), R.f() * 6, R.r(0.85, 1.25) if arbol else R.r(0.9, 1.1))
				if arbol and B.edge == "roca":
					_poner(R.pick(B.ring), cx + R.r(-1.2, 1.2), cz + R.r(-1.2, 1.2), R.f() * 6, R.r(0.7, 1))
			elif cerca.call(i, k, 3) and R.f() < 0.75:
				var m: String = R.pick(B.far)
				if m != "cripta" or R.f() < 0.25:
					_poner(m, cx + R.r(-1, 1), cz + R.r(-1, 1), R.f() * 6, R.r(1, 1.5))

# fortaleza: piezas modulares del pack
func _fortaleza(Q: Dictionary):
	for k in F.H:
		for i in F.W:
			var id = F.at(i, k)
			if id == -1:
				continue
			var h = F.hgt[k * F.W + i]
			var x = i * T
			var z = k * T
			var cx = x + T / 2
			var cz = z + T / 2
			var sala = id < 1000
			var R = Azar.new(Azar.hash2(i * 977 + 11, k * 131 + _planta()))
			var v = R.f()
			if not F.pits.has(k * F.W + i):
				_poner("k_reja" if v < 0.07 and sala else ("k_suelo2" if v < 0.16 else "k_suelo"), cx, cz, R.i(0, 3) * PI / 2, 1.0)
			_quad(Q.ceil, Vector3(x, h, z), Vector3(T, 0, 0), Vector3(0, 0, T),
				[Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)], [0.55, 0.55, 0.55, 0.55])
			for d in D4:
				var dx = d[0]
				var dy = d[1]
				var nb = F.at(i + dx, k + dy)
				if nb != -1 and (not sala or nb < 1000):
					continue
				var ry = atan2(-dx, -dy)
				var wx = cx + dx * (T / 2 + 0.375)
				var wz = cz + dy * (T / 2 + 0.375)
				if not sala:
					_poner("k_muro", wx, wz, ry, 1.0, 0.0, 1.2)
					continue
				var al = absi(k - int(F.rooms[id].cj) if dx else i - int(F.rooms[id].ci))
				var piso = 0
				while piso * 3 < h - 0.1:
					if not (nb != -1 and piso == 0):
						var q = R.f()
						var m: String
						if piso:
							m = "k_ventana" if al == 0 or al == 3 else "k_muro"
						elif al == 2 or al == 4:
							m = "k_muro"
						else:
							m = "k_arco" if q < 0.16 else ("k_roto" if q < 0.28 else ("k_celda" if q < 0.38 else ("k_estantes" if q < 0.46 else ("k_pilastra" if q < 0.6 else "k_muro"))))
						_poner(m, wx, wz, ry, 1.0, piso * 3)
					piso += 1

func _interior(Q: Dictionary):
	var ao = func(a, b) -> float:
		var n = 0
		for d in [[a, b], [a - 1, b], [a, b - 1], [a - 1, b - 1]]:
			if _sol(d[0], d[1]):
				n += 1
		return [1.0, 0.5, 0.42, 0.4, 0.4][n]
	var lum = func(y, h) -> float:
		return 0.42 if y < 0.1 else (0.3 if y > h - 0.1 else 1.0)
	for k in F.H:
		for i in F.W:
			var id = F.at(i, k)
			if id == -1:
				continue
			var h = F.hgt[k * F.W + i]
			var x = i * T
			var z = k * T
			var c = [ao.call(i, k), ao.call(i, k + 1), ao.call(i + 1, k + 1), ao.call(i + 1, k)]
			if not F.pits.has(k * F.W + i):
				_quad(Q.floor, Vector3(x, 0, z), Vector3(0, 0, T), Vector3(T, 0, 0),
					[Vector2(i, k), Vector2(i, k + 1), Vector2(i + 1, k + 1), Vector2(i + 1, k)], c)
			_quad(Q.ceil, Vector3(x, h, z), Vector3(T, 0, 0), Vector3(0, 0, T),
				[Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)], [c[0] * 0.7, c[3] * 0.7, c[2] * 0.7, c[1] * 0.7])
			var huesos = (id < 1000 and F.rooms[id].get("bones", false)) or (F.biome == 0 and Azar.hash2(i, k) % 40 == 0)
			for d in D4:
				var dx = d[0]
				var dy = d[1]
				var nb = F.at(i + dx, k + dy)
				var nh = 0.0 if nb == -1 else F.hgt[(k + dy) * F.W + i + dx]
				if nh >= h:
					continue
				var o = Vector3(x, 0, z + T) if dx < 0 else (Vector3(x + T, 0, z) if dx > 0 else (Vector3(x, 0, z) if dy < 0 else Vector3(x + T, 0, z + T)))
				var v = Vector3(0, 0, -T) if dx < 0 else (Vector3(0, 0, T) if dx > 0 else (Vector3(T, 0, 0) if dy < 0 else Vector3(-T, 0, 0)))
				var cl = 0.55 if _sol(i + int(signf(-v.x)), k + int(signf(-v.z))) else 1.0
				var cr = 0.55 if _sol(i + int(signf(v.x)), k + int(signf(v.z))) else 1.0
				var ys = [nh]
				for y in [0.9, 2.7, h - 1.3]:
					if y > nh and y < h and not ys.has(y):
						ys.append(y)
				ys.append(h)
				ys.sort()
				for n in ys.size() - 1:
					var a: float = ys[n]
					var b: float = ys[n + 1]
					var q = Q.bone if huesos and a >= 0.9 and b <= 2.71 and nh == 0 else Q.wall
					_quad(q, Vector3(o.x, a, o.z), v, Vector3(0, b - a, 0),
						[Vector2(0, 1 - a / T), Vector2(1, 1 - a / T), Vector2(1, 1 - b / T), Vector2(0, 1 - b / T)],
						[cl * lum.call(a, h), cr * lum.call(a, h), cr * lum.call(b, h), cl * lum.call(b, h)])

# fosos: cuatro paredes que se pierden en la oscuridad y estacas al fondo (trampas.js)
func _fosos(Q: Dictionary):
	var S1 = _piedra(1.1)
	var S2 = _piedra(0.66)
	for key in F.pits:
		var i: int = key % F.W
		var k: int = key / F.W
		var x = i * T
		var z = k * T
		var cx = x + T / 2
		var cz = z + T / 2
		var R = Azar.new(key * 7 + 1)
		_quad(Q.floor, Vector3(x, -PIT_H, z), Vector3(0, 0, T), Vector3(T, 0, 0),
			[Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)], [0.16, 0.16, 0.16, 0.16])
		for d in D4:
			var dx: int = d[0]
			var dy: int = d[1]
			if F.pits.has((k + dy) * F.W + i + dx):
				continue
			var o = Vector3(x, -PIT_H, z + T) if dx < 0 else (Vector3(x + T, -PIT_H, z) if dx > 0 else (Vector3(x, -PIT_H, z) if dy < 0 else Vector3(x + T, -PIT_H, z + T)))
			var v = Vector3(0, 0, -T) if dx < 0 else (Vector3(0, 0, T) if dx > 0 else (Vector3(T, 0, 0) if dy < 0 else Vector3(-T, 0, 0)))
			_quad(Q.wall, o, v, Vector3(0, PIT_H, 0), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1.2), Vector2(0, 1.2)], [0.06, 0.06, 0.55, 0.55])
			for n in 4:   # borde de piedras sueltas
				var a = (n + 0.5) / 4.0 * T - T / 2
				G.box(0.34 if dx else 0.68, 0.13, 0.68 if dx else 0.34, S1 if n % 2 else S2,
					cx + dx * T / 2 + (0.0 if dx else a), 0.035, cz + dy * T / 2 + (a if dx else 0.0),
					0, R.r(-0.08, 0.08), 0, 1, 1, 1, 0.05)
		G.mx("x_pinchos", cx, -PIT_H, cz, R.i(0, 3) * PI / 2, 1.05)
		if R.f() < 0.7:
			G.mx("costillas", cx + R.r(-0.5, 0.5), -PIT_H + 0.5, cz + R.r(-0.5, 0.5), R.f() * 6, 0.8)

# plantas por el suelo, más densas junto a los bordes
func _flora():
	if not B.has("flora"):
		return
	for k in F.H:
		for i in F.W:
			var id = F.at(i, k)
			if id == -1 or F.pits.has(k * F.W + i):
				continue
			var R = Azar.new(Azar.hash2(i * 613 + 77, k * 389 + _planta() * 5))
			var muros = D4.filter(func(d): return _sol(i + d[0], k + d[1]))
			var borde = not muros.is_empty()
			var cols = F.rooms[id].cols if id < 1000 else []
			var dens = (1.6 if borde else 0.75) if F.out else (1.0 if borde else 0.12)
			if not F.out and id >= 1000 and not borde:
				continue
			for par in B.flora:
				var n: float = par[1] * dens
				while n > 0:
					if R.f() < n:
						var e = R.pick(muros) if not muros.is_empty() and R.f() < (0.6 if F.out else 1.0) else null
						var x: float = (i + 0.5 + (e[0] * R.r(0.25, 0.46) if e != null and e[0] != 0 else R.r(-0.48, 0.48))) * T
						var z: float = (k + 0.5 + (e[1] * R.r(0.25, 0.46) if e != null and e[1] != 0 else R.r(-0.48, 0.48))) * T
						var tapa = cols.any(func(c): return c.t != "mx" and Vector2(c.x - x, c.z - z).length() < c.r + 0.2)
						if not tapa and id < 1000:
							tapa = F.rooms[id].get("spikes", []).any(func(s): return absf(s.x - x) < 1.5 and absf(s.z - z) < 1.5)
						if not tapa:
							tapa = F.traps.any(func(t): return Vector2(t.x - x, t.z - z).length() < 1.3)
						if not tapa:
							_poner(par[0], x, z, R.f() * TAU, R.r(0.75, 1.35))
					n -= 1

# telarañas y musgo colgante en interiores
func _colgantes():
	if F.out:
		return
	for r in F.rooms:
		var R = Azar.new(int(r.id) * 71 + _planta() * 13)
		for k in range(r.y0, r.y1 + 1):
			for i in range(r.x0, r.x1 + 1):
				if F.at(i, k) != r.id:
					continue
				for d in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
					var a = d[0]
					var b = d[1]
					if B.has("webs") and F.at(i + a, k) == -1 and F.at(i, k + b) == -1 and R.f() < 0.75:
						var m = "x_tela" if R.f() < 0.5 else "x_tela2"
						var y = R.r(2.6, 3.4) if R.f() < 0.5 else r.h - 0.5
						G.mx(m, (i + 0.5 + a * 0.36) * T, y, (k + 0.5 + b * 0.36) * T, atan2(a, b) + PI / 2, R.r(1.2, 1.9))
				if B.has("moss"):
					for d in D4:
						var a = d[0]
						var b = d[1]
						if F.at(i + a, k + b) == -1 and R.f() < 0.45:
							var x = (i + 0.5 + a * 0.44 + (0.0 if a else R.r(-0.4, 0.4))) * T
							var y = R.r(2.2, r.h - 2)
							var z = (k + 0.5 + b * 0.44 + (0.0 if b else R.r(-0.4, 0.4))) * T
							G.mx("n_musgo", x, y, z, PI / 2 if a else 0.0, R.r(0.8, 1.4))

func _malla_mx(m: String) -> ArrayMesh:
	var g = Geo.new()
	if m == "roca":
		var c = _piedra(1.0)
		g.sph(0.85, c, 0, 0.35, 0, 0, 0, 0, 1.1, 1.0, 0.9, 0.28)
		g.sph(0.5, c * 0.75, 0.6, 0.2, 0.35, 0, 0, 0, 1.0, 0.9, 1.0, 0.2)
	else:
		g.mx(m)
	return g.malla()

# por zonas: lo que queda a la espalda no se dibuja
func _instancias(m: String, lista: Array):
	var malla = _malla_mx(m)
	if malla.get_surface_count() == 0:
		return
	var zonas := {}
	for q in lista:
		zonas.get_or_add(Vector2i(floori(q[0] / 30.0), floori(q[2] / 30.0)), []).append(q)
	for z in zonas:
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malla
		mm.instance_count = zonas[z].size()
		for i in zonas[z].size():
			var q = zonas[z][i]
			mm.set_instance_transform(i, Geo.matriz(q[0], q[1], q[2], 0, q[3], 0, q[4], q[4] * q[5], q[4]))
		var mi = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = material("grunge")
		if m.begins_with("n_"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ---------- puertas y rejas
func _puertas():
	var S1 = _piedra(1.1)
	var reja = Geo.new()
	reja.fija(salas().mallas.espinas if B.has("thorns") else salas().mallas.reja)
	var m_reja = reja.malla()
	for k in F.doors.size():
		var d = F.doors[k]
		var ry = atan2(d.dx, d.dy)
		var r = F.rooms[d.room]
		G.fija(salas().mallas.arco, Geo.matriz(d.x - d.dx * 0.28, 0, d.z - d.dy * 0.28, 0, ry, 0), S1)
		G.mx("calavera", d.x - d.dx * 0.42, 3.45, d.z - d.dy * 0.42, ry + PI, 1.1)
		if not (r.kind in ["altar", "chest", "shop", "evento", "estatua"]):
			var mi = _nodo(m_reja, material("grunge"))
			mi.position = Vector3(d.x + d.dx * 0.42, _y_reja(), d.z + d.dy * 0.42)
			mi.rotation.y = ry
			rejas.get_or_add(d.room, []).append(mi)
			reja_de[k] = mi

func _y_reja() -> float:
	return -3.7 if F.out else 3.65

func cerrar_sala(id: int, cerrada: bool):
	for reja in rejas.get(id, []):
		_mover_reja(reja, cerrada)

func cerrar_puerta(k: int, cerrada: bool):
	if reja_de.has(k):
		_mover_reja(reja_de[k], cerrada)

func _mover_reja(reja: Node3D, cerrada: bool):
	var tw = create_tween()
	tw.tween_property(reja, "position:y", 0.0 if cerrada else _y_reja(), 0.32 if cerrada else 0.62)

# costillas de la bóveda
func _nervios(r: Dictionary):
	if F.out or B.has("kit"):
		return
	var w = (r.x1 - r.x0 + 1) * T
	var d = (r.y1 - r.y0 + 1) * T
	var mx = (r.x0 + r.x1 + 1) / 2.0 * T
	var mz = (r.y0 + r.y1 + 1) / 2.0 * T
	for s in [-1, 1]:
		_nervio(mx, r.z + s * 4.5, 0.0, w / 2, 3.4, r.h - 0.1)
		_nervio(r.x + s * 4.5, mz, PI / 2, d / 2, 3.4, r.h - 0.1)

func _nervio(x: float, z: float, ry: float, luz: float, y0: float, y1: float):
	var S2 = _piedra(0.66)
	var f = func(s, t) -> Vector2:
		return Vector2(s * luz * pow(maxf(0.0, cos(t * PI / 2)), 0.8), y0 + (y1 - y0) * sin(t * PI / 2))
	for s in [-1, 1]:
		for k in 8:
			var a: Vector2 = f.call(s, k / 8.0)
			var b: Vector2 = f.call(s, (k + 1) / 8.0)
			var mid = (a.x + b.x) / 2
			G.box(a.distance_to(b) + 0.08, 0.3, 0.34, S2, x + mid * cos(ry), (a.y + b.y) / 2, z - mid * sin(ry), 0, ry, atan2(b.y - a.y, b.x - a.x))

# ---------- objetos de sala
func _columna(r: Dictionary, c: Dictionary):
	match c.t:
		"mx":
			if c.m == "roca":
				G.sph(1.0, _piedra(1.1), c.x, 0.4, c.z, 0, c.a, 0, 1.0, 0.9 + fmod(c.a, 1.0) * 0.5, 1.0, 0.3)
			else:
				G.mx(c.m, c.x, 0, c.z, c.a)
			if c.m == "ermita":
				_llama(c.x, 2.35, c.z, 0.22)
		"col":
			_pilar(r, c)
		"altar":
			_altar(r, c)
		"estatua":
			_pedestal(r, c)
		"shop":
			_tienda(c, r)
		"evento":
			_evento(c, r)
		"sarc":
			G.mx("p_losa", c.x, 0.1, c.z, c.a, 0.55)
			G.mx("h_ataud", c.x, 0.12, c.z, c.a, 1.0)
			for s in [-1, 1]:
				G.mx("p_columna", c.x + s * sin(c.a), 0.1, c.z + s * cos(c.a), 0, 0.5)
		"statue":
			G.mx("p_losaP", c.x, 0.1, c.z, 0, 0.6)
			G.mx("g_pilar", c.x, 0.6 - 1.6, c.z, 0, 0.4)
			G.lathe(_tunica(1.9, 0.42, 0.24), 9, _piedra(1.1), c.x, 0.6, c.z, 0.05)
			if Azar.hash2(int(c.x), 5) % 2:
				G.sph(0.22, _piedra(1.1), c.x, 2.58, c.z, 0, 0, 0, 1.0, 1.2, 1.0)
			_vela(c.x + 0.4, 0.6, c.z + 0.35, 0.2)
			_vela(c.x - 0.38, 0.6, c.z + 0.4, 0.12)
		"bones":
			var R = Azar.new(Azar.hash2(int(c.x * 9), int(c.z * 9)))
			for k in 16:
				var a = R.f() * TAU
				var q = R.f() * 0.95
				if k < 6:
					G.mx("calavera", c.x + cos(a) * q, 0.02 + (1 - q) * 0.3, c.z + sin(a) * q, R.f() * 6, R.r(0.5, 0.68))
				elif k == 6:
					G.mx("costillas", c.x + cos(a) * q * 0.5, 0, c.z + sin(a) * q * 0.5, R.f() * 6, 0.85)
				elif k >= 9:
					G.cyl(0.035, 0.035, 0.6, 5, BONE2, c.x + cos(a) * q, 0.1 + (1 - q) * 0.3, c.z + sin(a) * q, R.f() * 3, 0, 1.4)
		"stakes":
			var R = Azar.new(Azar.hash2(int(c.x * 9), int(c.z * 7)))
			G.mx("h_poste", c.x, 0, c.z, R.f() * 6, R.r(0.95, 1.15))
		"chest":
			_altar_cofre(r, c)
		"premio":
			_altar_premio(r, c)

func _pilar(r: Dictionary, c: Dictionary):
	var q = Azar.hash2(int(c.x * 3), int(c.z * 3))
	var h2 = Azar.hash2(int(c.x), int(c.z))
	if F.out:
		if B.has("thorns") and r.kind != "boss":
			G.mx("nieveG" if B.has("snow") else ("arbolG" if q % 2 else "pinoG"), c.x, 0, c.z, q % 6, 1.15)
		else:
			var hh = 2.6 + (q % 30) / 10.0
			G.cyl(c.r * 1.4, c.r * 1.6, 0.4, 8, _piedra(0.66), c.x, 0.2, c.z)
			G.cyl(c.r * 0.85, c.r, hh, 8, _piedra(1.1), c.x, hh / 2, c.z, 0, 0, (q % 10) / 90.0, 1.0, 1.0, 1.0, 0.12, 3)
			_corro(c.x, c.z, c.r * 1.7)
	elif B.has("kit"):
		var y = 0.0
		while y < c.h - 0.5:
			G.mx("k_pilar0" if y > 0 else "k_pilar", c.x, y, c.z, (h2 % 4) * PI / 2, 0.75 * (c.r / 0.65))
			y += 3
	else:
		var y = 0.0
		while y < c.h:
			G.mx("g_pilar", c.x, y, c.z, (h2 % 4) * PI / 2, c.r * 1.47)
			y += 4
		if r.kind == "boss" or h2 % 2:
			_corro(c.x, c.z, c.r * 1.7)

# perfil de las túnicas (ROBE)
func _tunica(h: float, r: float, top: float) -> Array:
	return [[r * 1.05, 0], [r * 0.9, h * 0.2], [r * 0.72, h * 0.5], [r * 0.6, h * 0.72], [r * 0.66, h * 0.86], [top, h * 0.97], [0.0, h]]

func _corro(x: float, z: float, r: float):
	for k in 3:
		_vela(x + cos(k * 2.1) * r, 0, z + sin(k * 2.1) * r, 0.15 + k * 0.1)

# lo propio de cada bioma que rodea al altar del cofre: [fondo, costados]
const TEMA := [
	[["ataud", 0.8], ["a_craneos", 1.1]], [["barriles", 0.8], ["n_seta2", 1.3]], [["a_candelabro", 1.0], ["escombro", 0.8]],
	[["tumbaA", 1.0], ["cruzA", 1.0]], [["h_poste", 0.9], ["n_seta", 1.4]], [["nieveM", 0.7], ["cruzB", 1.0]],
	[["trofeo", 1.0], ["monedas", 1.2]], [["tonel", 0.9], ["costillas", 0.9]], [["n_helecho", 1.3], ["n_seta2", 1.4]]]

# cámara del cofre: tarima de piedra del bioma, runas, velas y el cofre encima
func _altar_cofre(r: Dictionary, c: Dictionary):
	var puertas: Array = r.get("doors", [])
	var d: Dictionary = puertas[0] if not puertas.is_empty() else {"dx": 0, "dy": 1}
	var a := atan2(d.dx, d.dy)   # mirando a la puerta
	var en = func(x: float, z: float) -> Vector2:
		return Vector2(c.x + cos(a) * x + sin(a) * z, c.z - sin(a) * x + cos(a) * z)
	for q in [[1.5, 0.14, 0.66], [1.22, 0.28, 1.1], [0.95, 0.42, 0.66]]:
		G.cyl(q[0], q[0] + 0.08, 0.14, 8, _piedra(q[2]), c.x, q[1] - 0.07, c.z, 0, a + PI / 8, 0)
	cofre(r.id, c.x, c.z, 0.42, a)
	_runas(Vector3(c.x, 0.035, c.z), 2.4, D.col(B.torch), self)
	for k in 8:
		var g := k / 8.0 * TAU + PI / 8
		_vela(c.x + cos(g) * 1.85, 0, c.z + sin(g) * 1.85, 0.12 + (k % 3) * 0.09)
	var tema: Array = TEMA[F.biome]
	var sitios := [[-4.0, -4.0, 0], [4.0, -4.0, 0], [-4.3, 0.6, 1], [4.3, 0.6, 1]]
	for s in sitios:
		var p: Vector2 = en.call(s[0], s[1])
		var obj: Array = tema[s[2]]
		G.mx(obj[0], p.x, 0, p.y, a + (0.5 if s[0] < 0 else -0.5), obj[1])
		if not c.has("_dec"):
			r.cols.append({"x": p.x, "z": p.y, "r": 0.6, "t": "deco"})
	c._dec = true
	for s in [-1, 1]:
		var p: Vector2 = en.call(s * 1.9, -4.3)
		G.mx("a_candelabro", p.x, 0, p.y, a, 0.9)
		for k in 6:
			_llama(p.x + cos(k * 1.05) * 0.4, 1.93, p.y + sin(k * 1.05) * 0.4, 0.13)
	_antorcha(c.x, 2.6, c.z, r.id, 0.9)

# altar vacío con runas apagadas: al limpiar la sala aparece encima el cofre
func _altar_premio(r: Dictionary, c: Dictionary):
	var a := atan2(r.x - c.x, r.z - c.z)
	for q in [[1.3, 0.14, 0.66], [1.05, 0.28, 1.1], [0.8, 0.42, 0.66]]:
		G.cyl(q[0], q[0] + 0.08, 0.14, 8, _piedra(q[2]), c.x, q[1] - 0.07, c.z, 0, a + PI / 8, 0)
	var m := _runas(Vector3(c.x, 0.035, c.z), 2.0, D.col(B.torch), self)
	m.set_shader_parameter("on", 0.35)
	runas_premio[r.id] = m
	for k in 4:
		var g := k * PI / 2 + PI / 4 + a
		_vela(c.x + sin(g) * 1.5, 0, c.z + cos(g) * 1.5, 0.16)

# el cofre baja sobre su altar y las runas se encienden
func aparece_premio(id: int, cofre_n: Node3D):
	var y := cofre_n.position.y
	cofre_n.position.y = y + 1.6
	cofre_n.scale = Vector3.ONE * 0.05
	var tw := create_tween().set_parallel(true)
	tw.tween_property(cofre_n, "position:y", y, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(cofre_n, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var m: ShaderMaterial = runas_premio.get(id)
	if m:
		tw.tween_method(func(v: float): m.set_shader_parameter("on", v), 0.35, 1.4, 0.8)

# personajes que están de pie en su puesto (mercader, huesero, mercader oscuro)
var gente := []

func _persona(nombre: String, pos: Vector3, giro: float):
	var m: Modelo = Modelos.crear(nombre)
	m.position = pos
	m.rotation.y = giro
	add_child(m)
	gente.append([m, randf() * 3.0])

# agua de la fuente maldita: el vaso, el cuenco y cuatro chorros
func _agua_fuente(x: float, z: float):
	var sh := shader("shader_type spatial;\nrender_mode unshaded,cull_disabled,blend_mix;\nvoid fragment(){vec2 p=(UV-.5)*2.;float r=length(p);if(r>1.)discard;float o=sin(r*22.-TIME*4.)*.5+.5;float g=sin(p.x*9.+TIME*1.7)*sin(p.y*11.-TIME*1.3)*.5+.5;ALBEDO=mix(vec3(.01,.09,.05),vec3(.2,.95,.5),o*.35+g*g*.4)*1.3;ALPHA=.86;}")
	for q in [[2.0, 0.66], [0.95, 2.02]]:
		var plano := PlaneMesh.new()
		plano.size = Vector2.ONE * q[0]
		var n := _nodo(plano, sh, null, false)
		n.position = Vector3(x, q[1], z)
	for k in 4:
		var g := k * PI / 2 + PI / 4
		var chorro := Ambiente.particulas(60, Vector3(0.015, 0.02, 0.015), Color(0.4, 1.6, 0.8, 0.85), Vector3(0, -6.0, 0), 0.075, 0.5)
		chorro.randomness = 0.1
		var pm: ParticleProcessMaterial = chorro.process_material
		pm.direction = Vector3(cos(g), 0.35, sin(g))
		pm.spread = 4.0
		pm.initial_velocity_min = 1.0
		pm.initial_velocity_max = 1.15
		chorro.position = Vector3(x + cos(g) * 0.46, 2.04, z + sin(g) * 0.46)
		add_child(chorro)
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.3, 1.0, 0.55)
	luz.light_energy = 1.3
	luz.omni_range = 6.0
	luz.position = Vector3(x, 1.4, z)
	add_child(luz)

func cofre(id: int, x: float, z: float, y := 0.0, giro := 0.0) -> Node3D:
	var n = Node3D.new()
	n.position = Vector3(x, y, z)
	n.rotation.y = giro
	add_child(n)
	var a = Geo.new()
	a.fija(salas().mallas.cofre)
	_nodo(a.malla(), material("grunge"), n)
	var b = Geo.new()
	b.fija(salas().mallas.tapa)
	var tapa = _nodo(b.malla(), material("grunge"), n)
	tapa.position = Vector3(0, 0.52, -0.39)
	cofres.append({"id": id, "tapa": tapa, "k": 0.0})
	return n

func _altar(r: Dictionary, c: Dictionary):
	var S1 = _piedra(1.1)
	var S2 = _piedra(0.66)
	var ya: float = F.start.yaw
	var bx = -sin(ya)
	var bz = -cos(ya)
	var en = func(a, b) -> Vector2:
		return Vector2(c.x + bz * a + bx * b, c.z - bx * a + bz * b)
	var m = func(n, a, b, y, ry = 0.0, esc = 1.0, tinte = null):
		var at: Vector2 = en.call(a, b)
		G.mx(n, at.x, y, at.y, ya + ry, esc, tinte)
	for q in [[2.5, 0.14], [2.1, 0.28], [1.75, 0.42]]:
		G.cyl(q[0], q[0] + 0.1, 0.14, 8, S2 if q[0] > 2.2 else S1, c.x, q[1] - 0.07, c.z, 0, ya + PI / 8, 0)
	m.call("a_diosa", 0.0, 0.85, 0.95, 0.0, 1.12, 0x9a9890)
	var hd: Vector2 = en.call(0.0, 0.85)
	G.cyl(0.62, 0.78, 0.6, 8, S2, hd.x, 0.7, hd.y)
	m.call("a_mesa", 0.0, -0.25, 0.42, 0.0, 0.92)
	m.call("a_candelero", -0.72, -0.22, 1.48)
	m.call("a_candelero", 0.72, -0.22, 1.48)
	m.call("a_caliz", 0.22, -0.35, 1.47)
	m.call("a_craneos", -0.2, -0.3, 1.47, 0.3, 0.62)
	if not c.has("_dec"):   # obeliscos y candelabros del altar con colisión
		c._dec = true
		for s in [-1, 1]:
			var ob: Vector2 = en.call(s * 3.3, 1.1)
			var ca: Vector2 = en.call(s * 1.75, 0.5)
			r.cols.append({"x": ob.x, "z": ob.y, "r": 0.55, "t": "deco"})
			r.cols.append({"x": ca.x, "z": ca.y, "r": 0.35, "t": "deco"})
	for s in [-1, 1]:
		m.call("a_candelabro", s * 1.75, 0.5, 0.28, 0.0, 1.15)
		m.call("a_obelisco", s * 3.3, 1.1, 0.0, 0.0, 1.05)
		m.call("a_velas", s * 1.5, -1.1, 0.28, float(s))
		m.call("a_velas", s * 3.3, 0.35, 0.0, float(s), 1.2)
		var cd: Vector2 = en.call(s * 1.75, 0.5)
		for k in 6:
			_llama(cd.x + cos(k * 1.05) * 0.52, 2.44, cd.y + sin(k * 1.05) * 0.52, 0.15)
		for q in [[s * 0.72, -0.22, 2.12], [s * 0.95, -0.22, 1.98], [s * 0.49, -0.22, 1.98], [s * 1.5, -1.1, 0.72], [s * 3.3, 0.35, 0.55]]:
			var v: Vector2 = en.call(q[0], q[1])
			_llama(v.x, q[2], v.y, 0.17)
		var obe: Vector2 = en.call(s * 3.3, 1.1)
		_llama(obe.x, 3.25, obe.y, 0.5, 0xffd890)
	for k in 14:
		var a = k / 14.0 * TAU
		_vela(c.x + cos(a) * 2.75, 0, c.z + sin(a) * 2.75, 0.12 + (k % 4) * 0.09)
	var lz: Vector2 = en.call(0.0, -1.2)
	_antorcha(lz.x, 2.8, lz.y, r.id, 0.55)
	var h = Geo.new()
	h.tor(0.62, 0.022, TAU, 0xffffff)
	h.tor(0.72, 0.01, TAU, 0xffffff)
	halo = _nodo(h.malla(), _oro(), null, false)
	halo.position = Vector3(hd.x, 4.35, hd.y)
	halo.rotation.y = ya
	_runas(Vector3(c.x, 0.035, c.z), 3.6, Color("ffb040"), self)
	# haz de luz que baja sobre la estatua
	var cil = CylinderMesh.new()
	cil.top_radius = 0.75
	cil.bottom_radius = 1.9
	cil.height = 7
	cil.cap_top = false
	cil.cap_bottom = false
	var ray = _nodo(cil, shader("shader_type spatial;\nrender_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;\nvarying float al;\nvoid vertex(){al=VERTEX.y/7.0+0.5;}\nvoid fragment(){float f=abs(dot(normalize(NORMAL),normalize(VIEW)));float s=.6+.4*sin(UV.x*44.+TIME*.7)*sin(UV.x*17.-TIME*.4);ALBEDO=vec3(1.,.6,.17)*s*f*f*.12*smoothstep(0.,.35,al)*smoothstep(1.,.5,al);}"), null, false)
	ray.position = Vector3(hd.x, 3.6, hd.y)

func _oro() -> StandardMaterial3D:
	var m = plano_color(Color("ffc860"))
	m.emission_enabled = true
	m.emission = Color("ffc860")
	m.emission_energy_multiplier = 1.5
	return m

# círculo de runas en el suelo (RUNE_FS)
func _runas(pos: Vector3, radio: float, color: Color, padre: Node) -> ShaderMaterial:
	var q = PlaneMesh.new()
	q.size = Vector2.ONE * radio * 2
	var m = shader("""shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform vec3 c : source_color;
uniform float on = 1.0;
float L(float x,float w){return smoothstep(w,0.,abs(x));}
void fragment(){
	vec2 u=UV*2.-1.;float r=length(u),a=atan(u.y,u.x);if(r>1.)discard;
	float k=L(r-.96,.012)+L(r-.8,.01)+L(r-.5,.01);
	float b=a+TIME*.12,n=floor(b/6.28318*22.),f=fract(b/6.28318*22.)-.5,h=fract(sin(n*91.7)*437.5);
	float q=step(.83,r)*step(r,.93);float y=(r-.88)/.05;
	k+=q*(L(f-(h-.5)*.3,.05)+L(y-(h*2.-1.)*.6,.22)*step(abs(f),.28)+L(f+y*.22,.05)*step(.5,h))*.8;
	float d=a-TIME*.2;
	for(int i=0;i<2;i++){float mm=mod(d+float(i)*.5236*2.,2.0944)-1.0472;k+=L(r*cos(mm)-.4,.012)*step(r,.8);}
	ALBEDO=c*k*(.55+.25*sin(TIME*1.6+r*5.))*on*smoothstep(0.,.3,r);
}""")
	m.set_shader_parameter("c", color)
	var mi = _nodo(q, m, padre, false)
	mi.position = pos
	return m

# estatua de mejora en su sala propia
func _estatua():
	for r in F.rooms:
		if r.get("kind", "") != "estatua" or r.cols.any(func(c): return c.t == "estatua"):
			continue
		var ry = 0.0
		for d in F.doors:
			if d.room == r.id and d.to == F.exit:
				ry = atan2(d.dx, d.dy)
		r.cols.append({"x": r.x, "z": r.z, "r": 0.85, "t": "estatua", "ry": ry})

func _pedestal(r: Dictionary, c: Dictionary):
	var ry: float = c.get("ry", 0.0)
	var sx = cos(ry)
	var sz = -sin(ry)
	G.mx("p_losaP", c.x, 0.1, c.z, ry, 1.1)
	G.mx("p_losaP", c.x, 0.26, c.z, ry + PI / 4, 0.8)
	G.mx("g_pilar", c.x, 1.08 - 1.8, c.z, ry, 0.45)
	G.mx("a_diosa", c.x, 1.08, c.z, ry, 0.82, 0x9a9890)
	if not c.has("_dec"):
		c._dec = true
		for s in [-1, 1]:
			r.cols.append({"x": c.x + sx * s * 1.25, "z": c.z + sz * s * 1.25, "r": 0.3, "t": "deco"})
	for s in [-1, 1]:
		var x = c.x + sx * s * 1.25
		var z = c.z + sz * s * 1.25
		G.mx("a_candelabro", x, 0, z, ry, 0.85)
		for k in 6:
			_llama(x + cos(k * 1.05) * 0.38, 1.8, z + sin(k * 1.05) * 0.38, 0.12)
	for k in 10:
		var a = k / 10.0 * TAU
		_vela(c.x + cos(a) * 1.7, 0, c.z + sin(a) * 1.7, 0.1 + (k % 3) * 0.08)
	var h = Geo.new()
	h.tor(0.42, 0.018, TAU, 0xffffff)
	var n = _nodo(h.malla(), _oro(), null, false)
	n.position = Vector3(c.x, 3.2, c.z)
	n.rotation.y = ry
	_antorcha(c.x, 2.6, c.z, r.id, 0.4)

# puesto del mercader, con su género a la vista
func _tienda(c: Dictionary, r: Dictionary):
	var a: float = c.a
	var en = func(x, z) -> Vector2:
		return Vector2(c.x + cos(a) * x + sin(a) * z, c.z - sin(a) * x + cos(a) * z)
	var m = func(n, x, z, y = 0.0, ry = 0.0, s = 1.0, rx = 0.0, rz = 0.0):
		var at: Vector2 = en.call(x, z)
		G.mx(n, at.x, y, at.y, a + ry, s, null, rx, rz)
	var llama = func(x, z, y, s, k = null):
		var at: Vector2 = en.call(x, z)
		_llama(at.x, y, at.y, s, k)
	var vela = func(x, z, y, h):
		var at: Vector2 = en.call(x, z)
		_vela(at.x, y, at.y, h)
	var centro: Vector2 = en.call(0.0, 1.9)
	# quien atiende, detrás del género (gfx.js level.npc)
	var huesero: bool = r.get("vend", 0) == 1
	var sitio: Vector2 = en.call(0.0, -0.2 if huesero else 0.1)
	_persona("huesero" if huesero else "mercader", Vector3(sitio.x, 0.12, sitio.y), a)
	for s in [-1, 1]:
		m.call("a_candelabro", s * 3.3, 0.9)
		for k in 6:
			llama.call(s * 3.3 + cos(k * 1.05) * 0.45, 0.9 + sin(k * 1.05) * 0.45, 1.88, 0.14)
	if r.get("vend", 0) == 1:
		var Y = 0.95
		for o in [["t_mesa", 0, 0.95, 0, 0, 1], ["k_estantes", 0, -1.6, 0, 0, 1], ["t_pocR", -1.35, 0.9, Y, 0, 1.15], ["t_pocV", -1.05, 1.05, Y, 0, 1.2],
			["t_pocA", -0.75, 0.9, Y, 1, 1.15], ["t_monedas", -0.25, 0.95, Y, 0, 1], ["t_rollo", 0.4, 0.9, Y, 0.5, 1.3], ["a_craneos", 0.95, 0.95, Y, -0.3, 0.7],
			["t_bolsa", 1.4, 1.05, Y, -0.4, 1], ["ataud", -3.9, -1, 0, -0.5, 1], ["costillas", -4.3, 1.4, 0, 0.6, 1.1], ["calavera", 4.2, 1.2, 0, -0.6, 1.15],
			["tumbaA", 3.8, -1.2, 0, 0.2, 1], ["tumbaB", 3, -0.3, 0, -0.3, 1], ["a_atril", -3.2, 0.9, 0, 0.6, 1], ["t_libros", -3.2, 0.9, 1.22, 0.6, 0.8],
			["tonel", 4.5, -2.6, 0, 0.3, 1], ["cajas", -3.4, -3.2, 0, 0.2, 1], ["a_craneos", -3.6, -3.0, 1.8, 0.5, 0.8]]:
			m.call(o[0], o[1], o[2], o[3], o[4], o[5])
		vela.call(-1.6, 0.8, Y, 0.2)
		vela.call(1.65, 0.8, Y, 0.14)
	else:
		var Y = 1.12
		for o in [["t_puesto", -1.85, 0.1, 0, 0, 1], ["t_puesto", 1.85, 0.1, 0, 0, 1], ["t_pocR", -2.6, 0.3, Y, 0, 1.15], ["t_pocV", -2.3, 0.42, Y, 0, 1.2],
			["t_pocA", -2, 0.28, Y, 1, 1.15], ["t_monedas", -1.5, 0.4, Y, 0, 1], ["t_rollo", -1.2, 0.2, Y, 0.5, 1.3], ["t_libros", 1.2, 0.3, Y, 0.3, 1.2],
			["a_craneos", 1.65, 0.3, Y, -0.3, 0.7], ["t_monedas2", 2.1, 0.4, Y, 0, 1], ["t_bolsa", 2.55, 0.25, Y, -0.4, 1], ["t_armero", -3.9, -1.3, 0, 0.7, 1],
			["t_baul", 3.8, -1, 0, -0.6, 1.1], ["t_estante", 3.4, -2.6, 0.55, -0.2, 1.2], ["barril", 4.5, 0.4, 0, 0, 1], ["t_caldero", -4.4, 1.5, 0, 0, 1],
			["t_jaula", 4.3, -2.2, 0, 0.4, 1], ["cajas", 1.4, -3.2, 0, 0.2, 1], ["t_estan0", -3.1, -0.7, 1.2, 0, 1], ["t_estan1", 3.1, -0.7, 1.2, PI, 1]]:
			m.call(o[0], o[1], o[2], o[3], o[4], o[5])
		vela.call(1.02, 0.42, Y, 0.22)
		vela.call(-0.98, 0.4, Y, 0.13)
		m.call("w_mandoble", -4.1, -1.15, 0.12, 0.7, 0.95, -0.28, 0.0)
		m.call("w_hachon", -3.75, -1.2, 0.65, 0.7, 0.9, -0.28, 0.1)
		m.call("w_lanza", -3.45, -1.5, 0.6, 0.7, 0.85, -0.25, -0.1)
		llama.call(-4.4, 1.5, 0.62, 0.6, 0x50ff70)
	if not F.out:
		G.mx("t_lampara", centro.x, r.h - 2.1, centro.y, 0, 1.4)
		for k in 8:
			_llama(centro.x + cos(k * 0.785) * 0.8, r.h - 1.35, centro.y + sin(k * 0.785) * 0.8, 0.17)
	_antorcha(centro.x, 2.9, centro.y, r.id, 0.9)

func _evento(c: Dictionary, r: Dictionary):
	var ax = cos(c.a)
	var az = -sin(c.a)
	if c.ev == 0:   # altar de sangre
		G.mx("p_losaP", c.x, 0.1, c.z, c.a, 0.9)
		for s in [-1, 1]:
			G.mx("p_columna", c.x + ax * s * 0.55, 0.05, c.z + az * s * 0.55, 0, 0.6)
		G.mx("p_losa", c.x, 0.88, c.z, c.a, 0.3)
		G.mx("p_cuenco", c.x, 0.93, c.z, 0, 1.3, 0xb01818)
		for s in [-1, 1]:
			_vela(c.x + ax * s * 1.05, 0, c.z + az * s * 1.05, 0.3)
		_vela(c.x + ax * 0.5, 0.93, c.z + az * 0.5, 0.2)
		_vela(c.x - ax * 0.5, 0.93, c.z - az * 0.5, 0.14)
	elif c.ev == 1:   # fuente maldita
		G.mx("p_losaP", c.x, 0.1, c.z, 0, 1.2)
		for o in [[0, -1.2, 0.0], [0, 1.2, 0.0], [-1.2, 0, PI / 2], [1.2, 0, PI / 2]]:
			G.mx("g_vallac", c.x + o[0], 0, c.z + o[1], o[2], 0.6)
		G.mx("p_losaP", c.x, 0.5, c.z, 0, 1.05, 0x3fbf6a)
		G.mx("p_columna", c.x, 0.3, c.z, 0, 1.0)
		G.mx("p_cuenco", c.x, 1.7, c.z, 0, 1.5, 0x3fbf6a)
		_agua_fuente(c.x, c.z)
		_antorcha(c.x, 1.2, c.z, r.id, 0.3)
	else:   # mercader oscuro
		G.mx("p_mesaL", c.x, 0, c.z, c.a + PI / 2, 0.8)
		G.mx("p_cubaD", c.x + ax * 1.7, 0, c.z + az * 1.7, c.a, 0.8)
		G.mx("p_monedasM", c.x - ax * 1.3, 0, c.z - az * 1.3, 1, 0.9)
		_persona("nigromante", Vector3(c.x - sin(c.a) * 1.1, 0, c.z - cos(c.a) * 1.1), c.a)

func _pinchos(r: Dictionary):
	for s in r.get("spikes", []):
		var g = Geo.new()
		g.mx("x_pinchos", 0, 0, 0, 0, 1.0, 0xb4bcc4)
		var n = _nodo(g.malla(), material("grunge"))
		n.position = Vector3(s.x, -0.88, s.z)
		n.scale = Vector3(1.1, 0.6, 1.1)
		pinchos.append([s, n])
		G.mx("x_rejilla", s.x, -0.1, s.z, 0, 1.0)

# antorchas pegadas a la pared (o a un poste de valla al aire libre)
func _antorchas_pared():
	for t in F.torches:
		var wx = t.x + t.dx * 0.28
		var wz = t.z + t.dy * 0.28
		var ry = atan2(-t.dx, -t.dy)
		var y = 1.75
		if F.out:
			G.mx("h_valla", wx - t.dx * 0.1, 0, wz - t.dy * 0.1, ry, 1.0)
			y = 1.05
		G.mx("v_apared", wx - t.dx * 0.02, y, wz - t.dy * 0.02, ry, 1.0)
		_llama(wx - t.dx * 0.15, y + 0.36, wz - t.dy * 0.15, 0.4)
		_antorcha(wx - t.dx * 0.45, y + 0.5, wz - t.dy * 0.45, int(t.room), 1.1)

# estandartes y jaulas
func _adornos():
	for p in F.props:
		if p.t == "banner":
			var q = Azar.hash2(int(p.x * 7), int(p.z * 5)) % 4
			var m = "k_est2" if F.biome == 1 else ["k_est1", "k_est4", "k_est3", "k_est2" if B.has("kit") else "k_est1"][q]
			G.mx(m, p.x + p.dx * 0.3, 1.35, p.z + p.dy * 0.3, atan2(-p.dx, -p.dy))
			continue
		var x = p.x - p.dx * 1.1
		var z = p.z - p.dy * 1.1
		for k in 8:
			G.cyl(0.02, 0.02, 1.3, 4, RUST, x + cos(k * 0.785) * 0.36, 3.5, z + sin(k * 0.785) * 0.36)
		G.tor(0.36, 0.03, TAU, IRON, x, 2.85, z, PI / 2)
		G.tor(0.36, 0.03, TAU, IRON, x, 4.15, z, PI / 2)
		G.cone(0.4, 0.35, 8, IRON, x, 4.35, z)
		G.cyl(0.025, 0.025, maxf(0.1, p.h - 4.5), 4, IRON, x, (p.h + 4.5) / 2, z)
		G.mx("calavera", x, 2.96, z, 2, 0.45)
		G.cyl(0.03, 0.03, 0.6, 4, BONE2, x + 0.1, 2.95, z, 1.4, 0.5, 0)

# ---------- pozo de salida
func _salida():
	var ex = F.rooms[F.exit]
	var puertas = ex.get("doors", [])
	var ed = puertas[0] if not puertas.is_empty() else {"dx": 0, "dy": 1}
	for k in 18:
		var a = k / 18.0 * TAU
		G.box(0.72, 0.12, 0.5, _piedra(1.1) if k % 2 else _piedra(0.66), ex.x + cos(a) * 2.3, 0.03, ex.z + sin(a) * 2.3, 0, -a + PI / 2, 0, 1.0, 1.0, 1.0, 0.03)
	portal = Node3D.new()
	portal.position = Vector3(ex.x, 0, ex.z)
	add_child(portal)
	var color = D.col(B.torch)
	runas_pozo = _runas(Vector3(0, 0.1, 0), 2.5, color, portal)
	runas_pozo.set_shader_parameter("on", 0.0)
	# el arco sale del suelo cuando la sala queda limpia
	arco = Node3D.new()
	portal.add_child(arco)
	var g = Geo.new()
	var sc = _piedra(1.65)
	g.mx("p_anillo", 0, -0.25, 0, PI / 2, 1.06, sc)
	for s in [-1, 1]:
		g.mx("a_obelisco", s * 2.75, 0, 0.1, 0, 1.0, sc)
		g.mx("a_craneos", s * 1.7, 0, 0.75, -s * 0.4, 1.15)
		g.mx("a_craneos", s * 1.7, 0, -0.75, PI + s * 0.4, 1.15)
		g.mx("a_velas", s * 2.2, 0, 0.8, s, 0.9)
	_nodo(g.malla(), material("grunge"), arco)
	arco.rotation.y = atan2(ed.dx, ed.dy)
	arco.position.y = -5
	arco.visible = false
	var q = QuadMesh.new()
	q.size = Vector2(3.0, 3.64)
	var m = shader("""shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 c : source_color;
void fragment(){
	vec2 u=UV*2.-1.;float r=length(u),a=atan(u.y,u.x);if(r>1.)discard;
	float s=sin(a*3.+log(r+.03)*6.+TIME*2.4)*.5+.5;s*=sin(a*5.-log(r+.03)*4.+TIME*1.4)*.5+.5;
	float st=step(.985,fract(sin(dot(floor(vec2(a*14.,log(r+.03)*9.+TIME*3.)),vec2(12.9,78.2)))*43758.5));
	ALBEDO=mix(vec3(.01,.004,.02),c,smoothstep(.05,.9,r))*(.3+s*2.8)+c*pow(r,7.)*3.2+vec3(1.)*st*smoothstep(.15,.5,r)*1.4;
}""")
	m.set_shader_parameter("c", color)
	var sw = _nodo(q, m, arco, false)
	sw.position = Vector3(0, 1.98, 0)
	var cr = Geo.new()
	cr.mx("cristal")
	var cm = cr.malla()
	var brillo = plano_color(color)
	gemas = []
	for k in 6:
		var n = _nodo(cm, brillo, arco, false)
		n.scale = Vector3.ONE * (0.13 + (k % 3) * 0.05)
		gemas.append(n)

func abrir_pozo():
	pozo_abierto = true

func _agua():
	var q = PlaneMesh.new()
	q.size = Vector2(F.W, F.H) * T
	var m = plano_color(Color("0c2a28"), 0.6)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.roughness = 0.12
	var n = _nodo(q, m, null, false)
	n.position = Vector3(F.W * T / 2, 0.16, F.H * T / 2)

# ---------- llamas: un resplandor y una lengua de fuego por cada una (makeFlames)
func _llamas():
	if llamas.is_empty():
		return
	var m = shader("""shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;
varying vec4 c;
varying float lejos;
void vertex(){
	c=INSTANCE_CUSTOM;
	float tam=length(MODEL_MATRIX[0].xyz);
	vec3 centro=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.)).xyz;
	float L=length(centro);
	centro*=1.-min(tam*.3,L*.5)/max(L,.001);
	lejos=L;
	POSITION=PROJECTION_MATRIX*vec4(centro+vec3(VERTEX.xy*tam,0.),1.);
}
void fragment(){
	vec2 p=UV-.5;p.y=-p.y;float ph=fract(c.a)*40.;
	float f=exp(-pow(lejos*.04,2.));
	vec3 base=pow(c.rgb,vec3(2.2));
	vec3 col;
	if(c.a<1.5){float d=length(p)*2.;float a=max(0.,1.-d);col=base*a*a*(.2+.04*sin(TIME*9.+ph));}
	else{
		float y=p.y+.42;float w=sin(TIME*11.+ph+y*9.)*.07*y+sin(TIME*23.+ph*2.)*.03*y;
		float r=.27*sqrt(max(0.,y*2.2))*max(0.,1.-y*(1.12+.12*sin(TIME*13.+ph)));
		float d=abs(p.x+w)/max(r,.001);if(d>1.||y<0.)discard;
		col=mix(base*1.5+vec3(.9,.7,.35),base*1.6,smoothstep(.1,.9,d+y*.5))*1.7;
	}
	ALBEDO=col*f;
}""")
	var q = QuadMesh.new()
	q.size = Vector2.ONE
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = llamas.size() * 2
	for i in llamas.size():
		var f = llamas[i]
		var fase = fmod(i * 0.37, 1.0)
		var c: Color = f[4]
		for k in 2:
			var tam: float = f[3] if k == 0 else f[3] * 5.5
			mm.set_instance_transform(i * 2 + k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * tam), Vector3(f[0], f[1] + f[3] * (0.18 if k == 0 else 0.1), f[2])))
			mm.set_instance_custom_data(i * 2 + k, Color(c.r, c.g, c.b, fase + (2.0 if k == 0 else 0.0)))
	var mi = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------- cielo y montañas (skyMesh y buildLand)
func _cielo():
	var m = shader("""shader_type spatial;
render_mode unshaded,cull_front,fog_disabled,depth_draw_never;
uniform vec3 a;uniform vec3 b;
varying vec3 d;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+vec2(1.,1.)),f.x),f.y);}
void vertex(){d=VERTEX;}
void fragment(){
	vec3 v=normalize(d);float y=max(v.y,0.);vec3 c=mix(b*1.35+a*.35,a,smoothstep(0.,.42,y));
	vec2 p=v.xz/(y+.22)*1.6+TIME*.012;float k=n(p)*.5+n(p*2.1)*.3+n(p*4.3)*.2;k=smoothstep(.42,.8,k);
	vec3 mo=normalize(vec3(.5,.52,-.6));float g=dot(v,mo);float disc=smoothstep(.9978,.9983,g);float cr=n(v.xy*26.)*.35;
	vec2 sp=v.xz/(y+.2)*62.,s=floor(sp);float st=step(.993,h(s))*smoothstep(0.,.25,y)*smoothstep(.34,.05,length(fract(sp)-.5))*(.5+.5*h(s+3.))*(.75+.25*sin(TIME*2.+h(s)*40.));
	c+=vec3(.9,.95,1.)*(disc*(1.5-cr)+pow(max(g,0.),90.)*.2+st*.7)*(1.-k*.8);c=mix(c,a*1.5+b*.4,k*.5*smoothstep(0.,.25,y));
	ALBEDO=c*.62;
}""")
	var a = D.col(B.sky).srgb_to_linear()
	var b = D.col(B.fog).srgb_to_linear()
	m.set_shader_parameter("a", Vector3(a.r, a.g, a.b))
	m.set_shader_parameter("b", Vector3(b.r, b.g, b.b))
	var e = SphereMesh.new()
	e.radius = 80
	e.height = 160
	m.render_priority = -10
	cielo = _nodo(e, m, null, false)
	cielo.extra_cull_margin = 200

func _paisaje():
	if not B.has("mt"):
		return
	var R = Azar.new((F.W * 131 + F.H) % 9973 + _planta() * 31)
	tierra = Node3D.new()
	add_child(tierra)
	var cerca = D.col(B.mt[1])
	var lejos = D.col(B.mt[0])
	var hz = D.col(B.sky).lerp(D.col(B.fog), 0.45)
	var capas = [[72, 22, 22, 36, 0.62], [66, 24, 13, 22, 0.82], [58, 22, 6, 12, 1.0]]
	var cordillera = func(nombre: String, color: Color, al: float, lista: Array):
		var m = shader("""shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform vec3 hz : source_color;uniform vec3 t : source_color;uniform float al;
varying float h;varying vec3 nm;
void vertex(){vec4 w=MODEL_MATRIX*vec4(VERTEX,1.);h=(w.y-CAMERA_POSITION_WORLD.y)/24.;nm=normalize(mat3(MODEL_MATRIX)*NORMAL);}
void fragment(){
	vec3 n=normalize(nm);float l=max(0.,dot(n,normalize(vec3(.62,.45,-.64))));
	vec3 k=t*(.55+.6*n.y+.45*l);
	ALBEDO=mix(hz,k,clamp(h*2.2+.25,0.,1.)*al);
}""")
		m.set_shader_parameter("hz", hz)
		m.set_shader_parameter("t", color)
		m.set_shader_parameter("al", al)
		var g = Geo.new()
		g.mx(nombre)
		var malla = g.malla()
		for t in lista:
			var n = _nodo(malla, m, tierra, false)
			n.transform = t
			n.extra_cull_margin = 100
	for q in capas.size():
		var c = capas[q]
		var por := {}
		for i in c[1]:
			var a = (i + R.f() * 0.8) / c[1] * TAU
			var h = R.r(c[2], c[3]) * (1.35 if q == 0 and R.f() < 0.25 else 1.0)
			var k = "m_nieve" if B.has("snowm") and q < 2 else "m_pico%d" % R.i(0, 3)
			var rr = c[0] + R.r(-3, 3)
			var giro = R.f() * TAU
			var ancho = R.r(0.75, 1.25)
			por.get_or_add(k, []).append(Geo.matriz(cos(a) * rr, -2.5, sin(a) * rr, 0, giro, 0, h * ancho, h, h * ancho))
		for k in por:
			cordillera.call(k, lejos.lerp(cerca, q / 2.0), c[4], por[k])
	if B.has("ruin") or R.f() < 0.6:
		var a = R.f() * TAU
		cordillera.call("m_cat", cerca * 0.75, 1.0, [Geo.matriz(cos(a) * 55, 4, sin(a) * 55, 0, -a + R.r(-0.5, 0.5), 0, 22.0)])

# ---------- luces: las antorchas más cercanas y el foco de la sala
func _luces():
	luces = []
	for i in 6:
		var l = OmniLight3D.new()
		l.light_color = D.col(B.torch)
		l.omni_range = 15
		l.omni_attenuation = 1.7
		l.light_energy = 0
		l.light_cull_mask = 1
		add_child(l)
		luces.append({"l": l, "t": null, "nx": null, "k": 0.0})
	clave = SpotLight3D.new()
	clave.light_color = D.col(B.key)
	clave.spot_range = 40
	clave.spot_attenuation = 1.5
	clave.light_energy = 0
	clave.light_cull_mask = 1
	clave.shadow_enabled = true
	add_child(clave)
	if F.out:
		var luna = DirectionalLight3D.new()
		luna.light_color = D.col(B.key)
		luna.light_energy = 0.48
		add_child(luna)
		luna.look_at_from_position(Vector3.ZERO, Vector3(-5, -5.2, 6))

func _process(dt):
	var ahora := Time.get_ticks_msec() / 1000.0
	for p in gente:
		p[0].animar("idle", ahora + p[1], true)
	if F == null or portal == null:
		return
	tiempo += dt
	var cam = get_viewport().get_camera_3d()
	if cam == null:
		return
	var p = cam.global_position
	var sala = F.cell_at(p.x, p.z)
	if cielo:
		cielo.position = p
	if tierra:
		tierra.position = Vector3(p.x, 0, p.z)
	if halo:
		halo.rotation.z = tiempo * 0.25
	if j != null:   # cofres que se abren
		for c in cofres:
			var abierta = j.botin.cofres.any(func(o): return o.id == c.id and o.open)
			c.k = lerpf(c.k, 1.0 if abierta else 0.0, 1 - exp(-dt * 5))
			c.tapa.rotation.x = -c.k * 1.9
	abierto = lerpf(abierto, 1.0 if pozo_abierto else 0.0, minf(1.0, dt * 2))
	runas_pozo.set_shader_parameter("on", abierto)
	arco.visible = abierto > 0.02
	arco.position.y = -4.6 * pow(1 - minf(1.0, abierto * 1.15), 2)
	for i in gemas.size():
		var a = tiempo * 0.7 + i / 6.0 * TAU
		gemas[i].position = Vector3(cos(a) * 2.25, 2 + sin(a) * 2.15, sin(tiempo * 1.3 + i) * 0.3)
		gemas[i].rotation = Vector3(a, tiempo, 0)
	_tick_luces(dt, p, sala)

func _tick_luces(dt: float, p: Vector3, sala: int):
	t_luz -= dt
	if t_luz <= 0:
		t_luz = 0.25
		var orden = antorchas.duplicate()
		var peso = func(t): return Vector2(t.pos.x - p.x, t.pos.z - p.z).length() - (8.0 if t.sala == sala else 0.0)
		orden.sort_custom(func(a, b): return peso.call(a) < peso.call(b))
		var cerca = orden.slice(0, luces.size())
		var libres = cerca.filter(func(t): return not luces.any(func(l): return is_same(l.t, t) or is_same(l.nx, t)))
		for l in luces:
			if not cerca.any(func(t): return is_same(t, l.t)) and not libres.is_empty():
				l.nx = libres.pop_front()
	for i in luces.size():
		var l = luces[i]
		if l.nx != null:
			l.k -= dt * 5
			if l.k <= 0 or l.t == null:
				l.t = l.nx
				l.nx = null
				l.k = 0.0
				l.l.position = l.t.pos
		else:
			l.k = minf(1.0, l.k + dt * 4)
		l.l.light_energy = 0.0 if l.t == null else maxf(0.0, l.k) * 10.8 * l.t.pw * (1 + 0.13 * sin(tiempo * 11 + i * 9) + 0.09 * sin(tiempo * 23.7 + i * 4))
	if sala >= 0 and sala < 1000:
		var r = F.rooms[sala]
		if sala_clave != sala:
			sala_clave = sala
			var pos = Vector3(r.x + (9.0 if F.out else 2.5), 18.0 if F.out else r.get("h", 6.0) - 0.35, r.z - (10.0 if F.out else -1.6))
			clave.look_at_from_position(pos, Vector3(r.x - 0.5, 0, r.z - 0.5))
			clave.spot_angle = 49 if F.out else 66
			clave.light_energy = 0
	var meta = 197.0 if F.out else (95.0 if sala_clave != null and F.rooms[sala_clave].get("kind", "") == "boss" else 38.0)
	clave.light_energy = lerpf(clave.light_energy, meta, minf(1.0, dt * 2))
