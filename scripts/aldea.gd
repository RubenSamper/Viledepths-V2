extends RefCounted
# La aldea del modo Horda: modelos «LowPoly Medieval Village Pack» de Quaternius (CC0),
# convertidos a datos/aldea.json con sus colores; las ventanas y el fuego van aparte para que brillen.
const ESCALA := 2.6
const ESCALA_COSAS := 5.0
const GIRO := {"House_2": PI, "Stable": PI / 2}    # hacia dónde tienen la puerta
static var _datos = null
static var _mallas := {}

static func datos() -> Dictionary:
	if _datos == null:
		_datos = JSON.parse_string(FileAccess.get_file_as_string("res://datos/aldea.json"))
	return _datos

# radio de choque de un edificio
static func radio(n: String) -> float:
	return {"Inn": 4.8, "Blacksmith": 4.2, "Mill": 3.3, "Bell_Tower": 2.6, "Stable": 4.6, "Sawmill": 4.4}.get(n, 3.2)

static func malla(n: String) -> ArrayMesh:
	if _mallas.has(n):
		return _mallas[n]
	var d: Dictionary = datos()[n]
	var m := ArrayMesh.new()
	var p := Marshalls.base64_to_raw(d.p).to_float32_array()
	var c := Marshalls.base64_to_raw(d.c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for v in p.size() / 3:
		st.set_color(Color8(c[v * 3], c[v * 3 + 1], c[v * 3 + 2]))
		st.add_vertex(Vector3(p[v * 3], p[v * 3 + 1], p[v * 3 + 2]))
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	st.commit(m)
	var l := Marshalls.base64_to_raw(d.l).to_float32_array()
	if not l.is_empty():
		var sl := SurfaceTool.new()
		sl.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in l.size() / 3:
			sl.add_vertex(Vector3(l[v * 3], l[v * 3 + 1], l[v * 3 + 2]))
		var luz := StandardMaterial3D.new()
		luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		luz.cull_mode = BaseMaterial3D.CULL_DISABLED
		luz.albedo_color = Color(2.6, 1.6, 0.55)
		sl.set_material(luz)
		sl.commit(m)
	_mallas[n] = m
	return m

static func poner(padre: Node3D, n: String, pos: Vector3, giro: float, escala: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla(n)
	mi.position = pos
	mi.rotation.y = giro
	mi.scale = Vector3.ONE * escala
	padre.add_child(mi)
	return mi
