extends Node3D
# Port de manos.js: brazos articulados, cómo se sujeta cada arma y cómo se mueve al atacar.
# Espacio de la cámara: x derecha, y arriba, -z delante. Una postura es {p, q, el}.
const HS := 1.24
const EL_DEF := [0.46, -0.78, -0.22]
const SPIN_T := 0.58
const LEAP_T := 0.78
const COMUN := """
render_mode unshaded, cull_disabled%s;
uniform mat4 antebrazo = mat4(1.0);
uniform vec3 brillo : source_color = vec3(0.0);
uniform float metal = 0.0;
varying vec3 n;
void vertex() {
	float w = UV2.x;
	VERTEX = mix(VERTEX, (antebrazo * vec4(VERTEX, 1.0)).xyz, w);
	NORMAL = normalize(mix(NORMAL, mat3(antebrazo) * NORMAL, w));
	n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// objetivo de 62 grados propio y por delante del mundo, como la escena aparte del original
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.xy *= 1.3965;
	POSITION.z = mix(POSITION.z, POSITION.w, 0.9);
}
void fragment() {
	vec3 nn = normalize(FRONT_FACING ? n : -n);
	vec3 L = normalize(vec3(-0.7, 1.0, 0.8));
	float d = max(dot(nn, L), 0.0);
	float s = pow(max(dot(nn, normalize(L + VIEW)), 0.0), 30.0) * metal;
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (vec3(0.45, 0.42, 0.45) + vec3(1.0, 0.82, 0.62) * d * 1.05) + vec3(s) * 0.12 + brillo;
}
"""
const ESTELA := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_test_disabled, depth_draw_never;
uniform float p = 2.0;
uniform float d = 1.0;
uniform vec3 c : source_color = vec3(1.0);
void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.xy *= 1.3965;
}
void fragment() {
	float x = d > 0.0 ? UV.x : 1.0 - UV.x;
	float k = p * 1.5 - x;
	float a = smoothstep(0.0, 0.04, k) * smoothstep(0.62, 0.0, k) * pow(UV.y, 2.2) * smoothstep(1.0, 0.93, UV.y);
	ALBEDO = c * a * 1.05;
}
"""
const FOCOS = preload("res://scripts/focos.gd")
const Modelos = preload("res://scripts/modelos.gd")
const Magia = preload("res://scripts/magia.gd")
const Aspecto = preload("res://scripts/aspecto.gd")
const Roca = preload("res://scripts/roca.gd")
var magia: Node3D
var craneos := []    # [mano][0 = grande, 1 y 2 = en órbita]
var j
var datos := {}
var foco: MeshInstance3D
var foco2: MeshInstance3D    # la mano izquierda
var sombreador: Shader
var cache := {}
var brazos := []      # [derecho, izquierdo]
var arma: MeshInstance3D
var otra: MeshInstance3D
var escudo: MeshInstance3D
var orbes := []
var estela: MeshInstance3D
var bob := 0.0
var suave := {}
var sosten := 0.0     # rayo y escarcha: las dos manos siguen delante
var escudo_s := {}
var ultima := ""
var cintas := []      # estelas que siguen a la cabeza del arma
var paginas: Node3D
var pag_t := 0.0
var pag_v := 0.0
var rocas := []
var coraza := []     # rocas de armadura al canalizar la piedra
const CORAZA := [[-0.86, 0.78], [0.86, 0.78], [-0.69, -0.72], [0.69, -0.72], [-0.92, 0.37], [0.92, 0.37], [-0.84, -0.12], [0.84, -0.12], [-0.48, 0.52], [0.48, 0.52], [-0.53, -0.42], [0.53, -0.42], [-0.13, 0.32], [0.16, -0.3], [-0.16, -0.05], [0.2, 0.1]]
var nucleo: MeshInstance3D
var vuelta_t := -1.0
var lanzada := false
var barridos := []    # círculos de luz del giro y del salto, en el mundo
var antes_giro := false
var antes_salto := false
const ESTB := {"maza": [0.42, "ffd890"], "martillo": [0.45, "ffe27a"], "garrote": [0.5, "fff0d0"], "hachas": [0.4, "ffc080"]}
const CINTA := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_test_disabled, depth_draw_never;
void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.xy *= 1.3965;
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""
const BARRIDO := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float p = 0.0;
uniform float f = 1.0;
uniform vec3 c : source_color = vec3(1.0);
void fragment() {
	float k = p - UV.x;
	float a = step(0.0, k) * (smoothstep(1.05, 0.0, k) * 0.75 + smoothstep(0.06, 0.0, k) * 1.6) * (pow(UV.y, 3.0) + 0.14 * UV.y) * smoothstep(1.0, 0.965, UV.y);
	ALBEDO = c * a * f * 1.5;
}
"""

func _init(juego):
	j = juego

func _ready():
	datos = D.cargar("manos")
	sombreador = Shader.new()
	sombreador.code = "shader_type spatial;\n" + (COMUN % "")
	for izq in [false, true]:
		var mano = _nodo()
		var manga = _nodo()
		brazos.append({"mano": mano, "manga": manga, "izq": izq, "k": "", "pose": "grip"})
	arma = _nodo()
	otra = _nodo()
	foco = _nodo()
	foco.visible = false
	foco2 = _nodo()
	foco2.visible = false
	escudo = _nodo()
	for i in 2:
		var o = MeshInstance3D.new()
		var s = SphereMesh.new()
		s.radius = 0.035
		s.height = 0.07
		o.mesh = s
		var m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		o.material_override = m
		add_child(o)
		orbes.append(o)
	_crear_estela()
	_crear_extras()
	magia = Magia.new()
	add_child(magia)
	for i in 2:
		var grupo := []
		for k in 3:
			var n = _nodo()
			n.mesh = Modelos.mx("craneoQ")
			n.material_override.set_shader_parameter("brillo", Color(0.05, 0.2, 0.07))
			n.visible = false
			grupo.append(n)
		craneos.append(grupo)

func _nodo() -> MeshInstance3D:
	var i = MeshInstance3D.new()
	var m = ShaderMaterial.new()
	m.shader = sombreador
	i.material_override = m
	i.extra_cull_margin = 4.0
	add_child(i)
	return i

# ---------- mallas
func _malla(d) -> ArrayMesh:
	var p = Marshalls.base64_to_raw(d.p).to_float32_array()
	var c = Marshalls.base64_to_raw(d.c)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for t in p.size() / 9:
		for v in [t * 3, t * 3 + 2, t * 3 + 1]:
			st.set_color(Color8(c[v * 3], c[v * 3 + 1], c[v * 3 + 2]))
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(Vector3(p[v * 3], p[v * 3 + 1], p[v * 3 + 2]))
	st.generate_normals()
	return st.commit()

func _guardada(k: String, d) -> ArrayMesh:
	if not cache.has(k):
		cache[k] = _malla(d)
	return cache[k]

# piel y traje elegidos: se rehacen manos y mangas con sus colores
var _aspecto := [0, 0]

func vestir(_cls: int, v: Array):
	if v == _aspecto:
		return
	_aspecto = v.duplicate()
	cache.clear()
	for a in brazos:
		a.k = ""

