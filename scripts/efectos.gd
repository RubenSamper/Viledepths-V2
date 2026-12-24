extends Node3D
# Efectos sencillos: anillos, chispas, rayos y marcas (equivalen a fx/burst/part/beam del original)
var vivos := []
const Particulas = preload("res://scripts/particulas.gd")
const Efk = preload("res://scripts/efk.gd")
var p: Node3D      # partículas con textura (efectos.js)

func _init():
	p = Particulas.new()
	add_child(p)

static var _mats := {}

static func mat(c: Color, a := 1.0) -> StandardMaterial3D:
	var k = c.to_html() + str(a)
	if not _mats.has(k):
		var m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(c.r, c.g, c.b, a)
		if a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[k] = m
	return _mats[k]

func _nodo(mesh: Mesh, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi

# efecto de Effekseer en un punto del mundo
func efk(nombre: String, pos: Vector3, escala := 1.0):
	Efk.poner(self, nombre, Gen.sube(pos), escala)

func anillo(x: float, z: float, r: float, c: Color, t := 0.4):
	p.aro(x, z, r, c)
	var tm = TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	var mi = _nodo(tm, mat(c, 0.7), Gen.sube(Vector3(x, 0.08, z)))
	mi.scale = Vector3(r * 0.3, 1, r * 0.3)
	vivos.append({"n": mi, "t": 0.0, "d": t, "r": r, "v": null})

func chispas(pos: Vector3, n: int, c: Color, vel := 3.0, tam := 0.09, t := 0.5, g := 6.0):
	if vivos.size() > 500:
		return
	var b = BoxMesh.new()
	b.size = Vector3.ONE * tam
	pos = Gen.sube(pos)
	for i in n:
		var d = Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized()
		var mi = _nodo(b, mat(c), pos)
		vivos.append({"n": mi, "t": 0.0, "d": t * randf_range(0.6, 1.0), "v": d * vel * randf_range(0.4, 1.0), "g": g})

func rayo(a: Vector3, b: Vector3, c: Color, t := 0.2, grosor := 0.035, nucleo := Color.WHITE):
	a = Gen.sube(a)
	b = Gen.sube(b)
	var pts = [a]
	var n = maxi(2, int(a.distance_to(b) * 1.6))
	for i in range(1, n):
		pts.append(a.lerp(b, float(i) / n) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.12)
	pts.append(b)
	var raiz = Node3D.new()
	add_child(raiz)
	for i in pts.size() - 1:
		linea(pts[i], pts[i + 1], c, grosor, raiz)
		linea(pts[i], pts[i + 1], nucleo, grosor * 0.45, raiz)
		# ramas que se escapan del haz principal
		if i > 0 and randf() < 0.45:
			var punta = pts[i] + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.55
			var medio = pts[i].lerp(punta, 0.5) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.12
			linea(pts[i], medio, c, grosor * 0.5, raiz)
			linea(medio, punta, c, grosor * 0.3, raiz)
		p.fx("light_02", pts[i].x, pts[i].y, pts[i].z, {"s": 0.45, "s1": 0.2, "life": t, "c": c, "a": 0.6})
	vivos.append({"n": raiz, "t": 0.0, "d": t, "v": null})

func linea(a: Vector3, b: Vector3, c: Color, grosor: float, padre: Node3D) -> MeshInstance3D:
	var d = b - a
	var l = d.length()
	var bm = BoxMesh.new()
	bm.size = Vector3(grosor, grosor, maxf(0.01, l))
	var mi = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat(c)
	var arriba = Vector3.RIGHT if absf(d.normalized().y) > 0.99 else Vector3.UP
	if l > 0.001:
		mi.transform = Transform3D(Basis.looking_at(d.normalized(), arriba), a + d * 0.5)
	padre.add_child(mi)
	return mi

func _process(dt):
	for i in range(vivos.size() - 1, -1, -1):
		var f = vivos[i]
		f.t += dt
		if f.t >= f.d:
			f.n.queue_free()
			vivos.remove_at(i)
			continue
		if f.has("r"):
			var s = f.r * (0.3 + 0.7 * sqrt(f.t / f.d))
			f.n.scale = Vector3(s, 1, s)
		elif f.v != null:
			f.v.y -= f.g * dt
			f.n.position += f.v * dt
			if f.n.position.y < 0.03:
				f.n.position.y = 0.03
				f.v = Vector3.ZERO

func limpiar():
	p.limpiar()
	for f in vivos:
		f.n.queue_free()
	vivos.clear()
