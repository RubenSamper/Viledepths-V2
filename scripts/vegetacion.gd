extends RefCounted
# Árboles, arbustos, hierba, flores y setas del modo Horda. Todo se mece; con viento, mucho más.
const Gen = preload("res://scripts/gen.gd")

const MECE := """shader_type spatial;
render_mode cull_disabled;
uniform vec2 viento = vec2(0.0);
uniform float brillo = 0.0;
void vertex(){
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = UV.x;                       // cuánto se mueve cada vértice
	float fase = TIME * 1.6 + w.x * 0.35 + w.z * 0.27;
	vec3 d = vec3(sin(fase), 0.0, cos(fase * 0.83)) * 0.07;
	d += vec3(viento.x, 0.0, viento.y) * (0.11 + 0.05 * sin(fase * 3.0));
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * d) * f;
}
void fragment(){
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	EMISSION = COLOR.rgb * brillo;
}"""

static var _mat: ShaderMaterial
static var _luz: ShaderMaterial

static func material(brilla := false) -> ShaderMaterial:
	if _mat == null:
		var s := Shader.new()
		s.code = MECE
		_mat = ShaderMaterial.new()
		_mat.shader = s
		_luz = ShaderMaterial.new()
		_luz.shader = s
		_luz.set_shader_parameter("brillo", 1.8)
	return _luz if brilla else _mat

static func viento(v: Vector2):
	material().set_shader_parameter("viento", v)
	_luz.set_shader_parameter("viento", v)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, fa: float, fb: float, fc: float):
	for q in [[a, fa], [b, fb], [c, fc]]:
		st.set_color(col)
		st.set_uv(Vector2(q[1], 0))
		st.add_vertex(q[0])