func _manga(clase: int) -> ArrayMesh:
	var k := "manga%d" % clase
	if not cache.has(k):
		var d: Dictionary = datos.mangas[clase].duplicate()
		var L = datos.aspecto[clase]
		var c := Marshalls.base64_to_raw(d.c)
		var carne := D.col(L.hand)
		for i in c.size() / 3:
			var col := Color8(c[i * 3], c[i * 3 + 1], c[i * 3 + 2])
			if L.has("bare") and _aspecto[0] > 0 and Vector3(col.r - carne.r, col.g - carne.g, col.b - carne.b).length() < 0.24:
				col = Aspecto.PIELES[_aspecto[0]]
			else:
				col = Aspecto.tenir(col, clase, _aspecto[1])
			c[i * 3] = col.r8
			c[i * 3 + 1] = col.g8
			c[i * 3 + 2] = col.b8
		d.c = Marshalls.raw_to_base64(c)
		cache[k] = _malla(d)
	return cache[k]

# handGeoFor: malla de la mano con su color por clase; UV2.x es el peso del antebrazo
func _mano(pose: String, izq: bool, clase: int) -> ArrayMesh:
	var k = "mano:%s:%s:%d" % [pose, izq, clase]
	if cache.has(k):
		return cache[k]
	var H = datos.manos
	var P = H.poses[pose]
	var q = Marshalls.base64_to_raw(P.p)
	var f = Marshalls.base64_to_raw(H.f)
	var l = Marshalls.base64_to_raw(H.l)
	var fg = Marshalls.base64_to_raw(H.fg)
	var ix = Marshalls.base64_to_raw(H.i)
	var sx = -1.0 if izq else 1.0
	var L = datos.aspecto[clase]
	var a = D.col(L.hand)
	var b = D.col(L.fin)
	var c = D.col(L.hand if L.has("bare") else L.sleeve)
	if _aspecto[0] > 0:   # con un tono de piel elegido, las manos van desnudas de ese color
		a = Aspecto.PIELES[_aspecto[0]]
		b = a
		c = a if L.has("bare") else Aspecto.tenir(c, clase, _aspecto[1])
	else:
		c = Aspecto.tenir(c, clase, _aspecto[1])
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in int(H.n):
		var x = q.decode_s16(i * 6) / 32767.0 * P.s * sx
		var y = q.decode_s16(i * 6 + 2) / 32767.0 * P.s
		var z = q.decode_s16(i * 6 + 4) / 32767.0 * P.s
		var t = (z - P.w[2]) / (P.e[2] - P.w[2])
		if t > 0:
			var kk = lerpf(1.0, 0.74, clampf(t * 2.5, 0, 1))
			var cx = (P.w[0] + (P.e[0] - P.w[0]) * t) * sx
			var cy = P.w[1] + (P.e[1] - P.w[1]) * t
			x = cx + (x - cx) * kk
			y = cy + (y - cy) * kk
		var w = f[i] / 255.0
		var o: Color = a.lerp(b, clampf(fg[i] / 255.0 * 1.2, 0, 1))
		if w > 0.55:
			o = o.lerp(c, clampf((w - 0.8) * 6, 0, 1))
		var v = (l[i] / 255.0 - 0.82) * 1.6 + 1.0
		st.set_color(Color(clampf(o.r * v, 0, 1), clampf(o.g * v, 0, 1), clampf(o.b * v, 0, 1)))
		st.set_uv2(Vector2(w, 0))
		st.add_vertex(Vector3(x, y, z))
	for t in ix.size() / 6:
		var i0 = ix.decode_u16(t * 6)
		var i1 = ix.decode_u16(t * 6 + 2)
		var i2 = ix.decode_u16(t * 6 + 4)
		if izq:
			var tmp = i0
			i0 = i1
			i1 = tmp
		st.add_index(i0)
		st.add_index(i2)
		st.add_index(i1)
	st.generate_normals()
	cache[k] = st.commit()
	return cache[k]

func _crear_estela():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = 24
	for i in n:
		for par in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var t = float(i + par[0]) / n
			var w = -1.25 + t * 2.5
			var r = 1.02 if par[1] else 0.5
			st.set_uv(Vector2(t, par[1]))
			st.add_vertex(Vector3(sin(w) * r, 0, -cos(w) * r))
	estela = MeshInstance3D.new()
	estela.mesh = st.commit()
	var m = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = ESTELA
	estela.material_override = m
	estela.extra_cull_margin = 4.0
	add_child(estela)

