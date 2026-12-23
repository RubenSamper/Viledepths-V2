class_name Modelos
extends RefCounted
# Carga los modelos originales: MX (colores por vértice), monsters.js (fotogramas) y rigs.js (esqueletos)
static var _mx = null
static var _mon = null
static var _rig = null
static var _cache := {}

static func mx_datos():
	if _mx == null:
		_mx = D.cargar("modelos")
	return _mx

static func material_color(tinte := Color.WHITE) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = tinte
	m.roughness = 0.85
	return m

static func _s16(b: PackedByteArray, i: int) -> int:
	return b.decode_s16(i * 2)

static func mx(nombre: String) -> ArrayMesh:
	var k = "mx:" + nombre
	if _cache.has(k):
		return _cache[k]
	var d = mx_datos().get(nombre)
	if d == null:
		return null
	var q = Marshalls.base64_to_raw(d.p)
	var c = Marshalls.base64_to_raw(d.c)
	var n = q.size() / 6
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for t in range(0, n - 2, 3):
		for v in [t, t + 2, t + 1]:
			st.set_color(Color8(c[v * 3], c[v * 3 + 1], c[v * 3 + 2]))
			st.add_vertex(Vector3(_s16(q, v * 3), _s16(q, v * 3 + 1), _s16(q, v * 3 + 2)) * (float(d.s) / 32767.0))
	st.generate_normals()
	st.set_material(material_color())
	_cache[k] = st.commit()
	return _cache[k]

static func pieza(nombre: String) -> MeshInstance3D:
	var i = MeshInstance3D.new()
	i.mesh = mx(nombre)
	return i

# ---------- monstruos por fotogramas: posiciones y normales en texturas, interpoladas en el shader
const SHADER_MON = """
shader_type spatial;
render_mode cull_disabled%s;
uniform sampler2D pos_tex : filter_nearest;
uniform sampler2D nor_tex : filter_nearest;
uniform sampler2D albedo : source_color, filter_nearest_mipmap;
uniform sampler2D brillo : source_color, hint_default_black, filter_nearest;
uniform vec3 tinte : source_color = vec3(1.0);
uniform vec3 emision : source_color = vec3(0.0);
uniform float opacidad = 1.0;
instance uniform int fa = 0;
instance uniform int fb = 0;
instance uniform float mezcla = 0.0;
instance uniform float destello = 0.0;
void vertex() {
	VERTEX = mix(texelFetch(pos_tex, ivec2(VERTEX_ID, fa), 0).xyz, texelFetch(pos_tex, ivec2(VERTEX_ID, fb), 0).xyz, mezcla);
	NORMAL = normalize(mix(texelFetch(nor_tex, ivec2(VERTEX_ID, fa), 0).xyz, texelFetch(nor_tex, ivec2(VERTEX_ID, fb), 0).xyz, mezcla));
}
void fragment() {
	ALBEDO = texture(albedo, UV).rgb * tinte * 1.5;
	ROUGHNESS = 0.8;
	EMISSION = texture(brillo, UV).rgb * 2.2 + emision + vec3(destello);
	%s
}
"""

static func mon_datos():
	if _mon == null:
		_mon = D.cargar("monstruos")
	return _mon

static func _tex_png(b64: String) -> ImageTexture:
	var img = Image.new()
	img.load_png_from_buffer(Marshalls.base64_to_raw(b64))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _monstruo(nombre: String) -> Dictionary:
	var k = "mon:" + nombre
	if _cache.has(k):
		return _cache[k]
	var K = mon_datos().MONS[nombre]
	var d = mon_datos().MON[K.m]
	var q = Marshalls.base64_to_raw(d.p)
	var V = int(d.v)
	var F = int(d.f)
	var ix = Marshalls.base64_to_raw(d.i)
	var uvb = Marshalls.base64_to_raw(d.u).to_float32_array()
	var indices = PackedInt32Array()
	for i in ix.size() / 2:
		indices.append(ix.decode_u16(i * 2))
	var uvs = PackedVector2Array()
	for i in V:
		uvs.append(Vector2(uvb[i * 2], uvb[i * 2 + 1]))
	var P = PackedVector3Array()
	P.resize(V * F)
	var lo = 1e9
	var hi = -1e9
	var idle = int(d.c.get("idle", d.c.get("walk"))[0])
	for f in F:
		for v in V:
			var a = (f * V + v) * 3
			var x = q[a] * d.s[0] + d.o[0]
			var y = q[a + 1] * d.s[1] + d.o[1]
			var z = q[a + 2] * d.s[2] + d.o[2]
			P[f * V + v] = Vector3(y, z, x)
			if f == idle:
				lo = minf(lo, z)
				hi = maxf(hi, z)
	var N = PackedVector3Array()
	N.resize(V * F)
	for f in F:
		var acc = {}
		var o = f * V
		for i in range(0, indices.size(), 3):
			var a = P[o + indices[i]]
			# mismas normales que el original (índices 1 y 2 intercambiados)
			var nrm = (P[o + indices[i + 2]] - a).cross(P[o + indices[i + 1]] - a)
			for j in 3:
				var key = P[o + indices[i + j]]
				acc[key] = acc.get(key, Vector3.ZERO) + nrm
		for v in V:
			N[o + v] = acc.get(P[o + v], Vector3.UP).normalized()
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P.slice(0, V)
	arr[Mesh.ARRAY_NORMAL] = N.slice(0, V)
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var op = float(K.get("op", 1.0))
	var sh = Shader.new()
	sh.code = SHADER_MON % ([", blend_mix, depth_draw_opaque", "ALPHA = opacidad;"] if op < 1 else ["", ""])
	var mat = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("pos_tex", ImageTexture.create_from_image(Image.create_from_data(V, F, false, Image.FORMAT_RGBF, P.to_byte_array())))
	mat.set_shader_parameter("nor_tex", ImageTexture.create_from_image(Image.create_from_data(V, F, false, Image.FORMAT_RGBF, N.to_byte_array())))
	mat.set_shader_parameter("albedo", _tex_png(d.t))
	if d.get("e"):
		mat.set_shader_parameter("brillo", _tex_png(d.e))
	mat.set_shader_parameter("tinte", D.col(K.get("tint", 0xffffff)))
	mat.set_shader_parameter("emision", D.col(K.get("glow", 0)))
	mat.set_shader_parameter("opacidad", op)
	mesh.surface_set_material(0, mat)
	_cache[k] = {"mesh": mesh, "lo": lo, "hi": hi, "c": d.c, "K": K}
	return _cache[k]

