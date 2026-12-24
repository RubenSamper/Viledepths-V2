extends Node3D
# El tiempo en el modo Horda: lluvia, nieve, viento y ventisca. Llegan sin avisar.
# Qué hace y cuánto dura lo decide horda.gd (el anfitrión); aquí solo se ve y se oye.
const LLUVIA := 1
const NIEVE := 2
const VIENTO := 3
const VENTISCA := 4
const Vegetacion = preload("res://scripts/vegetacion.gd")

var j
var k := 0.0          # cuánto se nota ahora mismo (entra y sale poco a poco)
var tipo := 0
var t := 0.0
var lluvia: CPUParticles3D
var nieve: CPUParticles3D
var hojas: CPUParticles3D
var flash: DirectionalLight3D
var rayo := 8.0
var son_lluvia: AudioStreamPlayer
var son_viento: AudioStreamPlayer
var base := {}

func _ready():
	lluvia = _nube(1400, Vector2(0.018, 0.62), Color(0.7, 0.8, 1.0, 0.5), 0.75, Vector3(0, -6, 0), 14.0, true)
	nieve = _nube(1100, Vector2(0.075, 0.075), Color(1, 1, 1, 0.9), 5.0, Vector3(0, -0.15, 0), 1.6, false)
	hojas = _nube(260, Vector2(0.11, 0.07), Color(0.55, 0.42, 0.22, 0.85), 2.4, Vector3.ZERO, 8.0, false)
	flash = DirectionalLight3D.new()
	flash.light_color = Color(0.75, 0.82, 1.0)
	flash.light_energy = 0.0
	flash.rotation = Vector3(-1.1, 0.6, 0)
	add_child(flash)
	son_lluvia = _sonido(0.75, 0.0)
	son_viento = _sonido(0.04, 1.0)

func _nube(n: int, tam: Vector2, c: Color, vida: float, gravedad: Vector3, vel: float, de_pie: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = vida
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(17, 3, 17)
	p.direction = Vector3.DOWN
	p.spread = 6.0
	p.gravity = gravedad
	p.initial_velocity_min = vel * 0.8
	p.initial_velocity_max = vel * 1.2
	var q := QuadMesh.new()
	q.size = tam
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if de_pie else BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_color = c
	q.material = m
	p.mesh = q
	add_child(p)
	return p

# ruido en bucle: agudo para la lluvia, grave y con rachas para el viento
func _sonido(corte: float, rachas: float) -> AudioStreamPlayer:
	const HZ := 22050
	var n := HZ * 4
	var datos := PackedByteArray()
	datos.resize(n * 2)
	var az := RandomNumberGenerator.new()
	az.seed = int(corte * 1000)
	var v := 0.0
	var crudo := PackedFloat32Array()
	crudo.resize(n + 2000)
	for i in n + 2000:
		v += (az.randf_range(-1.0, 1.0) - v) * corte
		crudo[i] = v
	var gana: float = 0.35 / sqrt(corte / (2.0 - corte))
	for i in n:
		var s: float = crudo[i]
		if i < 2000:    # costura del bucle
			s = lerpf(crudo[n + i], s, i / 2000.0)
		s *= gana * (1.0 + rachas * 0.45 * sin(TAU * i / n * 3.0))
		datos.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = HZ
	w.data = datos
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	var a := AudioStreamPlayer.new()
	a.stream = w
	a.bus = "Efectos" if AudioServer.get_bus_index("Efectos") >= 0 else "Master"
	a.volume_db = -60.0
	add_child(a)
	return a

# empuje del viento sobre quien esté en el campo, en m/s (a rachas)
static func empuje(h) -> Vector2:
	if h == null or not (h.get("c", 0) in [VIENTO, VENTISCA]):
		return Vector2.ZERO
	var ct: float = h.ct
	var entra := clampf(minf((h.dur - ct) / 4.0, ct / 4.0), 0.0, 1.0)
	var racha := clampf(0.75 + 0.5 * sin(ct * 1.3) + 0.25 * sin(ct * 3.1), 0.2, 1.4)
	var fuerza: float = 2.3 if h.c == VIENTO else 1.5
	return Vector2.from_angle(h.cd) * fuerza * racha * entra

func _process(dt: float):
	if j == null or j.horda.h == null:
		return
	var h = j.horda.h
	var quiere: int = h.get("c", 0)
	if quiere != 0 and tipo == 0:
		tipo = quiere
	k = move_toward(k, 1.0 if quiere != 0 and quiere == tipo and h.ct > 3.0 else 0.0, dt / 4.0)
	if k <= 0.0 and quiere != tipo:
		tipo = 0
	t += dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var viento := empuje(h)
	var lado := Vector3(viento.x, 0, viento.y)
	Vegetacion.viento(viento)
	lluvia.emitting = tipo == LLUVIA and k > 0.05
	nieve.emitting = tipo in [NIEVE, VENTISCA] and k > 0.05
	hojas.emitting = tipo in [VIENTO, VENTISCA] and k > 0.05
	lluvia.position = p + Vector3(0, 7, 0)
	nieve.position = p + Vector3(0, 4, 0) - lado * 2.0
	hojas.position = p + Vector3(0, 0.5, 0) - lado * 5.0
	nieve.gravity = Vector3(sin(t * 0.7) * 0.2 + lado.x * 2.0, -0.15, cos(t * 0.9) * 0.2 + lado.z * 2.0)
	if lado.length() > 0.1:
		hojas.direction = lado.normalized()
		hojas.spread = 14.0
		hojas.gravity = Vector3(lado.x, 0.0, lado.z) * 1.5
	_cielo()
	# relámpagos con la lluvia
	flash.light_energy = maxf(0.0, flash.light_energy - dt * 9.0)
	if tipo == LLUVIA and k > 0.8:
		rayo -= dt
		if rayo <= 0.0:
			rayo = randf_range(6.0, 16.0)
			flash.light_energy = 2.6
			Snd.sfx("boom", 34.0)
	_volumen(son_lluvia, k if tipo == LLUVIA else 0.0, -9.0)
	_volumen(son_viento, k if tipo in [VIENTO, VENTISCA] else 0.0, -4.0 + viento.length() * 2.0 - 4.0)

func _volumen(a: AudioStreamPlayer, q: float, tope: float):
	if q <= 0.01:
		if a.playing:
			a.stop()
		return
	a.volume_db = tope + linear_to_db(q)
	if not a.playing:
		a.play()

# la bruma y la luz acompañan al tiempo que hace
func _cielo():
	var we = j.get_node_or_null("Entorno")
	if we == null or we.environment == null:
		return
	var e: Environment = we.environment
	if base.get("e") != e:
		base = {"e": e, "fog": e.fog_light_color, "fin": e.fog_depth_end, "amb": e.ambient_light_energy}
	var color: Color = {LLUVIA: Color(0.05, 0.06, 0.09), NIEVE: Color(0.34, 0.38, 0.45), VIENTO: Color(0.16, 0.12, 0.09), VENTISCA: Color(0.42, 0.46, 0.54)}.get(tipo, base.fog)
	var corta: float = {LLUVIA: 0.75, NIEVE: 0.78, VIENTO: 0.85, VENTISCA: 0.55}.get(tipo, 1.0)
	e.fog_light_color = base.fog.lerp(color, k)
	e.background_color = e.fog_light_color
	e.fog_depth_end = base.fin * lerpf(1.0, corta, k)
	e.ambient_light_energy = base.amb * (1.0 - (0.22 * k if tipo == LLUVIA else 0.0))
