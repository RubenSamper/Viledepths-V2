extends RefCounted
# Acumulador de primitivas (clase Geo de gfx.js): todo se funde en una sola malla con color por vértice.
# Se guarda en el orden de three (antihorario) y se invierte al crear la malla.
const Modelos = preload("res://scripts/modelos.gd")
var p := PackedVector3Array()
var u := PackedVector2Array()
var c := PackedColorArray()
static var _mx := {}
static var _ico := PackedVector3Array()

# 0xRRGGBB (sRGB) a color lineal, como hace three
static func col(v) -> Color:
	return v if v is Color else D.col(v).srgb_to_linear()

static func matriz(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0, sx := 1.0, sy = null, sz = null) -> Transform3D:
	var esc = Vector3(sx, sx if sy == null else sy, sx if sz == null else sz)
	return Transform3D(Basis.from_euler(Vector3(rx, ry, rz), EULER_ORDER_XYZ).scaled_local(esc), Vector3(x, y, z))

func _verts(vs: PackedVector3Array, us: PackedVector2Array, color, t: Transform3D, jit: float):
	var k: Color = col(color)
	for i in vs.size():
		var v = vs[i]
		if jit > 0:
			var a: int = Azar.hash2(roundi(v.x * 500) + 9000, roundi(v.y * 500) * 7 + roundi(v.z * 500) * 31 + 90000)
			v += Vector3((a & 255) / 255.0 - 0.5, ((a >> 8) & 255) / 255.0 - 0.5, ((a >> 16) & 255) / 255.0 - 0.5) * jit
		p.append(t * v)
		u.append(us[i] if i < us.size() else Vector2.ZERO)
		c.append(k)

static func _cara(vs: PackedVector3Array, us: PackedVector2Array, q: Array, uq: Array):
	for i in [0, 1, 2, 0, 2, 3]:
		vs.append(q[i])
		us.append(uq[i])

func box(w: float, h: float, d: float, color, x := 0.0, y := 0.0, z := 0.0, rx := 0.0, ry := 0.0, rz := 0.0, sx := 1.0, sy = null, sz = null, jit := 0.0):
	var a = w / 2
	var b = h / 2
	var e = d / 2
	var vs = PackedVector3Array()
	var us = PackedVector2Array()
	var uq = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for q in [
		[Vector3(a, -b, e), Vector3(a, -b, -e), Vector3(a, b, -e), Vector3(a, b, e)],
		[Vector3(-a, -b, -e), Vector3(-a, -b, e), Vector3(-a, b, e), Vector3(-a, b, -e)],
		[Vector3(-a, b, e), Vector3(a, b, e), Vector3(a, b, -e), Vector3(-a, b, -e)],
		[Vector3(-a, -b, -e), Vector3(a, -b, -e), Vector3(a, -b, e), Vector3(-a, -b, e)],
		[Vector3(-a, -b, e), Vector3(a, -b, e), Vector3(a, b, e), Vector3(-a, b, e)],
		[Vector3(a, -b, -e), Vector3(-a, -b, -e), Vector3(-a, b, -e), Vector3(a, b, -e)]]:
		_cara(vs, us, q, uq)
	_verts(vs, us, color, matriz(x, y, z, rx, ry, rz, sx, sy, sz), jit)
	return self

