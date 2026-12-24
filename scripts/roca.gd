extends RefCounted
# La roca del Núcleo pétreo: modelo y textura CC0 de Quaternius, los mismos del juego original.
const COLOR := Color("91877a")
static var _malla: ArrayMesh
static var _chica: ArrayMesh
static var _textura: Texture2D

# tam: 1 para las manos, 0.17 para la que vuela
static func malla(tam := 1.0) -> ArrayMesh:
	if tam == 1.0 and _malla != null:
		return _malla
	if tam != 1.0 and _chica != null:
		return _chica
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://datos/roca.json"))
	var p := Marshalls.base64_to_raw(d.p).to_float32_array()
	var u := Marshalls.base64_to_raw(d.uv).to_float32_array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for v in p.size() / 3:
		st.set_color(COLOR)
		st.set_uv(Vector2(u[v * 2], u[v * 2 + 1]))
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(Vector3(p[v * 3], p[v * 3 + 1], p[v * 3 + 2]) * tam)
	st.generate_normals()
	var m := st.commit()
	if tam == 1.0:
		_malla = m
	else:
		_chica = m
	return m

static func textura() -> Texture2D:
	var r := "res://datos/texturas/roca.png"
	if _textura == null and ResourceLoader.exists(r):
		_textura = load(r)
	if _textura == null:
		var img := Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(r)) == OK:
			img.generate_mipmaps()
			_textura = ImageTexture.create_from_image(img)
	return _textura