# ---------- posturas
static func _v(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func qof(u, e) -> Quaternion:
	var va = _v(u).normalized()
	var vb = -_v(e)
	vb = (vb - va * vb.dot(va)).normalized()
	return Basis(va.cross(vb), va, vb).orthonormalized().get_rotation_quaternion()

static func K(p, u, e, el = EL_DEF) -> Dictionary:
	return {"p": _v(p), "q": qof(u, e), "el": _v(el)}

static func mir(k) -> Dictionary:
	var q: Quaternion = k.q
	return {"p": Vector3(-k.p.x, k.p.y, k.p.z), "q": Quaternion(q.x, -q.y, -q.z, q.w), "el": Vector3(-k.el.x, k.el.y, k.el.z)}

static func mixk(a, b, t: float) -> Dictionary:
	return {"p": a.p.lerp(b.p, t), "q": a.q.slerp(b.q, t), "el": a.el.lerp(b.el, t)}

static func recorre(tr: Array, t: float) -> Dictionary:
	if t <= tr[0][0]:
		return tr[0][1]
	for i in range(1, tr.size()):
		if t < tr[i][0]:
			var k: float = (t - tr[i - 1][0]) / (tr[i][0] - tr[i - 1][0])
			match tr[i][2] if tr[i].size() > 2 else "":
				"lin": pass
				"in": k = k * k
				"out": k = 1 - (1 - k) * (1 - k)
				_: k = k * k * (3 - 2 * k)
			return mixk(tr[i - 1][1], tr[i][1], k)
	return tr[-1][1]

static func corte(r, w, m, f) -> Array:
	return [[0.0, r], [0.24, w, "out"], [0.42, m, "in"], [0.6, f, "out"], [0.72, f], [1.0, r]]

static func cortes(r, dos := false, largo := false) -> Array:
	if largo:
		return [
			corte(r, K([0.42, -0.2, -0.56], [-0.35, 0.88, -0.2], [-0.4, 0.1, -0.9]), K([0.2, -0.25, -0.64], [-0.6, 0.5, -0.62], [-0.35, -0.4, -0.85]), K([0.02, -0.33, -0.62], [-0.95, 0.05, -0.3], [-0.1, -0.3, -0.95], [0.34, -0.56, -0.06])),
			corte(r, K([0.12, -0.3, -0.6], [-0.95, 0.28, 0.02], [0.1, 0.2, -0.97]), K([0.26, -0.24, -0.66], [-0.3, 0.62, -0.72], [0.2, -0.55, -0.8]), K([0.4, -0.26, -0.58], [0.22, 0.8, -0.55], [0.25, -0.4, -0.88])),
		]
	var d = Vector3(-0.05, 0.03, 0) if dos else Vector3.ZERO
	var k = func(p, u, e, el = EL_DEF): return K([p[0] + d.x, p[1] + d.y, p[2] + d.z], u, e, el)
	return [
		corte(r, k.call([0.38, 0.04, -0.52], [0.6, 0.78, 0.1], [-0.35, 0.15, -0.92]), k.call([0.12, -0.1, -0.68], [-0.3, 0.72, -0.62], [-0.6, -0.45, -0.66]), k.call([-0.16, -0.25, -0.58], [-0.9, 0.12, -0.42], [-0.3, -0.4, -0.86], [0.3, -0.56, -0.08])),
		corte(r, k.call([-0.12, 0.0, -0.52], [-0.7, 0.7, 0.1], [0.25, 0.1, -0.96], [0.25, -0.55, -0.1]), k.call([0.14, -0.1, -0.68], [0.15, 0.74, -0.65], [0.3, -0.6, -0.74]), k.call([0.4, -0.25, -0.57], [0.85, 0.2, -0.48], [0.2, -0.5, -0.84])),
	]

static func hachazo(r, dos := false, largo := false) -> Array:
	if largo:
		return corte(r, K([0.36, -0.19, -0.56], [-0.3, 0.92, -0.2], [-0.1, 0.3, -0.95]), K([0.24, -0.25, -0.64], [-0.3, 0.6, -0.74], [0, -0.7, -0.7]), K([0.22, -0.33, -0.62], [-0.32, 0.14, -0.94], [0, -0.6, -0.8]))
	var x = 0.07 if dos else 0.2
	return corte(r, K([x + 0.05, 0.14, -0.48], [0.08, 0.8, 0.6], [0, 0.5, -0.85]), K([x, -0.02, -0.68], [-0.02, 0.6, -0.8], [0, -0.8, -0.6]), K([x, -0.24, -0.64], [-0.05, 0.2, -0.97], [0, -0.75, -0.65]))

static func estocada(r, z := 0.34) -> Array:
	var b = {"p": r.p + Vector3(0.05, -0.01, 0.12), "q": r.q, "el": r.el}
	var f = K([0.1, -0.13, r.p.z - z], [-0.03, 0.08, -1], [-0.95, 0.3, 0], [0.5, -0.5, -0.06])
	return [[0.0, r], [0.22, b, "out"], [0.4, f, "in"], [0.56, f], [1.0, r]]

static func siega(r) -> Array:
	var k = func(p, u, el): return K(p, u, [0, -0.86, 0.5], el)
	return [[0.0, r],
		[0.3, k.call([0.34, -0.24, -0.36], [0.86, 0.32, -0.3], [0.52, -0.55, 0.02]), "out"],
		[0.4, k.call([0.26, -0.32, -0.48], [0.58, 0.28, -0.76], [0.5, -0.6, -0.06]), "in"],
		[0.48, k.call([0.1, -0.36, -0.52], [0, 0.26, -0.97], [0.42, -0.66, -0.12]), "lin"],
		[0.56, k.call([-0.08, -0.35, -0.46], [-0.6, 0.26, -0.75], [0.3, -0.7, -0.14]), "lin"],
		[0.66, k.call([-0.06, -0.3, -0.44], [-0.8, 0.28, -0.52], [0.24, -0.72, -0.12]), "out"],
		[0.78, k.call([-0.06, -0.3, -0.44], [-0.8, 0.28, -0.52], [0.24, -0.72, -0.12])], [1.0, r]]

static func lanzar2(r) -> Array:
	var w = K([0.42, 0.12, -0.32], [0.12, 0.62, 0.78], [-0.18, 0.9, -0.36], [0.44, -0.42, -0.08])
	var f = K([0.16, -0.14, -0.68], [-0.1, 0.6, -0.8], [-0.3, 0.5, -0.82], [0.42, -0.5, -0.36])
	var d = K([0.12, -0.42, -0.56], [-0.2, 0.2, -0.96], [-0.3, 0.3, -0.9], [0.36, -0.72, -0.22])
	return [[0.0, r], [0.3, w, "out"], [0.44, f, "in"], [0.58, d], [0.8, d], [1.0, r]]

static func lanzar(r) -> Array:
	var w = K([0.33, 0.06, -0.3], [0.1, 0.7, 0.7], [0, 0.6, -0.8])
	var f = K([0.1, -0.12, -0.72], [0, -0.15, -0.98], [0, -0.98, 0.2])
	var d = K([0.3, -0.62, -0.4], [0, 0.6, -0.8], [0, -0.8, -0.6])
	return [[0.0, r], [0.26, w, "out"], [0.42, f, "in"], [0.55, f], [0.74, d], [1.0, r]]

static func empujon(r, f) -> Array:
	return [[0.0, r], [0.32, f, "out"], [0.55, f], [1.0, r]]

# las pistas de ataque de cada arma (initVM)
func _pistas(b: String, H: Dictionary, r: Dictionary) -> Array:
	var largo = H.get("h2", -99.0) > H.get("h", 0.0) and H.has("h2")
	if b == "jabalinas":
		var bk = {"p": r.p + Vector3(0.1, 0.2, 0.34), "q": r.q, "el": r.el}
		var f = {"p": r.p + Vector3(-0.06, 0.04, -0.7), "q": r.q, "el": r.el}
		return [[[0.0, r], [0.32, bk, "out"], [0.48, f, "in"], [0.6, f], [1.0, r]]]
	if b == "estandarte":
		var bk = {"p": r.p + Vector3(0.04, 0.0, 0.14), "q": r.q, "el": r.el}
		var f = K([0.18, -0.24, -0.9], [-0.1, 0.28, -0.95], [0.44, -0.39, -0.17])
		return [[[0.0, r], [0.22, bk, "out"], [0.4, f, "in"], [0.56, f], [1.0, r]]]
	if b == "guadana": return [siega(r)]
	if H.has("solo"): return [lanzar2(r)]
	if H.has("thr"): return [estocada(r, 0.4)]
	if H.has("stab"): return [estocada(r, 0.3), cortes(r)[0]]
	if H.has("toss"): return [lanzar(r)]
	if H.has("chop"): return [hachazo(r, true, largo), cortes(r, true, largo)[0]]
	if b == "maza": return [hachazo(r), cortes(r)[0]]
	return cortes(r, H.has("h2"), largo)

static func _mat(k: Dictionary, b: Vector3) -> Transform3D:
	return Transform3D(Basis(k.q), k.p + b)

# FArm: la mano y el antebrazo que siempre va hacia el codo
func _mirar(i: int, clase: int, pose: String):
	var a = brazos[i]
	var k = "%d%s" % [clase, pose]
	a.pose = pose
	a.mano.visible = true
	a.manga.visible = true
	if a.k == k:
		return
	a.k = k
	a.mano.mesh = _mano(pose, a.izq, clase)
	a.manga.mesh = _manga(clase)
	var m = 1.0 if clase == 0 else 0.15
	a.mano.material_override.set_shader_parameter("metal", 0.15 if _aspecto[0] > 0 else m)   # la piel no brilla
	a.manga.material_override.set_shader_parameter("metal", m)

func _poner(i: int, M0: Transform3D, el: Vector3, fijo := false):
	var a = brazos[i]
	var M = Transform3D(M0.basis * HS, M0.origin)
	var P = datos.manos.poses[a.pose]
	var s = -1.0 if a.izq else 1.0
	var puno: bool = a.pose == "grip" or a.pose == "wide"
	var w = Vector3(P.w[0] * s, P.w[1], P.w[2])
	var d0 = Vector3((P.e[0] - P.w[0]) * s, P.e[1] - P.w[1], P.e[2] - P.w[2]).normalized()
	if puno and not fijo:
		var a0 = atan2((P.e[0] - P.w[0]) * s, P.e[2] - P.w[2])
		for n in 2:
			var q = M.affine_inverse() * el
			q.x -= w.x
			q.z -= w.z
			var d = atan2(q.x, q.z) - a0
			d = atan2(sin(d), cos(d)) * clampf(Vector2(q.x, q.z).length() * 5, 0, 1)
			M = M * Transform3D(Basis(Vector3.UP, d), Vector3.ZERO)
	var rot = M.basis.orthonormalized().get_rotation_quaternion()
	var dir: Vector3 = rot.inverse() * (el - M * w).normalized()
	if puno:
		var lim = 0.72
		var h = maxf(1e-4, Vector2(dir.x, dir.z).length())
		if absf(dir.y) > lim:
			var k = sqrt(1 - lim * lim) / h
			dir = Vector3(dir.x * k, signf(dir.y) * lim, dir.z * k)
	dir = dir.normalized()
	var ang = d0.angle_to(dir)
	var mx = 0.32 if puno else 1.2
	if ang > mx:
		var eje = d0.cross(dir).normalized()
		dir = d0.rotated(eje, mx)
	var giro = Quaternion(d0, dir)
	var rel = Transform3D(Basis(giro), w) * Transform3D(Basis.IDENTITY, -w)
	a.mano.transform = M
	a.mano.material_override.set_shader_parameter("antebrazo", rel)
	var yq = Quaternion(Vector3.UP, d0)
	a.manga.transform = M * rel * Transform3D(Basis(yq).scaled(Vector3.ONE / HS), w + d0 * 0.03)

# el modelo del hechizo flota sobre la mano; al lanzar crece y se adelanta
# el modelo del hechizo en cada mano que lanza, metido en el corazón del efecto
func _foco(b: String, der: float, izq: float):
	if not cache.has("foco:" + b):
		cache["foco:" + b] = FOCOS.malla(b)
	if cache["foco:" + b] == null:
		return
	var tono: Color = Color("ff2038") if b == "drenar" else D.col(D.WP[b].hand)
	for i in 2:
		if not orbes[i].visible:
			continue
		var n: MeshInstance3D = foco if i == 0 else foco2
		var fuerza: float = der if i == 0 else izq
		var s: float = 1.0 if i == 0 else -1.0
		n.mesh = cache["foco:" + b]
		n.visible = true
		n.material_override.set_shader_parameter("metal", 0.6)
		n.material_override.set_shader_parameter("brillo", tono * (0.12 + fuerza * 0.55))
		var gira: float = s * (sin(j.tiempo * 1.4) * 0.35 if b == "luz" else j.tiempo * 1.6)
		var p: Vector3 = orbes[i].position + Vector3(0, 0.045 + sin(j.tiempo * 2.6 + i * PI) * 0.006, -0.03 - fuerza * 0.05)
		n.transform = Transform3D(Basis(Vector3.UP, gira).scaled(Vector3.ONE * 0.72 * (1.0 + fuerza * 0.3)), p)
		orbes[i].position = p
		orbes[i].scale = Vector3.ONE * (0.25 + fuerza * 0.6)

# una calavera del juego girando sobre cada mano, con dos pequeñas dando vueltas alrededor
func _calaveras(der: float, izq: float):
	var t: float = j.tiempo
	for i in 2:
		var fuerza: float = der if i == 0 else izq
		var s: float = 1.0 if i == 0 else -1.0
		var centro: Vector3 = orbes[i].position + Vector3(0, 0.045 + sin(t * 2.6 + i * PI) * 0.008, -0.02 - fuerza * 0.06)
		# el aura (magia.gd) sale de donde está la calavera
		orbes[i].position = centro
		for k in 3:
			var n: MeshInstance3D = craneos[i][k]
			if n.mesh == null:
				continue
			var tam: float = n.mesh.get_aabb().get_longest_axis_size()
			var esc: float = (0.075 * (1.0 + fuerza * 0.35) if k == 0 else 0.029) / maxf(0.001, tam)
			var pos := centro
			var giro: float = s * t * (2.4 + fuerza * 6.0)
			if k > 0:
				var a: float = s * t * (3.2 + fuerza * 7.0) + k * PI
				pos += Vector3(cos(a) * 0.075, sin(a * 2.0 + i) * 0.018, sin(a) * 0.062)
				giro = -a
			var giran := Basis(Vector3.UP, giro).scaled(Vector3.ONE * esc)
			n.transform = Transform3D(giran, pos - giran * n.mesh.get_aabb().get_center())
			n.visible = true

func _orbe(i: int, M: Transform3D, s: float, fuerza: float, col: Color):
	var o = orbes[i]
	o.visible = true
	o.position = M * Vector3(-0.085 * s, 0, -0.02)
	o.scale = Vector3.ONE * (0.7 + fuerza * 0.8 + 0.08 * sin(j.tiempo * 9))
	o.material_override.albedo_color = col.lerp(Color.WHITE, fuerza * 0.4)

func _suave(clave: String, k: Dictionary, dt: float, v := 20.0) -> Dictionary:
	if suave.has(clave):
		k = mixk(suave[clave], k, 1 - exp(-dt * v))
	suave[clave] = k
	return k

# la postura y, encima, la magia de las manos
func pose(dt: float):
	_postura(dt)
	if j.P.is_empty() or datos.is_empty():
		return
	var b: String = j.P.w[j.P.cur].b
	var fuentes := []
	if Magia.ELEM.has(b):
		for o in orbes:
			if o.visible:
				fuentes.append({"p": o.position, "f": clampf((o.scale.x - 0.3) / 0.9, 0.0, 1.0)})
				# la bola lisa se sustituye por las partículas
				o.visible = false
	magia.actualizar(dt, b, fuentes, j.P.atk)

# poseVM
func _postura(dt: float):
	var P = j.P
	if P.is_empty() or datos.is_empty():
		return
	var W = P.w[P.cur]
	var b: String = W.b
	var wd = D.WP[b]
	var H = datos.fichas.get(b)
	var A = P.atk
	var t: float = j.tiempo
	var at: float = clampf(A.t / A.dur, 0, 1) if A != null else 1.0
	var sw: float = sin(minf(1, P.swap / 0.28) * PI / 2) if P.swap > 0 else 0.0
	var c: int = P.cls
	var vel = Vector2(P.vx, P.vz).length()
	var mv = clampf(vel / maxf(1, j.S.sp), 0, 1) if P.y <= 0 else 0.0
	if P.y <= 0:
		bob += vel * dt * 1.55
	var bo = Vector3(sin(bob) * 0.012 * mv, -absf(cos(bob)) * 0.013 * mv - sw * 0.5 + sin(t * 1.7) * 0.0025, 0)
	var up: float = sin(at * PI) if A != null else 0.0
	if b != ultima:
		ultima = b
		sosten = 0.0
		suave.clear()
		arma.mesh = null
		otra.mesh = null
		if datos.armas.has(b):
			arma.mesh = _guardada("arma:" + b, datos.armas[b])
			if datos.izquierda.has(b):
				otra.mesh = _guardada("izq:" + b, datos.izquierda[b])
			elif wd.has("dual") or (H != null and H.has("toss")):
				otra.mesh = arma.mesh
	paginas.visible = false
	if b == "grimorio" and arma.mesh != null and paginas.get_child_count() == 0:
		_montar_paginas()
	for r in rocas + coraza:
		r.visible = false
	nucleo.visible = false
	var brillo = Color.BLACK
	if W.r > 0:
		brillo = [Color.html("3a7ac0"), Color.html("a040d0"), Color.html("e08a20")][W.r - 1] * 0.25
	for n in [arma, otra]:
		n.material_override.set_shader_parameter("brillo", brillo)
		n.material_override.set_shader_parameter("metal", 1.0)
		n.visible = false
	escudo.visible = false
	foco.visible = false
	foco2.visible = false
	for grupo in craneos:
		for n in grupo:
			n.visible = false
	for o in orbes:
		o.visible = false
	estela.visible = false
	brazos[1].mano.visible = false
	brazos[1].manga.visible = false
	var tiro = K([0.29, -0.28, -0.56], [-0.1, 0.84, -0.52], [-0.5, -0.5, -0.7], [0.55, -0.62, 0.02])
	var mano_r = K([0.25, -0.23, -0.56], [0.26, 0.5, 0.4], [-0.1, 0.65, -0.75])
	var empuja = K([0.15, -0.11, -0.66], [-0.97, 0.12, 0], [0.05, 0.95, -0.28])
	var vara = K([0.3, -0.2, -0.62], [-0.06, 0.97, -0.2], [-0.3, -0.2, -0.93])
	var libro = K([-0.16, -0.27, -0.5], [-0.85, 0.1, -0.5], [0.35, 0.35, -0.85], [-0.42, -0.56, -0.1])
	var col = D.col(wd.get("hand", 16777215))
	if b == "geoda":
		_geoda(dt, c, bo, A, at)
	elif wd.has("hand") or b == "grimorio":
		# hechizos
		var dos = H == null
		# rayo y escarcha usan la postura de drenar vida y la mantienen
		var ambas: bool = b == "rayo" or b == "hielo"
		sosten = maxf(0.0, sosten - dt)
		if ambas and A != null:
			sosten = maxf(sosten, 0.35)
		var tendidas: bool = (b == "drenar" and A != null) or (ambas and sosten > 0.0)
		var der: bool = tendidas or (A != null and (A.alt or not dos or b == "luz"))
		var izq: bool = tendidas or (A != null and dos and (not A.alt or b == "luz"))
		if ambas and tendidas:
			up = 1.0
		var a = _suave("r", recorre(empujon(mano_r, empuja), 0.4 if tendidas else (at if der else 0.0)), dt, 26)
		var MR = _mat(a, bo)
		_mirar(0, c, "cast")
		_poner(0, MR, a.el)
		if dos:
			_orbe(0, MR, 1.0, up if der else 0.0, col)
			var d = _suave("l", mir(recorre(empujon(mano_r, empuja), 0.4 if tendidas else (at if izq else 0.0))), dt, 26)
			var ML = _mat(d, bo)
			_mirar(1, c, "cast")
			_poner(1, ML, d.el)
			_orbe(1, ML, -1.0, up if izq else 0.0, col)
		else:
			_orbe(0, MR, 1.0, up, col)
			var ML = _mat(libro, bo)
			_mirar(1, c, "palm")
			_poner(1, ML, libro.el)
			arma.visible = true
			arma.transform = Transform3D(Basis.from_euler(Vector3(0.72, 0.28, 0.02), EULER_ORDER_XYZ), libro.p + bo + Vector3(0, 0.07 + up * 0.012, -0.06))
			if paginas.get_child_count() > 0:
				paginas.visible = true
				paginas.transform = arma.transform
				_pasar_paginas(dt, A != null)
		if b == "calaveras":
			_calaveras(up if der else 0.0, up if izq else 0.0)
		else:
			_foco(b, up if der or not dos else 0.0, up if izq else 0.0)
	elif H == null:
		_mirar(0, c, "grip")
		_poner(0, _mat(tiro, bo), tiro.el)
	elif H.has("bal"):
		# ballesta: puño en la culata y la otra mano bajo la caja
		var rc: float = pow(1 - at, 2) if A != null else 0.0
		var p = Vector3(0.17 + bo.x, -0.21 + bo.y + rc * 0.012, -0.44 + rc * 0.07)
		var s: float = H.s
		var M = Transform3D(Basis.from_euler(Vector3(0.07 + rc * 0.12, 0.1, -0.1), EULER_ORDER_XYZ), p)
		arma.visible = true
		arma.transform = M
		var g = func(x, y, z, u, e): return M * Transform3D(Basis(qof(u, e)), Vector3(x, y, z) * s)
		_mirar(0, c, "wide")
		_poner(0, g.call(0, -0.06, 0.09, [0, 0.5, -0.86], [-0.3, -0.8, -0.5]), Vector3(0.34, -0.8, -0.02))
		var re: float = sin(clampf(P.cd / maxf(0.01, wd.rate), 0, 1) * PI) if b != "ballesta" and wd.has("slow") and A == null and P.cd > 0.25 else 0.0
		_mirar(1, c, "wide")
		_poner(1, g.call(0, -0.075 + re * 0.1, -0.3 + re * 0.26, [0.3, 0.06, -0.95], [0.8, 0.6, 0.1]), Vector3(-0.42, -0.8, -0.3))
	else:
		_pose_arma(dt, b, wd, H, A, at, c, bo, up, W, vara, mano_r, empuja)

func _pose_arma(dt, b, wd, H, A, at, c, bo, up, W, vara, mano_r, empuja):
	var P = j.P
	var dos: bool = H.has("h2")
	var largo: bool = dos and H.h2 > H.h
	var r = {"p": _v(H.r.p), "q": Quaternion(H.r.q[0], H.r.q[1], H.r.q[2], H.r.q[3]), "el": _v(H.r.el)}
	if b == "estandarte":
		# algo cruzado respecto a la vista, para que el paño se vea igual quieto y al atacar
		r = K([0.34, -0.34, -0.58], [0.05, 0.5, -0.86], [0.31, -0.51, -0.29])
	var k = r
	var pistas = _pistas(b, H, r)
	var trk = null
	if A != null and (wd.t == "melee" or H.has("toss") or H.has("thrw")):
		trk = pistas[(int(P.an / 2) if wd.has("dual") else int(P.an)) % pistas.size()]
	if A != null and A.has("anc"):
		var bk = {"p": r.p + Vector3(0.16, 0.34, 0.42), "q": r.q, "el": r.el}
		var f = {"p": r.p + Vector3(-0.1, 0.06, -0.85), "q": r.q, "el": r.el}
		trk = [[0.0, r], [0.42, bk, "out"], [0.52, f, "in"], [0.62, f], [1.0, r]]
	var doble: bool = A != null and A.has("both")
	if doble:
		trk = hachazo(r)
	var propia: bool = trk != null and (not wd.has("dual") or A.alt or doble)
	# el impacto real manda: se ajusta el reloj para que coincida con el golpe
	var hd: float = A.hd / A.dur if A != null and A.hd < A.dur else 0.4
	var tt: float = at / hd * 0.42 if at < hd else 0.42 + (at - hd) / (1 - hd) * 0.58
	if propia:
		k = recorre(trk, at if H.has("toss") else tt)
	elif A != null and H.has("staff"):
		k = recorre(empujon(vara, K([0.2, -0.18, -0.7], [-0.02, 0.72, -0.69], [-0.2, -0.7, -0.7])), at)
	if P.block > 0 and wd.has("sh"):
		if wd.has("thr"):
			k = K([0.3, -0.24, -0.4], [-0.16, 0.16, -0.97], [-0.9, -0.4, 0], [0.56, -0.46, 0])
		else:
			k = K([0.34, -0.22, -0.5], [-0.1, 0.9, -0.4], [-0.25, -0.35, -0.9])
	var emb_uno = K([0.2, -0.22, -0.56], [-0.12, 0.2, -0.97], [-0.8, -0.6, 0], [0.5, -0.46, -0.06])
	if P.chg != null:
		if not dos: k = emb_uno
		elif largo: k = K([0.3, -0.28, -0.6], [-0.66, 0.3, -0.69], [-0.4, -0.1, -0.9])
		else: k = K([0.1, -0.2, -0.52], [-0.1, 0.25, -0.96], [-0.75, -0.62, -0.1])
	if P.spin > 0 or P.leapT > 0:
		var g1 = K([0.1, -0.18, -0.62], [-0.25, 0.02, -0.96], [-0.95, -0.15, 0.25])
		var g2 = K([0.2, -0.3, -0.56], [-0.45, 0.12, -0.88], [-0.85, -0.1, 0.45]) if largo else K([0.06, -0.2, -0.56], [-0.3, 0.03, -0.95], [-0.95, -0.1, 0.3])
		var alto = K([0.34, -0.2, -0.58], [-0.3, 0.93, -0.2], [-0.1, 0.3, -0.95]) if largo else K([0.08, 0.1, -0.42], [0.05, 0.7, 0.7], [0, 0.6, -0.8])
		var g = g2 if dos else g1
		var q: float = 1 - P.leapT / LEAP_T if P.leapT > 0 else 0.0
		k = g if P.leapT <= 0 or q < 0.55 else mixk(g, alto, clampf((q - 0.55) / 0.25, 0, 1))
	if P.slamT > 0:
		k = K([0.2, -0.3, -0.58], [-0.2, -0.12, -0.97], [0, -0.85, -0.5]) if largo else K([0.06, -0.38, -0.6], [0, -0.5, -0.86], [0, -0.84, 0.5])
	if propia and P.chg == null and P.spin <= 0 and P.slamT <= 0:
		suave["r"] = k
	else:
		k = _suave("r", k, dt, 60 if P.slamT > 0 else 24)
	var M = _mat(k, bo)
	_mirar(0, c, "grip")
	_poner(0, M, k.el)
	arma.visible = true
	arma.transform = M
	if (H.has("toss") or H.has("thrw")) and A != null and at > (0.5 if H.has("thrw") else 0.44) and at < (0.9 if H.has("solo") or H.has("thrw") else 0.74):
		arma.visible = false
	var anc: bool = b == "ancla" and (j.armas.ancla != null or (A != null and A.has("anc") and at > 0.5 and at < 0.62))
	if anc or (b == "disco" and not j.armas.discos.is_empty()):
		arma.visible = false
	if dos:
		var ML = M * Transform3D(Basis.IDENTITY, Vector3(0, (H.h2 - H.h) * H.s, 0))
		_mirar(1, c, "grip")
		_poner(1, ML, Vector3(-0.5, -0.82, -0.22) if largo else Vector3(-0.4, -0.8, -0.16))
	elif wd.has("dual"):
		var l = mir(r)
		if b == "dagas":
			l = K([-0.25, -0.24, -0.58], [0.06, 0.86, -0.5], [0.16, 0.1, -0.98], [-0.3, -0.62, -0.12])
		elif b == "hachas":
			var tl: float = H.get("tiltL", 0.0)
			l = {"p": l.p - Vector3(tl * 0.12, 0, 0), "q": Quaternion(Vector3(0, 0, 1), tl) * l.q, "el": l.el}
		var golpe: bool = trk != null and (not A.alt or doble)
		if golpe:
			l = mir(recorre(trk, tt))
		if P.chg != null:
			l = mir(emb_uno)
		if P.spin > 0:
			l = mir(K([0.12, -0.24, -0.6], [0.35, 0.02, -0.93], [-0.9, -0.15, -0.3]))
		if golpe:
			suave["l"] = l
		else:
			l = _suave("l", l, dt, 24)
		var ML = _mat(l, bo)
		_mirar(1, c, "grip")
		_poner(1, ML, l.el, true)
		otra.visible = true
		otra.transform = ML
	elif H.has("solo") or b == "disco":
		pass    # el disco va solo en la derecha
	elif H.has("toss"):
		var l = mir(K([0.26, -0.26, -0.54], [-0.45, 0.5, -0.72], [-0.4, -0.4, -0.8]) if b == "cuchillos" else K([0.3, -0.28, -0.56], [-0.1, 0.86, -0.5], [-0.2, -0.5, -0.84]))
		var ML = _mat(l, bo)
		_mirar(1, c, "grip")
		_poner(1, ML, l.el, true)
		otra.visible = true
		otra.transform = ML
	elif H.has("staff"):
		var l = mir(mixk(mano_r, empuja, up * 0.6))
		var ML = _mat(l, bo)
		_mirar(1, c, "cast")
		_poner(1, ML, l.el)
		if b == "baculo":
			_orbe(1, ML * Transform3D(Basis.IDENTITY, Vector3(0.17, 0, 0)), 1.0, up, D.col(D.WP.drenar.get("hand", 16777215)))
	elif wd.has("sh"):
		# el antebrazo cruza el reverso del escudo por dentro de las correas
		var meta_p = Vector3(0.07, -0.14, -0.6) if P.block > 0 else Vector3(-0.27, -0.37, -0.7)
		var meta_r = Vector3(0, 0.05, 0) if P.block > 0 else Vector3(-0.08, 0.5, 0.16)
		if escudo_s.is_empty():
			escudo_s = {"p": meta_p, "r": meta_r}
		var kk = 1 - exp(-dt * 17)
		escudo_s.p = escudo_s.p.lerp(meta_p, kk)
		escudo_s.r = escudo_s.r.lerp(meta_r, kk)
		var S = Transform3D(Basis.from_euler(escudo_s.r, EULER_ORDER_XYZ), escudo_s.p + bo - Vector3(up * 0.03, 0, 0))
		escudo.mesh = _guardada("escudo", datos.escudo)
		escudo.visible = true
		escudo.transform = S
		_mirar(1, c, "grip")
		_poner(1, S * Transform3D(Basis(qof([0, 1, 0], [1, 0, -0.05])), Vector3(0, 0, 0.075)), S * Vector3(-0.34, -0.03, 0.1), true)
	elif b == "hoz":
		var l = mir(K([0.26, -0.4, -0.52], [0.2, 0.5, -0.3], [-0.3, 0.5, -0.8]))
		_mirar(1, c, "cast")
		_poner(1, _mat(l, bo), l.el)
	# estela del tajo
	var hd2: float = A.hd / A.dur if A != null and A.hd < A.dur else 0.4
	var con_cinta: bool = ESTB.has(b) and (b != "hachas" or doble)
	var hc: float = A.hd / A.dur if A != null and A.hd < A.dur else 0.45
	var activa: bool = con_cinta and A != null and P.spin <= 0 and at > hc * 0.45 and at < minf(1, hc + 0.32)
	var cc = Color.html(ESTB[b][1]) if ESTB.has(b) else Color.WHITE
	if "fuego" in W.get("a", []): cc = Color.html("ff6a30")
	elif "hielo" in W.get("a", []): cc = Color.html("8fe0ff")
	elif W.r > 1: cc = Color.html(D.J.RAR[W.r].c)
	_cinta(0, arma, b if ESTB.has(b) else "maza", activa, dt, cc)
	_cinta(1, otra, "hachas", activa and b == "hachas", dt, cc)
	if not con_cinta and wd.t == "melee" and not wd.has("thr") and A != null and P.spin <= 0 and at > hd2 * 0.72:
		var q = clampf((at - hd2 * 0.72) / (0.5 * (1 - hd2 * 0.5)), 0, 1)
		var i = (int(P.an / 2) if wd.has("dual") else int(P.an)) % pistas.size()
		var chop: bool = (H.has("chop") or b == "maza") and i == 0
		if q < 1 and not (H.has("stab") and i == 0):
			var s = (1 if A.alt else -1) if wd.has("dual") else (1 if b == "maza" else (-1 if i else 1))
			var mat = estela.material_override
			var color = D.col(wd.get("col", 16777215))
			if "fuego" in W.get("a", []): color = Color.html("ff5a20")
			elif "hielo" in W.get("a", []): color = Color.html("8fe0ff")
			elif W.r > 1: color = Color.html(D.J.RAR[W.r].c)
			mat.set_shader_parameter("p", q * 1.1)
			mat.set_shader_parameter("d", 1.0 if chop else -float(s))
			mat.set_shader_parameter("c", color)
			var esc: float = (1.2 if wd.has("heavy") else 0.98) * (1.0 if H.s > 0.7 else 0.8)
			var pos = Vector3(0, -0.1 if chop else -0.28, -0.2)
			var rot = Vector3(0, -0.55, PI / 2) if chop else Vector3(0.62, 0, s * 0.55)
			if b == "guadana":
				mat.set_shader_parameter("d", -1.0)
				esc = 1.3
				pos = Vector3(0, -0.36, -0.1)
				rot = Vector3(0.08, 0, 0)
			estela.transform = Transform3D(Basis.from_euler(rot, EULER_ORDER_XYZ).scaled_local(Vector3.ONE * esc), pos)
			estela.visible = true

# ---------- añadidos que en el original envuelven poseVM: estelas, grimorio, geoda y giro del cuerpo
func _crear_extras():
	var sc = Shader.new()
	sc.code = CINTA
	for i in 2:
		var m = MeshInstance3D.new()
		m.mesh = ImmediateMesh.new()
		var mat = ShaderMaterial.new()
		mat.shader = sc
		m.material_override = mat
		m.extra_cull_margin = 8.0
		add_child(m)
		cintas.append({"m": m, "s": []})
	paginas = Node3D.new()
	paginas.visible = false
	add_child(paginas)
	var piedra: ArrayMesh = Roca.malla()
	var con_textura := Shader.new()
	con_textura.code = "shader_type spatial;\n" + (COMUN % "").replace("void vertex()", "uniform sampler2D tex : source_color, filter_linear_mipmap;\nvoid vertex()").replace("ALBEDO = pow(COLOR.rgb, vec3(2.2))", "ALBEDO = texture(tex, UV).rgb * pow(COLOR.rgb, vec3(2.2))")
	for i in 8:
		var r = _nodo()
		r.mesh = piedra
		r.visible = false
		rocas.append(r)
	nucleo = _nodo()
	nucleo.mesh = piedra
	nucleo.visible = false
	for i in CORAZA.size():
		var r = _nodo()
		r.mesh = piedra
		r.visible = false
		coraza.append(r)
	for r in rocas + coraza + [nucleo]:
		r.material_override.shader = con_textura
		r.material_override.set_shader_parameter("tex", Roca.textura())

# páginas del grimorio: tres hojas que pasan solas sobre el lomo
func _montar_paginas():
	for h in paginas.get_children():
		h.free()
	var bb: AABB = arma.mesh.get_aabb()
	var ancho: bool = bb.size.x >= bb.size.z
	var medio: float = (bb.size.x if ancho else bb.size.z) * 0.46
	var largo: float = (bb.size.z if ancho else bb.size.x) * 0.86
	var raiz = Node3D.new()
	raiz.position = Vector3(bb.get_center().x, bb.end.y + 0.002, bb.get_center().z)
	if not ancho:
		raiz.rotation.y = PI / 2
	paginas.add_child(raiz)
	for i in 3:
		var bisagra = _nodo()
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0, -0.5), Vector2(1, 0.5), Vector2(0, 0.5)]:
			st.set_color(Color("cfbf98"))
			st.set_uv2(Vector2.ZERO)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(v.x * medio, 0, v.y * largo))
		bisagra.mesh = st.commit()
		bisagra.reparent(raiz, false)