# r1 arriba, r2 abajo (CylinderGeometry)
func cyl(r1: float, r2: float, h: float, n: int, color, x := 0.0, y := 0.0, z := 0.0, rx := 0.0, ry := 0.0, rz := 0.0, sx := 1.0, sy = null, sz = null, jit := 0.0, hs := 1):
	var vs = PackedVector3Array()
	var us = PackedVector2Array()
	var punto = func(i: int, t: float) -> Vector3:
		var r = lerpf(r1, r2, t)
		var a = TAU * i / n
		return Vector3(sin(a) * r, h / 2 - h * t, cos(a) * r)
	for i in n:
		for j in hs:
			var t0 = float(j) / hs
			var t1 = float(j + 1) / hs
			_cara(vs, us, [punto.call(i, t1), punto.call(i + 1, t1), punto.call(i + 1, t0), punto.call(i, t0)],
				[Vector2(float(i) / n, 1 - t1), Vector2(float(i + 1) / n, 1 - t1), Vector2(float(i + 1) / n, 1 - t0), Vector2(float(i) / n, 1 - t0)])
		for tapa in [[r1, h / 2, 1.0], [r2, -h / 2, -1.0]]:
			if tapa[0] <= 0:
				continue
			var a0 = TAU * i / n
			var a1 = TAU * (i + 1) / n
			var q0 = Vector3(sin(a0) * tapa[0], tapa[1], cos(a0) * tapa[0])
			var q1 = Vector3(sin(a1) * tapa[0], tapa[1], cos(a1) * tapa[0])
			var tri = [Vector3(0, tapa[1], 0), q0, q1] if tapa[2] > 0 else [Vector3(0, tapa[1], 0), q1, q0]
			for v in tri:
				vs.append(v)
				us.append(Vector2(v.x, v.z) / (tapa[0] * 2) + Vector2(0.5, 0.5))
	_verts(vs, us, color, matriz(x, y, z, rx, ry, rz, sx, sy, sz), jit)
	return self

func cone(r: float, h: float, n: int, color, x := 0.0, y := 0.0, z := 0.0, rx := 0.0, ry := 0.0, rz := 0.0, sx := 1.0, sy = null, sz = null, jit := 0.0):
	return cyl(0.0, r, h, n, color, x, y, z, rx, ry, rz, sx, sy, sz, jit)

# icosaedro subdividido una vez (IcosahedronGeometry(r, 1))
static func _icosa() -> PackedVector3Array:
	if not _ico.is_empty():
		return _ico
	var t = (1.0 + sqrt(5.0)) / 2.0
	var v = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var caras = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	for i in range(0, caras.size(), 3):
		var a: Vector3 = v[caras[i]]
		var b: Vector3 = v[caras[i + 1]]
		var d: Vector3 = v[caras[i + 2]]
		var ab = (a + b) / 2
		var bd = (b + d) / 2
		var da = (d + a) / 2
		for q in [a, ab, da, ab, b, bd, da, bd, d, ab, bd, da]:
			_ico.append(q.normalized())
	return _ico

func sph(r: float, color, x := 0.0, y := 0.0, z := 0.0, rx := 0.0, ry := 0.0, rz := 0.0, sx := 1.0, sy = null, sz = null, jit := 0.0):
	var vs = PackedVector3Array()
	var us = PackedVector2Array()
	for q in _icosa():
		vs.append(q * r)
		us.append(Vector2(atan2(q.x, q.z) / TAU + 0.5, q.y * 0.5 + 0.5))
	_verts(vs, us, color, matriz(x, y, z, rx, ry, rz, sx, sy, sz), jit)
	return self

