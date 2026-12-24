extends Node3D
# efectos.js y hechizos.js: partículas con textura (Particle Pack de Kenney, CC0) en dos tandas,
# brillo que suma y humo/polvo normal.
const NOMBRES := ["twirl_01", "twirl_02", "twirl_03", "slash_01", "slash_02", "slash_03", "slash_04", "circle_02", "circle_03", "circle_05", "star_06", "star_08", "star_09", "spark_05", "spark_01", "smoke_04", "smoke_07", "smoke_10", "scorch_02", "dirt_02", "dirt_03", "magic_03", "light_02", "flame_02", "flare_01", "muzzle_02", "trace_03", "magic_02", "fire_01", "scratch_01", "star_04", "smoke_08"]
const MAX := 700
const SPF := {
	"fuego": {"c": 0xff5a14, "c2": 0xffc060, "tr": ["flame_02", "fire_01"], "sm": 0x3a2418, "halo": 1.1},
	"hielo": {"c": 0x9fe8ff, "c2": 0xe8fbff, "tr": ["spark_05", "star_04"], "halo": 0.9},
	"baculo": {"c": 0xd040ff, "c2": 0xffb0ff, "tr": ["magic_02", "star_06"], "sm": 0x2a1238, "halo": 1.6},
	"calaveras": {"c": 0x7dff5a, "c2": 0xd8ffc0, "tr": ["smoke_08", "light_02"], "sm": 0x16301a, "halo": 1.1},
	"hueso": {"c": 0xd8c0ff, "c2": 0xffffff, "tr": ["trace_03"], "halo": 0.6},
	"grimorio": {"c": 0xe8dcb0, "c2": 0xffffff, "tr": ["spark_01"], "halo": 0.35},
	"luz": {"c": 0x6dff8a, "c2": 0xe8ffe0, "tr": ["light_02", "star_06"], "halo": 0.9},
}
var vivas := []
var luego := []     # [segundos, Callable] (los setTimeout del original)
var mallas := []

func _ready():
	var img := Image.new()
	img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://datos/fx.png"))
	img.generate_mipmaps()
	var tex = ImageTexture.create_from_image(img)
	for suma in [true, false]:
		var sh = Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, %s;