# tronco o rama: prisma que se afina
static func _palo(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, fa: float, fb: float):
	var eje := (b - a).normalized()
	var u := eje.cross(Vector3.RIGHT if absf(eje.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := eje.cross(u)
	for i in 6:
		var p := u * cos(i * TAU / 6) + v * sin(i * TAU / 6)
		var q := u * cos((i + 1) * TAU / 6) + v * sin((i + 1) * TAU / 6)
		_tri(st, a + p * ra, b + p * rb, a + q * ra, col, fa, fb, fa)
		_tri(st, a + q * ra, b + p * rb, b + q * rb, col, fa, fb, fb)

# copa: bola de pocas caras, abollada
static func _bola(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, az: RandomNumberGenerator, f: float):
	var anillos := []
	for n in 6:
		var lat := PI * n / 5.0
		var fila := []
		for i in 8:
			var lon := TAU * i / 8.0 + n * 0.4
			var k := az.randf_range(0.78, 1.2) if n > 0 and n < 5 else 1.0
			fila.append(c + Vector3(sin(lat) * sin(lon) * r.x, cos(lat) * r.y, sin(lat) * cos(lon) * r.z) * k)
		anillos.append(fila)
	for n in 5:
		var tono := col.darkened(n * 0.09)
		for i in 8:
			var j := (i + 1) % 8
			_tri(st, anillos[n][i], anillos[n + 1][i], anillos[n][j], tono.darkened(az.randf() * 0.12), f, f, f)
			_tri(st, anillos[n][j], anillos[n + 1][i], anillos[n + 1][j], tono.darkened(az.randf() * 0.12), f, f, f)

static func _cerrar(st: SurfaceTool, mat: Material, m: ArrayMesh = null) -> ArrayMesh:
	st.generate_normals()
	st.set_material(mat)
	return st.commit(m) if m != null else st.commit()

static func _nuevo() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st

# 0 roble · 1 pino · 2 abedul otoñal · 3 árbol seco
static func arbol(tipo: int, semilla: int) -> ArrayMesh:
	var az := RandomNumberGenerator.new()
	az.seed = semilla
	var st := _nuevo()
	var corteza := Color(0.2, 0.12, 0.07)
	match tipo:
		0:
			_palo(st, Vector3.ZERO, Vector3(0.1, 2.3, 0), 0.34, 0.2, corteza, 0.0, 0.25)
			var verde := Color(0.13, 0.27, 0.1)
			for d in [Vector3(0, 3.7, 0), Vector3(1.15, 2.95, 0.4), Vector3(-1.0, 3.05, -0.6), Vector3(0.1, 2.9, 1.1), Vector3(-0.3, 3.1, -1.1)]:
				_palo(st, Vector3(0.08, 1.9, 0), d, 0.14, 0.05, corteza, 0.2, 0.6)
				_bola(st, d, Vector3(1.15, 0.9, 1.15) * az.randf_range(0.85, 1.15), verde.lerp(Color(0.2, 0.33, 0.09), az.randf()), az, 1.0)
		1:
			_palo(st, Vector3.ZERO, Vector3(0, 5.4, 0), 0.26, 0.05, corteza, 0.0, 0.8)
			var pino := Color(0.07, 0.17, 0.13)
			for n in 5:
				var y := 1.3 + n * 0.95
				var r := 1.7 - n * 0.27
				for i in 9:
					var a := i * TAU / 9 + n * 0.5
					var b := (i + 1) * TAU / 9 + n * 0.5
					var pa := Vector3(sin(a) * r, y + az.randf_range(-0.18, 0.1), cos(a) * r)
					var pb := Vector3(sin(b) * r, y + az.randf_range(-0.18, 0.1), cos(b) * r)
					_tri(st, Vector3(0, y + 1.45, 0), pa, pb, pino.lightened(n * 0.03 + az.randf() * 0.05), 0.5 + n * 0.12, 0.35 + n * 0.1, 0.35 + n * 0.1)
		2:
			_palo(st, Vector3.ZERO, Vector3(-0.15, 3.0, 0.1), 0.19, 0.09, Color(0.62, 0.6, 0.55), 0.0, 0.5)
			var otono := [Color(0.55, 0.24, 0.05), Color(0.62, 0.4, 0.07), Color(0.42, 0.11, 0.05)][semilla % 3] as Color
			for d in [Vector3(-0.15, 3.7, 0.1), Vector3(0.55, 3.0, 0.2), Vector3(-0.7, 3.15, -0.2), Vector3(0.0, 2.9, 0.6)]:
				_bola(st, d, Vector3(0.72, 0.82, 0.72) * az.randf_range(0.85, 1.15), otono.darkened(az.randf() * 0.2), az, 1.0)
		3:
			var seco := Color(0.13, 0.09, 0.07)
			_palo(st, Vector3.ZERO, Vector3(0.15, 2.0, 0), 0.32, 0.16, seco, 0.0, 0.1)
			_palo(st, Vector3(0.15, 2.0, 0), Vector3(-0.2, 3.6, 0.2), 0.16, 0.03, seco, 0.1, 0.4)
			for n in 5:
				var a := az.randf() * TAU
				var y := az.randf_range(1.4, 3.0)
				var fin := Vector3(sin(a) * az.randf_range(0.7, 1.4), y + az.randf_range(0.4, 1.0), cos(a) * az.randf_range(0.7, 1.4))
				_palo(st, Vector3(0.08, y, 0), fin, 0.09, 0.02, seco, 0.1, 0.5)
	return _cerrar(st, material())

static func arbusto(semilla: int) -> ArrayMesh:
	var az := RandomNumberGenerator.new()
	az.seed = semilla
	var st := _nuevo()
	var verde := Color(0.11, 0.23, 0.09)
	for d in [Vector3(0, 0.34, 0), Vector3(0.42, 0.24, 0.15), Vector3(-0.36, 0.22, -0.2)]:
		_bola(st, d, Vector3(0.46, 0.38, 0.46), verde.lightened(az.randf() * 0.1), az, 0.35)
	return _cerrar(st, material())

static func hierba(semilla: int, c: Color) -> ArrayMesh:
	var az := RandomNumberGenerator.new()
	az.seed = semilla
	var st := _nuevo()
	for i in 9:
		var p := Vector3(az.randf_range(-0.28, 0.28), 0, az.randf_range(-0.28, 0.28))
		var a := az.randf() * TAU
		var w := Vector3(cos(a), 0, sin(a)) * 0.035
		var punta := p + Vector3(az.randf_range(-0.14, 0.14), az.randf_range(0.25, 0.55), az.randf_range(-0.14, 0.14))
		_tri(st, p - w, punta, p + w, c.lightened(az.randf() * 0.15), 0.0, 0.8, 0.0)
	return _cerrar(st, material())

static func flores(semilla: int, c: Color) -> ArrayMesh:
	var az := RandomNumberGenerator.new()
	az.seed = semilla
	var st := _nuevo()
	var luz := _nuevo()
	for i in 6:
		var p := Vector3(az.randf_range(-0.35, 0.35), 0, az.randf_range(-0.35, 0.35))
		var h := az.randf_range(0.18, 0.38)
		var top := p + Vector3(0, h, 0)
		_tri(st, p - Vector3(0.012, 0, 0), top, p + Vector3(0.012, 0, 0), Color(0.12, 0.24, 0.08), 0.0, 0.5, 0.0)
		for n in 4:
			var a := n * PI / 2
			_tri(luz, top, top + Vector3(cos(a), 0.3, sin(a)) * 0.06, top + Vector3(cos(a + 1.2), 0.3, sin(a + 1.2)) * 0.06, c, 0.5, 0.5, 0.5)
	return _cerrar(luz, material(true), _cerrar(st, material()))

static func setas(semilla: int) -> ArrayMesh:
	var az := RandomNumberGenerator.new()
	az.seed = semilla
	var st := _nuevo()
	var luz := _nuevo()
	for i in 4:
		var p := Vector3(az.randf_range(-0.3, 0.3), 0, az.randf_range(-0.3, 0.3))
		var h := az.randf_range(0.12, 0.3)
		_palo(st, p, p + Vector3(0, h, 0), 0.03, 0.025, Color(0.7, 0.66, 0.55), 0.0, 0.0)
		for n in 7:
			var a := n * TAU / 7
			var b := (n + 1) * TAU / 7
			_tri(luz, p + Vector3(0, h + 0.09, 0), p + Vector3(sin(a) * 0.11, h, cos(a) * 0.11), p + Vector3(sin(b) * 0.11, h, cos(b) * 0.11), Color(0.15, 0.75, 0.8), 0.0, 0.0, 0.0)
	return _cerrar(luz, material(true), _cerrar(st, material()))

# por parcelas: lo que no está a la vista no se dibuja; lo menudo además se apaga a lo lejos
static func sembrar(padre: Node3D, malla: Mesh, sitios: Array, lejos := 0.0):
	var parcelas := {}
	for t in sitios:
		parcelas.get_or_add(Vector2i(floori(t.origin.x / 18.0), floori(t.origin.z / 18.0)), []).append(t)
	for c in parcelas:
		var lista: Array = parcelas[c]
		var centro := Vector3((c.x + 0.5) * 18.0, 0, (c.y + 0.5) * 18.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malla
		mm.instance_count = lista.size()
		for i in lista.size():
			var t: Transform3D = lista[i]
			t.origin -= centro
			mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = centro
		if lejos > 0.0:
			mi.visibility_range_end = lejos
			mi.visibility_range_end_margin = 12.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		padre.add_child(mi)