func tor(r: float, tubo: float, arco: float, color, x := 0.0, y := 0.0, z := 0.0, rx := 0.0, ry := 0.0, rz := 0.0):
	var vs = PackedVector3Array()
	var us = PackedVector2Array()
	var punto = func(i: int, j: int) -> Vector3:
		var a = arco * i / 10.0
		var b = TAU * j / 4.0
		return Vector3((r + tubo * cos(b)) * cos(a), (r + tubo * cos(b)) * sin(a), tubo * sin(b))
	for i in 10:
		for j in 4:
			_cara(vs, us, [punto.call(i, j), punto.call(i + 1, j), punto.call(i + 1, j + 1), punto.call(i, j + 1)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	_verts(vs, us, color, matriz(x, y, z, rx, ry, rz), 0.0)
	return self

func lathe(pts: Array, n: int, color, x := 0.0, y := 0.0, z := 0.0, jit := 0.0):
	var vs = PackedVector3Array()
	var us = PackedVector2Array()
	var punto = func(i: int, k: int) -> Vector3:
		var a = TAU * i / n
		return Vector3(pts[k][0] * sin(a), pts[k][1], pts[k][0] * cos(a))
	for i in n:
		for k in pts.size() - 1:
			_cara(vs, us, [punto.call(i, k), punto.call(i + 1, k), punto.call(i + 1, k + 1), punto.call(i, k + 1)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	_verts(vs, us, color, matriz(x, y, z), jit)
	return self

# modelo importado (models.js), con las UV proyectadas por el eje dominante de cada triángulo
static func datos_mx(nombre: String):
	if _mx.has(nombre):
		return _mx[nombre]
	var d = Modelos.mx_datos().get(nombre)
	if d == null:
		push_warning("modelo que falta: " + nombre)
		_mx[nombre] = null
		return null
	var q = Marshalls.base64_to_raw(d.p)
	var k = Marshalls.base64_to_raw(d.c)
	var n = q.size() / 6
	var esc = float(d.s) / 32767.0
	var vs = PackedVector3Array()
	var us = PackedVector2Array()
	var cs = PackedColorArray()
	vs.resize(n)
	us.resize(n)
	cs.resize(n)
	for i in n:
		vs[i] = Vector3(q.decode_s16(i * 6), q.decode_s16(i * 6 + 2), q.decode_s16(i * 6 + 4)) * esc
		cs[i] = Color8(k[i * 3], k[i * 3 + 1], k[i * 3 + 2]).srgb_to_linear()
	for i in range(0, n - 2, 3):
		var no = (vs[i + 1] - vs[i]).cross(vs[i + 2] - vs[i]).abs()
		var eje = 1 if no.y >= no.x and no.y >= no.z else (0 if no.x >= no.z else 2)
		for t in 3:
			var v = vs[i + t]
			us[i + t] = Vector2(v.z if eje == 0 else v.x, v.z if eje == 1 else v.y) * 0.5
	_mx[nombre] = [vs, us, cs]
	return _mx[nombre]

func mx(nombre: String, x := 0.0, y := 0.0, z := 0.0, ry := 0.0, esc := 1.0, tinte = null, rx := 0.0, rz := 0.0):
	var d = datos_mx(nombre)
	if d == null:
		return self
	p.append_array(matriz(x, y, z, rx, ry, rz, esc) * d[0])
	u.append_array(d[1])
	if tinte == null:
		c.append_array(d[2])
	else:
		var k: Color = col(tinte)
		for v in d[2]:
			c.append(Color(v.r * k.r, v.g * k.g, v.b * k.b))
	return self

# malla fija exportada del original (datos/salas.json)
func fija(d: Dictionary, t := Transform3D.IDENTITY, tinte = null):
	var q = Marshalls.base64_to_raw(d.p).to_float32_array()
	var uv = Marshalls.base64_to_raw(d.u).to_float32_array()
	var k = Marshalls.base64_to_raw(d.c).to_float32_array()
	for i in q.size() / 3:
		p.append(t * Vector3(q[i * 3], q[i * 3 + 1], q[i * 3 + 2]))
		u.append(Vector2(uv[i * 2], uv[i * 2 + 1]))
		c.append(col(tinte) if tinte != null else Color(k[i * 3], k[i * 3 + 1], k[i * 3 + 2]))
	return self

func vacia() -> bool:
	return p.is_empty()

# normales planas (computeVertexNormals sin índices) y giro horario para Godot
func malla() -> ArrayMesh:
	var m = ArrayMesh.new()
	var n = p.size() - p.size() % 3
	if n == 0:
		return m
	var vs = PackedVector3Array()
	var ns = PackedVector3Array()
	var us = PackedVector2Array()
	var cs = PackedColorArray()
	vs.resize(n)
	ns.resize(n)
	us.resize(n)
	cs.resize(n)
	for i in range(0, n, 3):
		var no = (p[i + 1] - p[i]).cross(p[i + 2] - p[i]).normalized()
		var o = [i, i + 2, i + 1]
		for t in 3:
			vs[i + t] = p[o[t]]
			ns[i + t] = no
			us[i + t] = u[o[t]]
			cs[i + t] = c[o[t]]
	var a = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_TEX_UV] = us
	a[Mesh.ARRAY_COLOR] = cs
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
