extends RefCounted
# Lo que vuela se ve como el objeto de verdad (PK y addProj del original).
const Modelos = preload("res://scripts/modelos.gd")
const GIRAN := ["arrojadiza", "geoda"]   # dan volteretas en el aire
const MADERA := 0x9a8050
const HUESO := 0xd8ccb0

static func _mat(c, brilla := false) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c if c is Color else Color.hex((int(c) << 8) | 0xff)
	m.roughness = 0.85
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 0.25
	if brilla:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func _pieza(padre: Node3D, malla: Mesh, mat: Material, t: Transform3D = Transform3D.IDENTITY):
	var mi = MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.transform = t
	padre.add_child(mi)

static func _modelo(padre: Node3D, nombre: String, pos: Vector3, rot: Vector3, esc: float, mat: Material = null):
	var malla = Modelos.mx(nombre)
	if malla == null:
		return
	if mat == null:
		var m = Modelos.material_color()
		m.emission_enabled = true     # que se distinga en la oscuridad
		m.emission = Color(0.16, 0.13, 0.09)
		mat = m
	_pieza(padre, malla, mat, Transform3D(Basis.from_euler(rot, EULER_ORDER_XYZ).scaled_local(Vector3.ONE * esc), pos))

static func _cono(padre: Node3D, r: float, h: float, lados: int, c, z: float, punta := PI / 2):
	var m = CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = r
	m.height = h
	m.radial_segments = lados
	m.rings = 1
	_pieza(padre, m, _mat(c), Transform3D(Basis(Vector3.RIGHT, punta), Vector3(0, 0, z)))

# null = sigue siendo una bola de luz (hechizos)
static func crear(k: String, color: Color) -> Node3D:
	var n := Node3D.new()
	match k:
		"cuchillos":
			_modelo(n, "w_cuchillo", Vector3.ZERO, Vector3(PI / 2, 0, 0), 1.0)
		"arrojadiza":
			_modelo(n, "w_hachaA", Vector3(0, -0.2, 0), Vector3(0, -PI / 2, 0), 1.2)
		"jabalinas":
			_modelo(n, "w_lanza", Vector3.ZERO, Vector3(PI / 2, 0, 0), 0.62)
		"egida":
			_modelo(n, "w_lanza", Vector3.ZERO, Vector3(PI / 2, 0, 0), 0.9, _mat(0xffe08a, true))
		"calaveras":
			_modelo(n, "craneoQ", Vector3.ZERO, Vector3.ZERO, 1.25)
		"hielo":
			_modelo(n, "cristal", Vector3.ZERO, Vector3(PI / 2, 0, 0), 0.28, _mat(0x9fe8ff, true))
		"ballesta", "arco", "flecha", "dardo":
			var asta = CylinderMesh.new()
			asta.top_radius = 0.018
			asta.bottom_radius = 0.018
			asta.height = 0.8
			asta.radial_segments = 5
			_pieza(n, asta, _mat(MADERA), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
			_cono(n, 0.04, 0.14, 4, 0xc8d0d8, 0.45)
		"hueso":
			_cono(n, 0.075, 1.5, 5, HUESO, 0.0)
			for i in 4:
				_cono(n, 0.03, 0.24, 4, 0xb8ac90, -0.3 + i * 0.12, PI / 2 + 0.6)
		"grimorio":
			_cono(n, 0.05, 0.45, 4, HUESO, 0.0)
		"geoda":
			var roca = SphereMesh.new()
			roca.radius = 0.17
			roca.height = 0.34
			roca.radial_segments = 5
			roca.rings = 2
			var st = SurfaceTool.new()
			st.create_from(roca, 0)
			st.deindex()
			st.set_smooth_group(-1)
			st.generate_normals()
			_pieza(n, st.commit(), _mat(0x91877a))
			n.scale = Vector3.ONE * randf_range(0.82, 1.18)
		_:
			n.free()
			return null
	return n

# el +Z del objeto apunta hacia donde vuela
static func orientar(n: Node3D, vel: Vector3):
	if vel.length_squared() < 0.0001:
		return
	var d = vel.normalized()
	var arriba = Vector3.RIGHT if absf(d.y) > 0.99 else Vector3.UP
	n.basis = Basis.looking_at(-d, arriba).scaled_local(n.scale)

# el disco: la malla que se lleva en la mano, tumbada y girando
static func disco(malla: Mesh) -> Node3D:
	var raiz = Node3D.new()
	var bb = malla.get_aabb()
	var fino: int = bb.size.min_axis_index()
	var tumbar = Basis.IDENTITY
	if fino == 0:
		tumbar = Basis(Vector3.BACK, PI / 2)
	elif fino == 2:
		tumbar = Basis(Vector3.RIGHT, PI / 2)
	var m = Modelos.material_color()
	m.emission_enabled = true
	m.emission = Color(0.2, 0.26, 0.32)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var esc: float = 0.62 / maxf(0.01, bb.size[bb.size.max_axis_index()])
	var t = Transform3D(tumbar.scaled(Vector3.ONE * esc), Vector3.ZERO)
	t.origin = -(t.basis * bb.get_center())
	_pieza(raiz, malla, m, t)
	return raiz