func _pasar_paginas(dt: float, lanzando: bool):
	pag_v += ((2.4 if lanzando else 0.35) - pag_v) * minf(1, dt * 6)
	pag_t += dt * pag_v
	var hojas = paginas.get_child(0).get_children()
	for i in hojas.size():
		var k = fmod(pag_t + i / 3.0, 1.0)
		var e: float = 2 * k * k if k < 0.5 else 1 - pow(-2 * k + 2, 2) / 2
		hojas[i].rotation.z = e * PI * 0.98
		hojas[i].position.y = sin(e * PI) * 0.004

# cinta que se desvanece siguiendo la punta del arma (estelas.js)
func _cinta(i: int, obj: MeshInstance3D, b: String, activa: bool, dt: float, col: Color):
	var c = cintas[i]
	var s: Array = c.s
	for p in s:
		p.a += dt
	while not s.is_empty() and s[0].a > 0.16:
		s.pop_front()
	if activa and obj.visible and obj.mesh != null:
		var bb: AABB = obj.mesh.get_aabb()
		var eje: int = bb.size.max_axis_index()
		var lejos: float = bb.end[eje] if absf(bb.end[eje]) > absf(bb.position[eje]) else bb.position[eje]
		var punta: Vector3 = bb.get_center()
		var base: Vector3 = punta
		punta[eje] = lejos
		base[eje] = lejos * (1 - ESTB[b][0])
		var t: Vector3 = obj.transform * punta
		var bs: Vector3 = obj.transform * base
		if not s.is_empty():
			var L = s[-1]
			var n = mini(4, ceili(L.t.distance_to(t) / 0.05))
			for k in range(1, n):
				s.append({"t": L.t.lerp(t, float(k) / n), "b": L.b.lerp(bs, float(k) / n), "a": L.a * (1 - float(k) / n)})
		s.append({"t": t, "b": bs, "a": 0.0})
		while s.size() > 40:
			s.pop_front()
	var malla: ImmediateMesh = c.m.mesh
	malla.clear_surfaces()
	if s.size() < 2:
		return
	malla.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in s.size():
		var f: float = maxf(0, 1 - s[k].a / 0.16) * minf(1, float(k + 1) / s.size() * 1.4)
		malla.surface_set_color(Color(col.r * f, col.g * f, col.b * f))
		malla.surface_add_vertex(s[k].t)
		malla.surface_set_color(Color(col.r * f * 0.15, col.g * f * 0.15, col.b * f * 0.15))
		malla.surface_add_vertex(s[k].b)
	malla.surface_end()

