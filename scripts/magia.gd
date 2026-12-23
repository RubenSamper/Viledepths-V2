extends Node3D
# Magia en las manos, al estilo de Skyrim: el elemento envuelve la mano, chisporrotea y estalla al lanzar.
# Va en el espacio de la cámara, con la misma proyección que los brazos (manos.gd).
const Particulas = preload("res://scripts/particulas.gd")
const MAX := 600
# núcleo, color vivo, color claro
const ELEM := {
	"fuego": [0xff5a10, 0xffb040, 0xfff0b0],
	"hielo": [0x58c8ff, 0xa8e8ff, 0xf0fcff],
	"rayo": [0x4a78ff, 0x9ac4ff, 0xf4f8ff],
	"luz": [0x48e878, 0xffe080, 0xfffbe0],
	"vacio": [0x7a28d0, 0xc070ff, 0xf0d0ff],
	"drenar": [0xc01028, 0xff4058, 0xffc0b8],
	"calaveras": [0x38c850, 0x90ff70, 0xe8ffd8],
	"baculo": [0xb030e0, 0xe878ff, 0xffe0ff],
	"grimorio": [0xc0a870, 0xe8dcb0, 0xffffff],
}
var mm: MultiMesh
var arcos := ImmediateMesh.new()
var luz := OmniLight3D.new()
var vivas := []
var resto := [0.0, 0.0]
var arco_t := 0.0
var ataque = null
var destello := 0.0

func _ready():
	var img := Image.new()
	img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://datos/fx.png"))
	img.generate_mipmaps()
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D mapa : filter_linear_mipmap, repeat_disable;
varying vec4 c;
varying vec2 celda;
void vertex() {
	c = COLOR;
	celda = INSTANCE_CUSTOM.xy;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.xy *= 1.3965;
	POSITION.z = mix(POSITION.z, POSITION.w, 0.9);
}
void fragment() {
	float l = texture(mapa, (celda + vec2(0.016) + UV * 0.968) * vec2(0.125, 0.25)).r;
	ALBEDO = c.rgb * l * c.a;
}
"""
	var mat = ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = 8
	mat.set_shader_parameter("mapa", ImageTexture.create_from_image(img))
	var cuad = QuadMesh.new()
	cuad.size = Vector2.ONE
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = cuad
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	var mi = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
	add_child(mi)
	var sa = Shader.new()
	sa.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.xy *= 1.3965;
	POSITION.z = mix(POSITION.z, POSITION.w, 0.9);
}
void fragment() {
	ALBEDO = COLOR.rgb * 2.2;
}
"""
	var ma = ShaderMaterial.new()
	ma.shader = sa
	ma.render_priority = 9
	var rayos = MeshInstance3D.new()
	rayos.mesh = arcos
	rayos.material_override = ma
	rayos.extra_cull_margin = 10.0
	add_child(rayos)
	luz.omni_range = 7.0
	luz.omni_attenuation = 1.4
	luz.light_energy = 0.0
	add_child(luz)

func _p(n: String, pos: Vector3, c, o: Dictionary):
	if vivas.size() >= MAX:
		vivas.pop_front()
	vivas.append({"k": maxi(0, Particulas.NOMBRES.find(n)), "p": pos, "v": o.get("v", Vector3.ZERO), "g": o.get("g", Vector3.ZERO),
		"t": 0.0, "vida": o.get("vida", 0.5), "s": o.get("s", 0.1), "s1": o.get("s1", o.get("s", 0.1)),
		"c": Particulas.hex(c).srgb_to_linear() * float(o.get("brillo", 1.6)), "a": o.get("a", 1.0),
		"rot": o.get("rot", randf() * TAU), "vr": o.get("vr", 0.0), "alto": o.get("alto", 1.0)})

static func _azar(r: float) -> Vector3:
	return Vector3(randf_range(-r, r), randf_range(-r, r), randf_range(-r, r))

# fuentes: [{p: posición en la cámara, f: fuerza 0..1}]
func actualizar(dt: float, b: String, fuentes: Array, A):
	var e = ELEM.get(b)
	var nuevo: bool = A != null and not is_same(A, ataque)
	if nuevo and (b == "hielo" or b == "drenar") and A.dur < 0.3:
		# los continuos no estallan a cada pulso
		nuevo = false
		destello = maxf(destello, 0.3)
	ataque = A
	if e != null and nuevo:
		destello = 1.0
		for f in fuentes:
			_estallar(b, e, f.p)
	destello = maxf(0.0, destello - dt * 3.0)
	if e != null:
		var centro := Vector3.ZERO
		for i in mini(2, fuentes.size()):
			var f = fuentes[i]
			centro += f.p
			resto[i] += dt * (1.0 + f.f * 1.6)
			while resto[i] > 1.0 / 60.0:
				resto[i] -= 1.0 / 60.0
				_emitir(b, e, f.p, 1.0 + f.f * 0.7)
		if fuentes.size() > 0:
			var t = Time.get_ticks_msec() / 1000.0
			luz.position = centro / mini(2, fuentes.size()) + Vector3(0, 0.1, 0.05)
			luz.light_color = Particulas.hex(e[1])
			luz.light_energy = 1.1 + sin(t * 17.0) * 0.15 + sin(t * 7.3) * 0.15 + destello * 4.0
		else:
			luz.light_energy = 0.0
	else:
		luz.light_energy = 0.0
	_rayos(dt, b, e, fuentes)
	_mover(dt)