# ---------- esqueletos
static func rig_datos():
	if _rig == null:
		_rig = D.cargar("esqueletos")
	return _rig

const Aspecto = preload("res://scripts/aspecto.gd")

static func _malla_piel(d, mat: Material, tinte := []) -> ArrayMesh:
	var q = Marshalls.base64_to_raw(d.p)
	var nr = Marshalls.base64_to_raw(d.m)
	var c = Marshalls.base64_to_raw(d.c)
	var j = Marshalls.base64_to_raw(d.j)
	var w = Marshalls.base64_to_raw(d.w)
	var ix = Marshalls.base64_to_raw(d.i)
	var n = int(d.n)
	var P = PackedVector3Array()
	var N = PackedVector3Array()
	var C = PackedColorArray()
	var J = PackedInt32Array()
	var Wt = PackedFloat32Array()
	for i in n:
		P.append(Vector3(q.decode_s16(i * 6), q.decode_s16(i * 6 + 2), q.decode_s16(i * 6 + 4)) * (float(d.s) / 32767.0))
		N.append(Vector3(nr.decode_s8(i * 3), nr.decode_s8(i * 3 + 1), nr.decode_s8(i * 3 + 2)) / 127.0)
		var col := Color8(c[i * 3], c[i * 3 + 1], c[i * 3 + 2])
		if not tinte.is_empty():   # [clase, piel, traje, huesos: cabeza, mano izq., mano der.]
			if tinte[1] > 0 and (j[i * 2] == tinte[4] or j[i * 2] == tinte[5]):
				col = Aspecto.PIELES[tinte[1]]
			else:
				col = Aspecto.vertice(col, j[i * 2] == tinte[3], tinte[0], tinte[1], tinte[2])
		C.append(col)
		J.append_array([j[i * 2], j[i * 2 + 1], 0, 0])
		Wt.append_array([w[i] / 255.0, 1.0 - w[i] / 255.0, 0.0, 0.0])
	var I = PackedInt32Array()
	for i in range(0, ix.size() / 2, 3):
		I.append_array([ix.decode_u16(i * 2), ix.decode_u16(i * 2 + 4), ix.decode_u16(i * 2 + 2)])
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_BONES] = J
	arr[Mesh.ARRAY_WEIGHTS] = Wt
	arr[Mesh.ARRAY_INDEX] = I
	var m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m

static func clip(n: String) -> Dictionary:
	var k = "clip:" + n
	if not _cache.has(k):
		var c = rig_datos().clips[n]
		var qb = Marshalls.base64_to_raw(c.q)
		var q = PackedFloat32Array()
		for i in qb.size() / 2:
			q.append(qb.decode_s16(i * 2) / 32767.0)
		_cache[k] = {"T": float(c.T), "F": int(c.F), "q": q, "p": Marshalls.base64_to_raw(c.p).to_float32_array()}
	return _cache[k]

static func crear(nombre: String) -> Modelo:
	var m = Modelo.new()
	if mon_datos().SKINS.has(nombre):
		m.montar_esqueleto(mon_datos().SKINS[nombre])
	elif mon_datos().MONS.has(nombre):
		m.montar_fotogramas(_monstruo(nombre))
	else:
		m.montar_esqueleto(mon_datos().SKINS["osario"])
	return m