# ---------- giro de cuerpo entero y salto con golpe
static func turnk(q: float) -> float:
	q = clampf(q, 0, 1)
	return q * q * (3 - 2 * q)

func giro_cuerpo() -> float:
	if j.P.leapT > 0: return TAU * turnk((1 - j.P.leapT / LEAP_T) / 0.72)
	if j.P.spin > 0: return TAU * turnk(1 - j.P.spin / SPIN_T)
	return 0.0

func _barrido(r: float, col: Color, T: float):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 72:
		for par in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var t = float(i + par[0]) / 72
			var w = t * TAU
			var rr = 1.0 if par[1] else 0.36
			st.set_uv(Vector2(t, par[1]))
			st.add_vertex(Vector3(-sin(w) * rr, 0, -cos(w) * rr))
	var m = MeshInstance3D.new()
	m.mesh = st.commit()
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BARRIDO
	mat.set_shader_parameter("c", col)
	m.material_override = mat
	m.scale = Vector3.ONE * r
	m.rotation.y = j.P.yaw
	j.add_child(m)
	barridos.append({"m": m, "t": 0.0, "T": T})

func barrer(dt: float):
	var P = j.P
	var giro: bool = P.spin > 0
	var salto: bool = P.leapT > 0
	if (giro and not antes_giro) or (salto and not antes_salto):
		var origen = P.spinS if giro else P.leap
		if origen != null:
			_barrido(origen.R, D.col(D.WP[P.w[P.cur].b].get("col", 0xbcd4ff)), SPIN_T if giro else LEAP_T * 0.72)
	antes_giro = giro
	antes_salto = salto
	for i in range(barridos.size() - 1, -1, -1):
		var s = barridos[i]
		s.t += dt
		s.m.position = Vector3(P.x, P.y + 1.12, P.z)
		s.m.material_override.set_shader_parameter("p", turnk(s.t / s.T) * 1.04)
		s.m.material_override.set_shader_parameter("f", clampf(1 - (s.t - s.T * 0.8) / 0.35, 0, 1))
		if s.t > s.T + 0.3:
			s.m.queue_free()
			barridos.remove_at(i)