func _emitir(b: String, e: Array, p: Vector3, k: float):
	# corazón que late
	_p("light_02", p + _azar(0.008), e[0], {"s": randf_range(0.13, 0.17) * k, "vida": 0.07, "a": 0.32})
	if randf() < 0.35:
		_p("flare_01", p, e[2], {"s": randf_range(0.07, 0.11) * k, "vida": 0.08, "a": 0.55})
	match b:
		"fuego":
			_p(["flame_02", "fire_01"].pick_random(), p + _azar(0.035) + Vector3(0, -0.02, 0), e[0], {"s": 0.11 * k, "s1": 0.025, "vida": randf_range(0.3, 0.55), "v": Vector3(randf_range(-0.04, 0.04), randf_range(0.18, 0.38), 0), "rot": randf_range(-0.35, 0.35), "vr": randf_range(-1.2, 1.2), "a": 0.8, "alto": 1.3})
			if randf() < 0.6:
				_p(["flame_02", "fire_01"].pick_random(), p + _azar(0.022), e[1], {"s": 0.07 * k, "s1": 0.01, "vida": 0.28, "v": Vector3(0, randf_range(0.12, 0.25), 0), "rot": randf_range(-0.3, 0.3), "a": 0.85})
			if randf() < 0.3:
				_p("light_02", p + _azar(0.05), e[1], {"s": 0.016, "s1": 0.004, "vida": randf_range(0.6, 1.1), "v": Vector3(randf_range(-0.12, 0.12), randf_range(0.15, 0.4), randf_range(-0.08, 0.08)), "g": Vector3(0, 0.1, 0), "brillo": 3.0})
		"hielo":
			if randf() < 0.55:
				_p("smoke_08", p + _azar(0.05), e[0], {"s": 0.07, "s1": 0.17 * k, "vida": 0.8, "v": Vector3(randf_range(-0.07, 0.07), randf_range(-0.12, 0.02), 0), "vr": randf_range(-1.0, 1.0), "a": 0.4})
			if randf() < 0.4:
				_p("star_04", p + _azar(0.09 * k), e[2], {"s": 0.005, "s1": 0.05, "vida": 0.3, "vr": 3.0, "a": 0.9})
			var a = randf() * TAU
			_p("spark_01", p + Vector3(cos(a), sin(a) * 0.5, sin(a) * 0.4) * 0.085 * k, e[1], {"s": 0.022, "s1": 0.004, "vida": 0.4, "v": Vector3(-sin(a), cos(a) * 0.5, 0) * 0.25})
		"rayo":
			if randf() < 0.5:
				_p("spark_05", p + _azar(0.06 * k), e[2], {"s": randf_range(0.05, 0.11), "vida": 0.07, "a": 0.9})
			if randf() < 0.2:
				_p("light_02", p, e[2], {"s": 0.012, "vida": 0.3, "v": _azar(0.55), "g": Vector3(0, -0.9, 0), "brillo": 3.0})
		"luz":
			if randf() < 0.45:
				_p("light_02", p + _azar(0.07), e[1] if randf() < 0.6 else e[0], {"s": 0.026, "s1": 0.006, "vida": 0.9, "v": Vector3(randf_range(-0.04, 0.04), randf_range(0.08, 0.2), 0), "brillo": 2.4})
			if randf() < 0.07:
				_p("magic_02", p, e[1], {"s": 0.09, "s1": 0.24 * k, "vida": 0.7, "vr": 2.2, "a": 0.45})
			if randf() < 0.1:
				_p("star_06", p, e[2], {"s": 0.06, "s1": 0.17 * k, "vida": 0.35, "vr": 1.0, "a": 0.6})
		"vacio", "baculo":
			if randf() < 0.3:
				_p(["twirl_01", "twirl_02", "twirl_03"].pick_random(), p, e[0], {"s": 0.26 * k, "s1": 0.07, "vida": 0.55, "vr": -7.0, "a": 0.6})
			var d = _azar(1.0).normalized() * 0.14 * k
			_p("light_02", p + d, e[1], {"s": 0.024, "s1": 0.006, "vida": 0.34, "v": -d / 0.34, "brillo": 2.6})
		"drenar":
			if randf() < 0.5:
				_p("smoke_08", p + _azar(0.04), e[0], {"s": 0.12 * k, "s1": 0.05, "vida": 0.6, "v": Vector3(randf_range(-0.1, 0.1), randf_range(-0.03, 0.14), 0), "vr": randf_range(-3.0, 3.0), "a": 0.65})
			var d = _azar(1.0).normalized() * 0.17
			_p("trace_03", p + d, e[1], {"s": 0.035, "s1": 0.012, "vida": 0.4, "v": -d / 0.4 + Vector3(-d.y, d.x, 0) * 1.5, "brillo": 2.2})
		"calaveras":
			_p("smoke_08" if randf() < 0.5 else "flame_02", p + _azar(0.035), e[0], {"s": 0.10 * k, "s1": 0.03, "vida": 0.55, "v": Vector3(randf_range(-0.07, 0.07), randf_range(0.1, 0.26), 0), "rot": randf_range(-0.6, 0.6), "vr": randf_range(-2.0, 2.0), "a": 0.55})
			if randf() < 0.15:
				_p("light_02", p + _azar(0.09), e[2], {"s": 0.018, "vida": 0.9, "v": _azar(0.1), "brillo": 2.8})
		"grimorio":
			if randf() < 0.35:
				_p("spark_01", p + _azar(0.08), e[1], {"s": 0.035, "s1": 0.006, "vida": 0.8, "v": Vector3(0, randf_range(0.05, 0.16), 0), "vr": 2.0})