uniform sampler2D mapa : filter_linear_mipmap, repeat_disable;
varying vec4 c;
varying vec2 celda;
void vertex() {
	c = COLOR;
	celda = INSTANCE_CUSTOM.xy;
}
void fragment() {
	float l = texture(mapa, (celda + vec2(0.016) + UV * 0.968) * vec2(0.125, 0.25)).r;
	%s
}
""" % (["blend_add", "ALBEDO = c.rgb * l * c.a;"] if suma else ["blend_mix", "ALBEDO = c.rgb; ALPHA = l * c.a;"])
		var mat = ShaderMaterial.new()
		mat.shader = sh
		mat.render_priority = 6 if suma else 5
		mat.set_shader_parameter("mapa", tex)
		var cuad = QuadMesh.new()
		cuad.size = Vector2.ONE
		var mm = MultiMesh.new()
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
		mi.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 300, 4000))
		add_child(mi)
		mallas.append(mm)

static func hex(n) -> Color:
	if n is Color:
		return n
	return Color.hex((int(n) << 8) | 0xff)

func fx(n: String, x: float, y: float, z: float, o: Dictionary = {}):
	var k = NOMBRES.find(n)
	if k < 0:
		return null
	if vivas.size() >= MAX * 1.8:
		vivas.pop_front()
	var suma: bool = o.get("add", true)
	var c: Color = hex(o.get("c", 0xffffff)).srgb_to_linear()
	if suma:
		var g: float = o.get("glow", 1.6)
		c = Color(c.r * g, c.g * g, c.b * g)
	var q = {
		"k": k, "x": x, "y": y + Gen.alto(x, z), "z": z, "t": 0.0, "life": float(o.get("life", 0.5)), "s": float(o.get("s", 1.0)),
		"s1": float(o.get("s1", o.get("s", 1.0))), "c": c, "a": float(o.get("a", 1.0)), "rot": float(o.get("rot", randf() * TAU)),
		"vr": float(o.get("vr", 0.0)), "vx": float(o.get("vx", 0.0)), "vy": float(o.get("vy", 0.0)), "vz": float(o.get("vz", 0.0)),
		"g": float(o.get("g", 0.0)), "flat": o.get("flat", false), "add": suma, "sx": float(o.get("sx", 1.0)), "follow": o.get("follow"),
		"fy": float(o.get("fy", 0.0)), "yaw": float(o.get("yaw", 0.0)), "fin": float(o.get("fin", 0.55)), "tilt": float(o.get("tilt", 0.0)),
	}
	vivas.append(q)
	return q

func _process(dt):
	for i in range(luego.size() - 1, -1, -1):
		luego[i][0] -= dt
		if luego[i][0] <= 0:
			var fn: Callable = luego[i][1]
			luego.remove_at(i)
			fn.call()
	var cam = get_viewport().get_camera_3d()
	var mira: Basis = cam.global_transform.basis.orthonormalized() if cam != null else Basis.IDENTITY
	var n := [0, 0]
	for i in range(vivas.size() - 1, -1, -1):
		var q = vivas[i]
		q.t += dt
		if q.t >= q.life:
			vivas.remove_at(i)
			continue
		q.vy -= q.g * dt
		q.x += q.vx * dt
		q.y += q.vy * dt
		q.z += q.vz * dt
		q.rot += q.vr * dt
		if q.follow != null:
			q.x = q.follow.x
			q.z = q.follow.z
			q.y = q.follow.get("y", 0.0) + q.fy
		var f: float = q.t / q.life
		var s: float = maxf(0.001, lerpf(q.s, q.s1, 1 - (1 - f) * (1 - f)))
		var a: float = q.a * minf(1, f * 12) * (1.0 if f < q.fin else 1 - (f - q.fin) / (1 - q.fin))
		var b: int = 0 if q.add else 1
		var j: int = n[b]
		if j >= MAX:
			continue
		n[b] = j + 1
		var base: Basis = Basis.from_euler(Vector3(-PI / 2 + q.tilt, q.yaw, 0), EULER_ORDER_YXZ) if q.flat else mira
		base = (base * Basis(Vector3(0, 0, 1), q.rot)).scaled_local(Vector3(s * q.sx, s, 1))
		var mm: MultiMesh = mallas[b]
		mm.set_instance_transform(j, Transform3D(base, Vector3(q.x, q.y, q.z)))
		mm.set_instance_color(j, Color(q.c.r, q.c.g, q.c.b, a))
		mm.set_instance_custom_data(j, Color(q.k % 8, q.k >> 3, 0, 0))
	for b in 2:
		mallas[b].visible_instance_count = n[b]

func limpiar():
	vivas.clear()
	luego.clear()

# ---------- recetas
static func rnd(a: float, b: float) -> float:
	return randf_range(a, b)

# giro completo: remolinos tumbados a la altura de la cintura, chispas y anillo final
func spin(x: float, y: float, z: float, R: float, c, T: float, quien = null):
	for par in [["twirl_02", 2.2, 1.0], ["twirl_03", 2.0, 1.25], ["twirl_01", 1.7, 0.8]]:
		fx(par[0], x, y, z, {"flat": true, "s": R * par[1] * 0.7, "s1": R * par[1], "life": T + 0.12, "c": c,
			"a": 0.5 if par[0] == "twirl_01" else 0.32, "vr": -TAU / T * par[2], "follow": quien,
			"fy": y - (quien.get("y", 0.0) if quien != null else 0.0) - (0.3 if quien != null else 0.0), "fin": 0.6, "glow": 1.2})
	for i in 6:
		luego.append([i * T * 0.16, func():
			var p = quien if quien != null else {"x": x, "z": z}
			var a = randf() * TAU
			fx("star_04", p.x + sin(a) * R * 0.85, y + rnd(-0.2, 0.2), p.z + cos(a) * R * 0.85, {"s": 0.5, "s1": 0.1, "life": 0.25})])
	luego.append([T * 0.85, func():
		var p = quien if quien != null else {"x": x, "z": z}
		fx("circle_03", p.x, 0.08, p.z, {"flat": true, "s": R * 0.6, "s1": R * 2.4, "life": 0.35, "c": c, "fin": 0.2})
		fx("smoke_10", p.x, 0.12, p.z, {"flat": true, "s": R * 0.8, "s1": R * 2.2, "life": 0.7, "c": 0x8a8070, "add": false, "a": 0.45})])

# golpe contra el suelo: destello, onda, grieta quemada, tierra y humo
func slam(x: float, z: float, R: float, c):
	fx("star_09", x, 0.35, z, {"s": 1, "s1": 2.4, "life": 0.16, "c": c, "a": 0.55})
	fx("circle_02", x, 0.1, z, {"flat": true, "s": 1, "s1": R * 2.6, "life": 0.45, "c": c, "fin": 0.3})
	fx("magic_02", x, 0.09, z, {"flat": true, "s": R * 1.6, "s1": R * 2, "life": 0.9, "c": c, "vr": 1.5, "a": 0.8})
	fx("scorch_02", x, 0.06, z, {"flat": true, "s": R * 1.3, "life": 6, "c": 0x0c0806, "add": false, "a": 0.75, "fin": 0.7})
	for i in 3:
		var a = rnd(0, TAU)
		fx("spark_05", x + sin(a) * R * 0.6, 1, z + cos(a) * R * 0.6, {"s": 1.8, "sx": 0.45, "life": 0.2, "c": c, "a": 0.6, "rot": rnd(-0.3, 0.3)})
	for i in 9:
		var a = float(i) / 9 * TAU
		fx("smoke_07", x + sin(a) * R * 0.5, 0.5, z + cos(a) * R * 0.5, {"s": 1.4, "s1": 3, "life": 1.3, "c": 0x7a6e5e, "add": false, "a": 0.5, "vx": sin(a) * 2.5, "vz": cos(a) * 2.5, "vy": 0.6, "vr": rnd(-1, 1)})
	for i in 6:
		fx("dirt_02", x + rnd(-1, 1), 0.4, z + rnd(-1, 1), {"s": rnd(0.6, 1.1), "life": 0.9, "c": 0x5a4a38, "add": false, "vy": rnd(4, 7), "vx": rnd(-3, 3), "vz": rnd(-3, 3), "g": 16, "vr": rnd(-6, 6)})

# embestida: estela de humo y polvo detrás
func carga(x: float, z: float, yaw: float, c):
	fx("smoke_04", x + rnd(-0.3, 0.3), 0.35, z + rnd(-0.3, 0.3), {"s": 0.8, "s1": 2, "life": 0.7, "c": 0x8a7e6a, "add": false, "a": 0.45, "vy": 0.5})
	if randf() < 0.6:
		fx("trace_03", x - sin(yaw) * 0.6, 1.1 + rnd(-0.3, 0.3), z - cos(yaw) * 0.6, {"s": 1.6, "sx": 0.35, "life": 0.18, "c": c, "rot": PI / 2})

# golpe que entra: tajo y chispa
func golpe(x: float, y: float, z: float, c = 0xfff0d0, fuerte := false):
	fx("slash_02" if randf() < 0.5 else "slash_04", x, y, z, {"s": 1.6 if fuerte else 1.1, "s1": 2.0 if fuerte else 1.4, "life": 0.16, "c": c, "rot": rnd(-1.2, 1.2)})
	fx("star_04", x, y, z, {"s": 1.0 if fuerte else 0.6, "s1": 0.1, "life": 0.12})

# impacto según el tipo de arma (clases.js weaponHitFx)
func golpe_arma(x: float, y: float, z: float, wd: Dictionary, yaw: float):
	var c = wd.get("col", 0xfff0d0)
	var t = wd.get("t", "")
	if t == "melee":
		var fuerte: bool = wd.has("heavy")
		fx("slash_0%d" % (1 + randi() % 4), x, y, z, {"s": 1.1 if fuerte else 0.75, "s1": 1.9 if fuerte else 1.4, "life": 0.16, "c": c, "rot": rnd(-0.8, 0.8), "glow": 2})
		if fuerte:
			fx("star_08", x, y, z, {"s": 0.6, "s1": 1.3, "life": 0.14, "c": c})
		else:
			fx("spark_05", x, y, z, {"s": 0.35, "s1": 0.7, "life": 0.12})
	elif t == "shot" and not wd.has("hand"):
		fx("spark_01", x, y, z, {"s": 0.3, "s1": 0.75, "life": 0.12, "c": 0xffe0a0})
		fx("scratch_01", x, y, z, {"s": 0.4, "s1": 0.6, "life": 0.18, "c": 0xffd0a0, "rot": yaw})
	elif t == "tumba":
		fx("magic_02", x, y, z, {"s": 0.5, "s1": 1, "life": 0.25, "c": 0x7dff5a})

func muerte(x: float, z: float, h: float, grande: bool, huesos: bool):
	var sc = 2.2 if grande else 1.0
	var sh = 0xcfe8ff if huesos else 0xff6a4a
	fx("star_08", x, h * 0.6, z, {"s": 1.4 * sc, "s1": 0.2, "life": 0.2, "c": sh})
	fx("circle_05", x, h * 0.55, z, {"s": 1.6 * sc, "s1": 2.8 * sc, "life": 0.3, "c": sh, "a": 0.6})
	fx("smoke_10", x, 0.1, z, {"flat": true, "s": 0.8 * sc, "s1": 3 * sc, "life": 1, "c": 0xb0a890 if huesos else 0x4a3a32, "add": false, "a": 0.55, "fin": 0.4})
	for i in (12 if grande else 5):
		fx("smoke_04" if i % 2 else "smoke_08", x + rnd(-0.4, 0.4) * sc, rnd(0.3, h * 0.8), z + rnd(-0.4, 0.4) * sc, {"s": rnd(0.7, 1.2) * sc, "s1": rnd(1.6, 2.4) * sc, "life": rnd(0.9, 1.5), "c": 0xa8a090 if huesos else 0x3a302c, "add": false, "a": 0.36, "vy": rnd(0.4, 1.2), "vx": rnd(-0.6, 0.6), "vz": rnd(-0.6, 0.6), "vr": rnd(-1, 1)})
	for i in (6 if grande else 1):
		var px = x + rnd(-0.3, 0.3) * sc
		var pz = z + rnd(-0.3, 0.3) * sc
		var v = Vector3(rnd(-0.3, 0.3), rnd(1.3, 2), rnd(-0.3, 0.3))
		var vida = rnd(1.3, 1.9)
		for par in [["light_02", 0.7, 0.2, 0x9fe0ff], ["flare_01", 1.2, 0.3, 0xbff0ff]]:
			fx(par[0], px, h * 0.7, pz, {"s": par[1], "s1": par[2], "life": vida, "c": par[3], "vy": v.y, "vx": v.x, "vz": v.z, "fin": 0.35})
	for i in (8 if grande else 3):
		fx("dirt_02", x, h * 0.5, z, {"s": rnd(0.3, 0.6) * sc, "life": 0.8, "c": 0xd8ccb0 if huesos else 0x5a0c08, "add": false, "vy": rnd(3, 6), "vx": rnd(-3, 3), "vz": rnd(-3, 3), "g": 15, "vr": rnd(-8, 8)})
	fx("dirt_03", x + rnd(-0.3, 0.3), 0.05, z + rnd(-0.3, 0.3), {"flat": true, "s": 1.6 * sc, "life": 9, "c": 0x9a9078 if huesos else 0x3a0606, "add": false, "a": 0.6, "fin": 0.75})
	if grande:
		fx("circle_03", x, 0.1, z, {"flat": true, "s": 1, "s1": 14, "life": 0.7, "c": 0xffd27a, "fin": 0.3})
		fx("magic_03", x, 2.5, z, {"s": 3, "s1": 9, "life": 0.6, "c": 0xffd27a})

func estallido(x: float, y: float, z: float, c, grande: bool):
	fx("star_09", x, y, z, {"s": 2.0 if grande else 0.9, "s1": 3.5 if grande else 1.4, "life": 0.25 if grande else 0.14, "c": c})
	if grande:
		fx("scorch_02", x, y, z, {"s": 2.2, "s1": 3.4, "life": 0.3, "c": c, "a": 0.8})
		for i in 4:
			fx("smoke_04", x, y, z, {"s": 1, "s1": 2.4, "life": 1, "c": 0x2a2420, "add": false, "a": 0.45, "vy": rnd(0.5, 1.2), "vx": rnd(-1, 1), "vz": rnd(-1, 1)})

# anillos: aro brillante y runa en el suelo
func aro(x: float, z: float, maxr: float, c, dano := false):
	fx("circle_03", x, 0.1, z, {"flat": true, "s": 0.8, "s1": maxr * 2.1, "life": minf(1.2, maxr / 13.0 + 0.25), "c": c, "fin": 0.35, "a": 0.9})
	if not dano:
		fx("magic_02", x, 0.09, z, {"flat": true, "s": maxr * 0.9, "s1": maxr * 1.4, "life": 0.7, "c": c, "vr": 2, "a": 0.7})
	else:
		fx("smoke_10", x, 0.1, z, {"flat": true, "s": 1, "s1": maxr * 1.8, "life": 0.9, "c": 0x6a5a48, "add": false, "a": 0.4})

func aviso(x: float, z: float, R: float, d: float):
	var v = maxf(0.4, d)
	fx("scorch_02", x, 0.035, z, {"flat": true, "s": R * 1.25, "s1": R * 1.45, "life": v, "c": 0x260907, "add": false, "a": 0.55, "fin": 0.9})
	fx("circle_02", x, 0.055, z, {"flat": true, "s": R * 1.65, "s1": R * 2.05, "life": v, "c": 0xd12618, "a": 0.5, "fin": 0.9})
	fx("magic_02", x, 0.075, z, {"flat": true, "s": R * 0.8, "s1": R * 1.2, "life": v, "c": 0xff4a20, "a": 0.65, "vr": 1.8, "fin": 0.85})

func impacto_area(x: float, z: float, R: float, c = 0xff3a20):
	fx("star_09", x, 0.3, z, {"s": 1.1, "s1": 2.6, "life": 0.2, "c": c})
	fx("circle_03", x, 0.07, z, {"flat": true, "s": R * 0.8, "s1": R * 2.3, "life": 0.55, "c": c, "a": 0.85, "fin": 0.25})
	fx("scorch_02", x, 0.035, z, {"flat": true, "s": R * 1.2, "s1": R * 1.5, "life": 2.4, "c": 0x210806, "add": false, "a": 0.6, "fin": 0.72})
	for i in 8:
		var a = float(i) / 8 * TAU
		fx("dirt_02", x + sin(a) * R * 0.35, 0.18, z + cos(a) * R * 0.35, {"s": rnd(0.35, 0.6), "s1": 0.1, "life": 0.7, "c": 0x5a2a1c, "add": false, "vx": sin(a) * rnd(2, 4), "vz": cos(a) * rnd(2, 4), "vy": rnd(2, 4), "g": 8, "vr": rnd(-5, 5)})

func cura(x: float, y: float, z: float):
	for i in 5:
		fx("light_02", x + rnd(-0.6, 0.6), y + 0.8 + rnd(-0.4, 0.2), z + rnd(-0.6, 0.6), {"s": 0.6, "s1": 0.2, "life": 1.1, "c": 0x7dff9a, "vy": rnd(1, 1.8)})
	fx("circle_05", x, y + 0.8, z, {"s": 1, "s1": 2.6, "life": 0.4, "c": 0x7dff9a, "a": 0.5})

# ---------- hechizos.js
func hechizo_estela(p: Dictionary, dt: float):
	var f = SPF.get(p.get("k", ""))
	if f == null:
		var k = p.get("k", "")
		if k in ["cuchillos", "arrojadiza", "geoda"] and randf() < dt * 40:
			var tono = {"cuchillos": 0xa0ffd0, "arrojadiza": 0xffa060, "geoda": 0x9b8a70}[k]
			fx("light_02", p.pos.x, p.pos.y, p.pos.z, {"s": 0.3, "s1": 0.05, "life": 0.2, "c": tono, "a": 0.5})
		if k in ["ballesta", "jabalinas", "egida"] and randf() < dt * 45:
			fx("trace_03", p.pos.x, p.pos.y, p.pos.z, {"s": 0.25, "s1": 0.05, "life": 0.18, "c": 0xffe08a if k == "egida" else 0xffe0b0, "a": 0.6})
		return
	p.age = p.get("age", 0.0) + dt
	p.fxT = p.get("fxT", 0.0) - dt
	# cada proyectil mágico alumbra por donde pasa
	if not p.has("luz") and p.get("m") != null:
		var l = OmniLight3D.new()
		l.light_color = hex(f.c)
		l.light_energy = 3.5
		l.omni_range = 7.0
		p.m.add_child(l)
		p.luz = l
	if p.fxT > 0 or p.age < 0.07:
		return
	p.fxT = 0.02
	var b: Vector3 = p.pos - p.vel.normalized() * 0.25
	fx("light_02", p.pos.x, p.pos.y, p.pos.z, {"s": f.halo * 1.25, "s1": f.halo * 0.8, "life": 0.09, "c": f.c2, "a": 0.85, "glow": 2.2})
	fx("twirl_02" if p.k in ["baculo", "calaveras"] else "flare_01", p.pos.x, p.pos.y, p.pos.z, {"s": f.halo * 0.9, "s1": f.halo * 0.5, "life": 0.12, "c": f.c, "a": 0.7, "vr": 9.0})
	for i in 2:
		fx(f.tr.pick_random(), b.x + rnd(-0.12, 0.12), b.y + rnd(-0.12, 0.12), b.z + rnd(-0.12, 0.12), {"s": f.halo * 0.9, "s1": f.halo * 0.1, "life": rnd(0.3, 0.55), "c": f.c, "a": 0.85, "vr": rnd(-4, 4), "vy": 0.9 if p.k == "fuego" else 0.0})
	if randf() < 0.7:
		fx("light_02", b.x, b.y, b.z, {"s": 0.1, "s1": 0.03, "life": rnd(0.4, 0.8), "c": f.c2, "glow": 3.0, "vx": rnd(-1.2, 1.2), "vy": rnd(-0.4, 1.4), "vz": rnd(-1.2, 1.2), "g": 3.0})
	if f.has("sm") and randf() < 0.4:
		fx("smoke_07", b.x, b.y, b.z, {"s": f.halo * 0.4, "s1": f.halo * 1.1, "life": 0.6, "c": f.sm, "add": false, "a": 0.4, "vy": 0.4})

func hechizo_lanzar(p: Dictionary):
	var f = SPF.get(p.get("k", ""))
	if f != null:
		fx("flare_01", p.pos.x, p.pos.y, p.pos.z, {"s": f.halo * 0.3, "s1": f.halo * 0.55, "life": 0.1, "c": f.c2, "a": 0.6})

func hechizo_impacto(p: Dictionary):
	var k = p.get("k", "")
	var f = SPF.get(k)
	if f == null:
		return
	var x: float = p.pos.x
	var y: float = p.pos.y
	var z: float = p.pos.z
	# fogonazo común: destello, onda y lluvia de chispas del color del hechizo
	fx("star_09", x, y, z, {"s": 1.2, "s1": 2.8, "life": 0.2, "c": f.c2, "glow": 2.2})
	fx("circle_03", x, y, z, {"s": 0.4, "s1": 2.8, "life": 0.35, "c": f.c, "a": 0.8})
	for i in 16:
		fx("light_02", x, y, z, {"s": 0.16, "s1": 0.02, "life": rnd(0.35, 0.8), "c": f.c if i % 2 else f.c2, "glow": 3.0, "vx": rnd(-5, 5), "vy": rnd(-1, 5), "vz": rnd(-5, 5), "g": 10.0})
	if k == "fuego":
		fx("fire_01", x, y, z, {"s": 1.4, "s1": 2.6, "life": 0.35, "c": 0xff7a20})
		for i in 4:
			fx("flame_02", x + rnd(-0.6, 0.6), y + rnd(-0.2, 0.3), z + rnd(-0.6, 0.6), {"s": 0.8, "s1": 0.2, "life": 0.5, "c": 0xff5a14, "vy": rnd(1, 2)})
		fx("scorch_02", x, 0.06, z, {"flat": true, "s": 1.6, "s1": 2.2, "life": 1.6, "c": 0x1a0c06, "add": false, "a": 0.6, "fin": 0.2})
		fx("smoke_10", x, y + 0.3, z, {"s": 1, "s1": 2.6, "life": 1, "c": 0x2a2018, "add": false, "a": 0.5, "vy": 0.8})
	elif k == "hielo":
		fx("star_08", x, y, z, {"s": 0.8, "s1": 1.8, "life": 0.22, "c": 0xbff4ff})
		for i in 6:
			fx("spark_05", x, y, z, {"s": 0.35, "s1": 0.1, "life": 0.45, "c": 0xe8fbff, "vx": rnd(-3, 3), "vy": rnd(0, 3), "vz": rnd(-3, 3), "g": 9})
		fx("circle_05", x, 0.08, z, {"flat": true, "s": 0.4, "s1": 1.4, "life": 0.5, "c": 0x9fe8ff, "fin": 0.3, "a": 0.7})
	elif k == "baculo":
		fx("magic_03", x, y, z, {"s": 1.8, "s1": 4.2, "life": 0.45, "c": 0xd040ff})
		fx("circle_03", x, 0.1, z, {"flat": true, "s": 0.8, "s1": 6, "life": 0.5, "c": 0xff90ff, "fin": 0.3})
		for i in 5:
			fx("star_06", x + rnd(-1, 1), y + rnd(0, 1), z + rnd(-1, 1), {"s": 0.6, "s1": 0.1, "life": 0.6, "c": 0xffb0ff, "vy": rnd(0.5, 1.5)})
	elif k == "calaveras":
		fx("smoke_10", x, y, z, {"s": 1, "s1": 2.2, "life": 0.55, "c": 0x7dff5a, "a": 0.7})
		fx("magic_02", x, y, z, {"s": 0.8, "s1": 1.8, "life": 0.3, "c": 0xb8ff90})
	else:
		fx("star_04", x, y, z, {"s": 0.6, "s1": 1.2, "life": 0.15, "c": f.c2})

# chispas que recorren un haz y brillo donde toca
func haz(k: String, a: Vector3, b: Vector3):
	var c = 0x7dff9a if k == "luz" else (0x9ec8ff if k == "rayo" else 0xff2038)
	for i in (2 if k == "rayo" else 3):
		var p = a.lerp(b, randf())
		fx("spark_05" if k == "rayo" else ("smoke_08" if k == "drenar" else "light_02"), p.x, p.y, p.z, {"s": 0.5 if k == "rayo" else 0.45, "s1": 0.1, "life": 0.3, "c": c, "vy": rnd(0.4, 1) if k == "luz" else 0.0, "a": 0.85})
	fx("flare_01" if k == "rayo" else "light_02", b.x, b.y, b.z, {"s": 1.2 if k == "rayo" else 0.9, "s1": 0.5, "life": 0.12 if k == "rayo" else 0.18, "c": c, "a": 0.9})
	if k == "drenar" and randf() < 0.5:
		var p = a.lerp(b, rnd(0.2, 0.8))
		var v = (a - b) * 1.6
		fx("light_02", p.x, p.y, p.z, {"s": 0.35, "s1": 0.1, "life": 0.4, "c": 0xff2038, "vx": v.x, "vy": v.y, "vz": v.z})