# geoda: piedras flotando alrededor y un núcleo que sale disparado y vuelve
func _geoda(dt: float, c: int, bo: Vector3, A, at: float):
	var t: float = j.tiempo
	var carga: float = clampf(j.P.roca.t / 1.2, 0, 1) if j.P.roca != null else 0.0
	var dura: float = clampf(j.P.coraza / 10.0, 0, 1)
	var lanzando: bool = A != null and j.P.roca == null
	var suelta: float = 0.0
	if lanzando:
		suelta = clampf((A.t - A.hd) / maxf(0.001, A.dur - A.hd), 0, 1) if A.hd < A.dur else at
	var vista: Vector2 = j.get_viewport().get_visible_rect().size
	var aspecto: float = vista.x / maxf(1, vista.y)
	var borde = [[-0.84, 0.43], [-0.84, -0.43], [0.84, 0.43], [0.84, -0.43], [-0.56, 0.82], [0.56, 0.82], [-0.7, -0.5], [0.7, -0.5]]
	var alto: float = tan(deg_to_rad(62) / 2) * 1.12
	for i in 8:
		var s: float = (0.042 + (i % 3) * 0.01) * (1 + carga * 0.35)
		var pos = Vector3(borde[i][0] * alto * aspecto, borde[i][1] * alto + sin(t * 1.25 + i * 1.6) * 0.03, -1.12 + sin(t * 0.8 + i) * 0.012)
		rocas[i].visible = true
		rocas[i].transform = Transform3D(Basis.from_euler(Vector3(t * 0.14 + i * 0.7, t * 0.11 + i, t * 0.09 - i * 0.5)).scaled_local(Vector3(s * (1.1 + (i % 2) * 0.35), s, s * (1.2 + (i % 3) * 0.2))), pos)
	# armadura: aparecen una a una al canalizar y se van cayendo al gastarse
	var n: int = CORAZA.size()
	for i in n:
		var cae: float = float(i) / (n - 1) * 0.62
		var fuerza: float = clampf(carga * n - i, 0, 1) if j.P.roca != null else (clampf((dura - cae) / (1 - cae), 0, 1) if dura > 0 else 0.0)
		coraza[i].visible = fuerza > 0.005
		if not coraza[i].visible:
			continue
		var hondo: float = 0.92 + (i % 3) * 0.07
		var medio: float = tan(deg_to_rad(62) / 2) * hondo
		var base: float = 0.17 + (i % 3) * 0.025 + (0.06 if i >= 12 else 0.0)
		var lejos: float = 0.24 + base * maxf(1.05 + (i % 2) * 0.2, 1.1 + (i % 3) * 0.12)
		var xy = Vector2(CORAZA[i][0] * medio * aspecto, CORAZA[i][1] * medio)
		if xy.length() < lejos:
			xy = xy.normalized() * lejos
		var tam: float = base * fuerza
		coraza[i].transform = Transform3D(Basis.from_euler(Vector3(t * 0.12 + i, t * 0.1 - i * 0.6, t * 0.08 + i * 0.4)).scaled_local(Vector3(tam * (1.05 + (i % 2) * 0.2), tam, tam * (1.1 + (i % 3) * 0.12))), Vector3(xy.x, xy.y + sin(t * 1.3 + i * 1.7) * 0.018, -hondo))
	if lanzando and suelta < 0.78:
		lanzada = true
		vuelta_t = -1.0
	elif lanzada:
		lanzada = false
		vuelta_t = 0.0
	elif vuelta_t >= 0:
		vuelta_t += dt / clampf(j.P.cd * 0.9, 0.22, 0.5)
		if vuelta_t >= 1:
			vuelta_t = -1.0
	var vuelve: float = turnk(vuelta_t) if vuelta_t >= 0 else 0.0
	var vuela: float = turnk(suelta / 0.78) if lanzando and vuelta_t < 0 else 0.0
	nucleo.visible = not lanzando or suelta < 0.78 or vuelta_t >= 0
	var lado: float = tan(deg_to_rad(62) / 2) * 1.02 * aspecto * 1.04
	var pos_n = Vector3(lado * (1 - vuelve) if vuelta_t >= 0 else 0.0, -0.26 + sin(t * 1.25 + 2.4) * 0.04 + sin(vuelve * PI) * 0.1, -1.02 - 2.5 * vuela)
	nucleo.transform = Transform3D(Basis.from_euler(Vector3(t * 0.14 + suelta * 7 + vuelve * 1.8, t * 0.11 + 1.2 + suelta * 8, t * 0.09 + suelta * 5)).scaled_local(Vector3.ONE * 0.2 * (1 - vuela * 0.12)), pos_n)
	# la mano empuja la piedra y la recibe de vuelta
	var reposo = K([0.35, -0.22, -0.68], [0.26, 0.5, 0.4], [-0.1, 0.65, -0.75], [0.55, -0.62, 0.02])
	var empuje = K([0.18, -0.12, -0.98], [-0.97, 0.12, 0], [0.05, 0.95, -0.28], [0.55, -0.62, 0.02])
	var e: float = 0.0
	if lanzando:
		e = turnk(suelta / 0.4) if suelta < 0.4 else 1 - turnk((suelta - 0.4) / 0.6)
	var pose0 = mixk(reposo, empuje, e)
	_mirar(0, c, "cast")
	_poner(0, _mat(pose0, bo), pose0.el)
	var izq = mir(pose0)
	_mirar(1, c, "cast")
	_poner(1, _mat(izq, bo), izq.el)