func _estallar(b: String, e: Array, p: Vector3):
	_p("star_09", p, e[2], {"s": 0.12, "s1": 0.55, "vida": 0.18, "a": 0.8})
	_p("circle_03", p, e[1], {"s": 0.08, "s1": 0.62, "vida": 0.35, "a": 0.8})
	_p("magic_03", p, e[0], {"s": 0.2, "s1": 0.42, "vida": 0.3, "vr": 5.0, "a": 0.8})
	var llama: String = {"fuego": "flame_02", "hielo": "star_04", "rayo": "spark_05", "drenar": "smoke_08", "calaveras": "smoke_08"}.get(b, "light_02")
	for i in 18:
		var d = Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.7), randf_range(-1.0, -0.2)).normalized()
		_p(llama, p, e[1] if i % 3 else e[2], {"s": randf_range(0.05, 0.11), "s1": 0.01, "vida": randf_range(0.2, 0.45), "v": d * randf_range(0.5, 1.5), "vr": randf_range(-5.0, 5.0), "brillo": 2.2})

# arcos eléctricos: saltan alrededor de cada mano y de una mano a la otra
func _rayos(dt: float, b: String, e, fuentes: Array):
	arco_t -= dt
	var vivos: bool = e != null and (b == "rayo" or (b == "baculo" and destello > 0.0))
	if not vivos:
		arcos.clear_surfaces()
		return
	if arco_t > 0.0:
		return
	arco_t = 0.045
	arcos.clear_surfaces()
	if fuentes.is_empty():
		return
	var c: Color = Particulas.hex(e[1]).srgb_to_linear()
	arcos.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in fuentes:
		for i in 4 + int(destello * 4):
			var d = _azar(1.0).normalized() * randf_range(0.08, 0.17) * (1.0 + destello)
			_quebrado(f.p, f.p + d, c, 0.0045)
	if fuentes.size() > 1 and randf() < 0.65:
		_quebrado(fuentes[0].p, fuentes[1].p, c, 0.0035)
	arcos.surface_end()

func _quebrado(a: Vector3, b: Vector3, c: Color, g: float):
	var n = 6
	var antes = a
	for i in range(1, n + 1):
		var q = a.lerp(b, float(i) / n)
		if i < n:
			q += _azar(a.distance_to(b) * 0.14)
		var lado = (q - antes).cross(-q).normalized() * g * (1.0 - 0.6 * float(i) / n)
		for v in [antes - lado, antes + lado, q + lado, antes - lado, q + lado, q - lado]:
			arcos.surface_set_color(c)
			arcos.surface_add_vertex(v)
		antes = q

func _mover(dt: float):
	var n := 0
	for i in range(vivas.size() - 1, -1, -1):
		var q = vivas[i]
		q.t += dt
		if q.t >= q.vida:
			vivas.remove_at(i)
			continue
		q.v += q.g * dt
		q.p += q.v * dt
		q.rot += q.vr * dt
		var f: float = q.t / q.vida
		var s: float = maxf(0.001, lerpf(q.s, q.s1, f))
		var a: float = q.a * minf(1.0, f * 8.0 + 0.3) * minf(1.0, (1.0 - f) * 2.2)
		var base = Basis(Vector3(0, 0, 1), q.rot).scaled_local(Vector3(s, s * q.alto, 1))
		mm.set_instance_transform(n, Transform3D(base, q.p))
		mm.set_instance_color(n, Color(q.c.r, q.c.g, q.c.b, a))
		mm.set_instance_custom_data(n, Color(q.k % 8, q.k >> 3, 0, 0))
		n += 1
	mm.visible_instance_count = n
