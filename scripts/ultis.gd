extends Node3D
# Las ultis (tecla T): tres por clase, aparte de la habilidad de clase (R). Se compran y mejoran al mercader oscuro.
# En grupo cada jugador calcula su daño, el anfitrión mueve, frena y aturde, y los demás ven los efectos (suceso "ul").
const Roca = preload("res://scripts/roca.gd")

const COMPRA := 90
const MEJORA := [50, 80, 120]

# recarga de cada ulti, en segundos (por clase)
const RECARGA := [[40.0, 55.0, 45.0], [60.0, 45.0, 55.0], [55.0, 45.0, 40.0], [35.0, 45.0, 70.0], [70.0, 45.0, 50.0]]
const POTENCIA := 0.65   # cuánto pegan las ultis
# por clase: nombre, qué hace, icono y color
const LISTA := [
	[["Descenso", "Saltas sobre el aliado que tengas en la mira y aterrizas aturdiendo", "h_meteoro", "ffd86a"],
		["Santuario", "Un aura que te sigue: borra proyectiles, frena enemigos y protege a los aliados", "egida", "7ee8ff"],
		["Cuatro campanadas", "Cuatro ondas a tu alrededor; la cuarta es enorme y aturde", "h_luz", "fff0a0"]],
	[["Último acto", "Sacas un arcabuz del velo: 4 disparos con la tecla de la ulti, el cuarto es crítico. Moverte cancela", "c_letal", "ff6a55"],
		["Viento cortante", "Saltas de enemigo en enemigo cortando a cada uno", "dash", "8affc8"],
		["Segunda piel", "Te vuelves invisible y lanzas dardos que persiguen", "c_sombra", "b07cff"]],
	[["Tornado", "Levanta a los enemigos y los deja sin atacar. Las mejoras le añaden fuego, hielo o rayo", "h_frio", "9fe0ff"],
		["Sinfonía", "Fuego, hielo, rayo y una explosión final donde apuntas", "h_nova", "ff9ad8"],
		["Enjambre", "Orbes que buscan solos a los enemigos", "a0", "c8a0ff"]],
	[["Coz", "Patada que lanza lejos y deja una flecha en el suelo que frena a quien la pise", "b_aturde", "ff9a40"],
		["Ejecutor", "Saltas sobre el más herido; si muere, saltas otra vez", "b_brutal", "ff4a40"],
		["Última sangre", "No puedes caer, y cada muerte cercana te cura", "b_rabia", "ff2a55"]],
	[["Titán del osario", "Un titán de piedra brota del suelo y golpea a puñetazos a quien se acerque", "n_tumba", "b070ff"],
		["Réquiem", "Cuatro salvas de calaveras; la cuarta te cura", "w_calaveras", "a0ffb0"],
		["Plaga", "Una peste que salta de muerto en muerto", "n_plaga", "b8e040"]],
]
# mejoras del tornado del Hereje: nombre, color, marca de estado y precio
const ELEM := [
	["Tornado sin mejora", "cfe8ff", "", 0],
	["Tornado ígneo", "ff6a20", "fuego", 60],
	["Tornado gélido", "6ac8ff", "hielo", 60],
	["Tornado eléctrico", "c8a0ff", "rayo", 70],
]

var j
var vivos := []       # efectos en marcha: {t, dur, tick, fin, clave}
var acto := {}        # Último acto
var salto := {}       # Descenso
var patada := {}      # Coz
var arcabuz: Node3D
var pierna: Node3D
var piernas: Array = []   # las dos, para los saltos
var _sangre := 0

func _init(juego):
	j = juego

# ---------- datos del jugador
func equipada() -> int:
	return int(j.P.get("ulti", -1))

func nivel(i := -1) -> int:
	if i < 0:
		i = equipada()
	if i < 0:
		return 0
	return int(j.P.ulv[i])

# +15 % de daño, +10 % de duración y -8 % de recarga por nivel
func poder() -> float:
	var P = j.P
	return j.S.ab * POTENCIA * (1 + 0.07 * (maxi(P.w[0].lvl, P.w[1].lvl) - 1)) * (1 + 0.15 * nivel())

func dura(d: float) -> float:
	return d * (1 + 0.1 * nivel())

func info(i := -1) -> Array:
	if i < 0:
		i = equipada()
	return LISTA[int(j.P.cls)][i]

func ocupado() -> bool:
	return not (acto.is_empty() and salto.is_empty() and patada.is_empty())

func inmortal() -> bool:
	return _sangre > 0

# ---------- ayudas
func _auth() -> bool:
	return not j.coop.invitado()

func _anda(x: float, z: float) -> bool:
	return j.F.cell_at(x, z) != -1

func _enemigos(x: float, z: float, r: float) -> Array:
	return j.enemigos.values().filter(func(e): return e.st != j.SPAWN and Vector2(e.x - x, e.z - z).length() < r + e.r())

func _cercano(x: float, z: float, r: float, fuera := {}):
	var mejor = null
	var md := 1e9
	for e in _enemigos(x, z, r):
		if fuera.has(e.id):
			continue
		var d := Vector2(e.x - x, e.z - z).length()
		if d < md:
			md = d
			mejor = e
	return mejor

func _golpe(e, dmg: float, kn: float, fl := "") -> void:
	var w := {"b": "", "a": [fl] if fl in ["fuego", "hielo"] else []}
	j._golpear(e, dmg, w, kn, fl == "rayo", true)

func _alto(e) -> float:
	return e.m.alto * e.sc

func _frente() -> Vector2:
	return Vector2(-sin(j.P.yaw), -cos(j.P.yaw))

# dónde apunta la mira: un enemigo, o el punto del suelo o de la pared
func _mira(alcance: float) -> Dictionary:
	var P = j.P
	var d: Vector3 = j._adelante()
	var o := Vector3(P.x, P.y + 1.65, P.z)
	var ult := o
	var t := 0.4
	while t < alcance:
		var p := o + d * t
		if not _anda(p.x, p.z):
			break
		ult = p
		for e in j.enemigos.values():
			if e.st != j.SPAWN and Vector2(e.x - p.x, e.z - p.z).length() < e.r() + 0.15 and p.y > 0 and p.y < _alto(e):
				return {"e": e, "x": e.x, "z": e.z}
		if p.y < 0.05:
			break
		t += 0.25
	return {"e": null, "x": ult.x, "z": ult.z}

func _sfx(n: String, x = null, z = 0.0):
	Snd.sfx(n, 0.0 if x == null else Vector2(x - j.P.x, z - j.P.z).length())

func _sacude(k: float):
	j.sacudida = maxf(j.sacudida, k)

func _fx(n: String, x: float, y: float, z: float, o := {}):
	j.efectos.p.fx(n, x, y, z, o)

func _aro(x: float, z: float, r: float, c: Color):
	j.efectos.anillo(x, z, r, c)
	_fx("circle_02", x, 0.12, z, {"flat": true, "s": r * 0.4, "s1": r * 2.2, "life": 0.45, "c": c})

func _cura(q: float):
	j.P.hp = minf(j.S.hp, j.P.hp + j.S.hp * q)

func _enviar(k: int, datos: Array = []):
	j.coop.red.emitir("ul", [k] + datos)

static func _mat(c: Color, a := 0.5, suma := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r, c.g, c.b, a)
	if suma:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

static func _solido(c: Color, metal := 0.0, rugoso := 0.85, brillo := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rugoso
	if brillo != Color.BLACK:
		m.emission_enabled = true
		m.emission = brillo
		m.emission_energy_multiplier = 2.0
	return m

func _mi(padre: Node3D, malla: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)
	return mi

func _nodo(x: float, z: float, y := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = Gen.sube(Vector3(x, y, z))
	add_child(n)
	return n

func _nuevo(dur: float, tick: Callable, fin := Callable()) -> Dictionary:
	var f := {"t": 0.0, "dur": dur, "tick": tick, "fin": fin}
	vivos.append(f)
	return f

func limpiar():
	for f in vivos:
		if f.fin.is_valid():
			f.fin.call(f)
	vivos.clear()
	_acto_fin(false)
	salto = {}
	patada = {}
	_sangre = 0
	if pierna:
		pierna.visible = false
	_pies_fuera()

# ---------- la tecla de la ulti
# true si se ha atendido
func pulsar() -> bool:
	var i := equipada()
	if i < 0 or j.P.down:
		return false
	if not acto.is_empty():
		_disparo()
		return true
	if j.P.ucd > 0 or ocupado():
		return true
	[[_descenso, _santuario, _campanadas], [_ultimo_acto, _viento, _piel], [_ventisca, _sinfonia, _enjambre],
		[_coz, _ejecutor, _ultima_sangre], [_titan, _requiem, _plaga]][int(j.P.cls)][i].call()
	return true

func _recarga():
	var P = j.P
	# los dones que acortan la habilidad de clase acortan también la ulti
	var dones: float = j.S.abCd / maxf(1.0, float(D.CLS[int(P.cls)].ab.cd))
	P.ucd = float(RECARGA[int(P.cls)][equipada()]) * dones * (1 - 0.08 * nivel())
	if j.opciones.activa:   # en pruebas, para probarlas seguidas
		P.ucd = 3.0
	P.ucdT = P.ucd
	P.an += 1

func _no(t: String):
	Snd.sfx("no")
	j.msg(t)

# ---------- saltos: subida, caída en picado mirando abajo y patadas
const MIRA_ABAJO := -1.15

func _arco(k: float, h: float) -> float:
	if k < 0.55:
		return h * sin(k / 0.55 * PI / 2)
	return h * (1 - pow((k - 0.55) / 0.45, 2))

# altura del salto sin dar con el techo
func _alto_salto(tope: float) -> float:
	return clampf(_techo(j.P.x, j.P.z) - 2.1, 1.2, tope)

func _encarar(x: float, z: float):
	if Vector2(x - j.P.x, z - j.P.z).length() > 0.3:
		j.P.yaw = atan2(j.P.x - x, j.P.z - z)

# k: cuánto se estiran las piernas; t: marca el pataleo
func _pies(k: float, t: float):
	if piernas.is_empty():
		piernas = [_crear_pierna(), _crear_pierna()]
	for i in 2:
		var lado := -1.0 if i == 0 else 1.0
		var golpe := maxf(0.0, sin(t * 24 + i * PI)) * k
		var p: Node3D = piernas[i]
		p.visible = k > 0.01
		p.position = Vector3(lado * 0.19, lerpf(-0.95, -0.44, k), lerpf(0.0, -0.5, k) - golpe * 0.3)
		p.rotation = Vector3(lerpf(-0.7, 0.05, k) + golpe * 0.15, lado * 0.07, 0)
	if j.manos:
		j.manos.visible = false

func _pies_fuera():
	for p in piernas:
		p.visible = false
	if j.manos:
		j.manos.visible = true

# tras tocar suelo: unas patadas más y la vista vuelve a donde estaba
func _aterriza(antes: float):
	_nuevo(0.45, func(f, _dt):
		var k: float = f.t / f.dur
		_pies(1.0 - smoothstep(0.7, 1.0, k), f.t)
		j.P.pitch = lerpf(MIRA_ABAJO, antes, smoothstep(0.4, 1.0, k)),
		func(_f):
			j.P.pitch = antes
			_pies_fuera())

# ============ Templaria ============
func _descenso():
	var P = j.P
	var f := _frente()
	var aliado := ""
	var tx := 0.0
	var tz := 0.0
	var mejor := 0.95   # coseno mínimo para considerar que lo tienes en la mira
	for id in j.coop.aliados:
		var a = j.coop.aliados[id]
		if a.caido:
			continue
		var v := Vector2(a.x - P.x, a.z - P.z)
		if v.length() < 1:
			continue
		var cs := v.normalized().dot(f)
		if cs > mejor:
			mejor = cs
			aliado = id
			tx = a.x
			tz = a.z
	if aliado == "":   # sin aliado en la mira: caes donde apuntas
		var t := _mira(16)
		tx = t.x - (0.0 if t.e != null else f.x * 0.6)
		tz = t.z - (0.0 if t.e != null else f.y * 0.6)
	var cerrada: int = j._sala_bloqueada()
	if not _anda(tx, tz) or j.F.pit_at(tx, tz) or (cerrada >= 0 and j._sala_de(tx, tz) != cerrada):
		_no("No puedes saltar ahí")
		return
	_recarga()
	_sfx("holy")
	_encarar(tx, tz)
	salto = {"t": 0.0, "dur": 0.95, "x0": P.x, "z0": P.z, "x": tx, "z": tz, "aliado": aliado, "pitch": P.pitch, "alto": _alto_salto(3.6)}
	_marca_caida(tx, tz)
	_enviar(0, [tx, tz])

func _marca_caida(x: float, z: float):
	var n := _nodo(x, z, 0.09)
	var aro := TorusMesh.new()
	aro.inner_radius = 4.2
	aro.outer_radius = 4.6
	var mi := _mi(n, aro, _mat(Color("ffe08a"), 0.7))
	mi.scale.y = 0.05
	_nuevo(0.95, func(f, _dt): n.scale = Vector3.ONE * (1.25 - (f.t / f.dur) * 0.25), func(_f):
		n.queue_free()
		_aro(x, z, 5, Color("ffe08a"))
		j.efectos.efk("santo", Vector3(x, 0.05, z), 2.0)
		_fx("light_02", x, 1.6, z, {"s": 2.0, "s1": 6.0, "life": 0.4, "c": 0xfff0c0})
		_sfx("slam", x, z))

func _salto_tick(dt: float):
	var P = j.P
	salto.t += dt
	var k := minf(1, salto.t / salto.dur)
	var s := k * k * (3 - 2 * k)
	P.x = lerpf(salto.x0, salto.x, s)
	P.z = lerpf(salto.z0, salto.z, s)
	P.y = maxf(0.02, _arco(k, salto.alto))
	P.pitch = lerpf(salto.pitch, MIRA_ABAJO, smoothstep(0.1, 0.6, k))
	_pies(smoothstep(0.4, 0.95, k), salto.t)
	P.vy = 0.0
	P.inv = maxf(P.inv, 0.3)
	if k < 1:
		return
	P.y = 0.0
	var aliado: String = salto.aliado
	_aterriza(salto.pitch)
	salto = {}
	_sacude(0.7)
	for e in _enemigos(P.x, P.z, 5):
		_golpe(e, 50 * poder(), 14, "rayo")
	P.guard = 3.0
	if aliado != "":
		_enviar(9, [aliado])

func _santuario():
	_recarga()
	_sfx("holy")
	var d := dura(5)
	_aura_santa("", d, true)
	_enviar(10, [d])

# dueño: "" es el jugador; si no, el compañero que la ha lanzado
func _aura_santa(duenio: String, d: float, mia: bool):
	var n := _nodo(j.P.x, j.P.z)
	var cupula := SphereMesh.new()
	cupula.radius = 4
	cupula.height = 4
	cupula.is_hemisphere = true
	var mat := _mat(Color("7ee8ff"), 0.08)
	_mi(n, cupula, mat)
	var borde := TorusMesh.new()
	borde.inner_radius = 3.85
	borde.outer_radius = 4.05
	_mi(n, borde, _mat(Color("7ee8ff"), 0.8), Vector3(0, 0.09, 0)).scale.y = 0.05
	var s := {"cd": 0.0}
	_nuevo(d, func(f, dt):
		var o = j.P if duenio == "" else j.coop.aliados.get(duenio)
		if o == null:
			f.t = f.dur
			return
		var x: float = o.x
		var z: float = o.z
		n.position = Gen.sube(Vector3(x, 0, z))
		mat.albedo_color.a = 0.07 + sin(f.t * 5) * 0.025
		for i in range(j.proys.size() - 1, -1, -1):
			var p = j.proys[i]
			if p.own != "foe" or Vector2(p.pos.x - x, p.pos.z - z).length() > 4:
				continue
			_fx("star_09", p.pos.x, p.pos.y - Gen.alto(p.pos.x, p.pos.z), p.pos.z, {"s": 0.4, "s1": 1.2, "life": 0.25, "c": 0x7ee8ff})
			p.m.queue_free()
			j.proys.remove_at(i)
		if _auth():
			for e in _enemigos(x, z, 4):
				e.slow = maxf(e.slow, 0.3)
		if Vector2(j.P.x - x, j.P.z - z).length() < 4:
			j.P.guard = maxf(j.P.guard, 0.3)
		s.cd -= dt
		if mia and s.cd <= 0:
			s.cd = 0.6
			for e in _enemigos(x, z, 4):
				_golpe(e, 9 * poder(), 3),
		func(_f): n.queue_free())

func _campanadas():
	_recarga()
	_campanas(j.P.x, j.P.z, true)
	_enviar(11, [j.P.x, j.P.z])

func _campanas(x: float, z: float, mia: bool):
	var s := {"n": 0}
	_nuevo(2.6, func(f, _dt):
		if s.n >= 4 or f.t < s.n * 0.6 + 0.05:
			return
		s.n += 1
		var grande: bool = s.n == 4
		var r: float = [3.5, 4.5, 5.5, 9.0][s.n - 1]
		var cx: float = j.P.x if mia else x
		var cz: float = j.P.z if mia else z
		_aro(cx, cz, r, Color("ffd040") if grande else Color("fff0a0"))
		_sfx("boom" if grande else "holy", cx, cz)
		_sacude(0.8 if grande else 0.25)
		if grande:
			j.efectos.efk("santo", Vector3(cx, 0.05, cz), 2.6)
		if mia:
			for e in _enemigos(cx, cz, r):
				_golpe(e, (80 if grande else 22) * poder(), 18 if grande else 5, "rayo" if grande else ""))

# ============ Cazador: Último acto ============
func _crear_arcabuz() -> Node3D:
	var g := Node3D.new()
	var acero := _solido(Color("4a4e58"), 0.85, 0.3)
	var madera := _solido(Color("5a3620"), 0.1, 0.7)
	var oro := _solido(Color("c89a40"), 0.9, 0.35)
	var caja := func(t: Vector3, mat: Material, p: Vector3, rx := 0.0):
		var b := BoxMesh.new()
		b.size = t
		_mi(g, b, mat, p).rotation.x = rx
	var tubo := func(r: float, l: float, mat: Material, p: Vector3):
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = l
		c.radial_segments = 14
		_mi(g, c, mat, p).rotation.x = PI / 2
	tubo.call(0.032, 0.95, acero, Vector3(0, 0.03, -0.55))
	tubo.call(0.047, 0.12, oro, Vector3(0, 0.03, -1.02))
	for z in [-0.3, -0.55, -0.8]:
		tubo.call(0.041, 0.035, oro, Vector3(0, 0.03, z))
	caja.call(Vector3(0.09, 0.1, 0.42), acero, Vector3(0, 0, 0.02))
	caja.call(Vector3(0.075, 0.12, 0.34), madera, Vector3(0, -0.05, 0.34), 0.22)
	caja.call(Vector3(0.05, 0.14, 0.07), madera, Vector3(0, -0.11, 0.13), -0.35)
	caja.call(Vector3(0.02, 0.05, 0.16), oro, Vector3(0, 0.1, -0.05))
	var gemas := []
	for i in 4:
		var b := BoxMesh.new()
		b.size = Vector3(0.012, 0.028, 0.028)
		gemas.append(_mi(g, b, _solido(Color("ff5a4a"), 0.2, 0.5, Color("ff3020")), Vector3(-0.052, 0.01, -0.12 + i * 0.065)))
	g.set_meta("gemas", gemas)
	var l := OmniLight3D.new()
	l.light_color = Color("ffd0b0")
	l.light_energy = 0.7
	l.omni_range = 1.4
	l.position = Vector3(-0.3, 0.3, 0)
	g.add_child(l)
	g.visible = false
	j.arma_vista.add_child(g)
	return g

func _ultimo_acto():
	var P = j.P
	if arcabuz == null:
		arcabuz = _crear_arcabuz()
	for g in arcabuz.get_meta("gemas"):
		g.visible = true
	acto = {"t": 0.0, "n": 0, "cd": 0.7, "yaw": P.yaw, "x": P.x, "z": P.z, "kick": 0.0, "area": _abanico(P.x, P.z, P.yaw)}
	P.atk = null
	_sfx("dark")
	_velo(P.x, P.z, P.yaw)
	_enviar(1, [P.x, P.z, P.yaw])

# el velo: una raja que se abre delante
func _velo(x: float, z: float, yaw: float):
	var px := x - sin(yaw) * 1.5
	var pz := z - cos(yaw) * 1.5
	var n := _nodo(px, pz, 1.35)
	n.rotation.y = yaw
	var disco := SphereMesh.new()
	disco.radius = 1
	disco.height = 2
	var negro := _mi(n, disco, _mat(Color(0.05, 0.0, 0.03), 0.85, false))
	var aro := TorusMesh.new()
	aro.inner_radius = 0.93
	aro.outer_radius = 1.08
	var borde := _mi(n, aro, _mat(Color("ff3a28"), 0.95))
	borde.rotation.x = PI / 2
	_nuevo(0.9, func(f, _dt):
		var k: float = f.t / f.dur
		var alto := minf(1, k * 3.0) * (1 - maxf(0, k - 0.75) * 4)
		var ancho := 0.04 + 0.5 * sin(PI * clampf((k - 0.15) / 0.85, 0, 1))
		negro.scale = Vector3(ancho, alto, 0.02)
		borde.scale = Vector3(ancho, 0.02, alto),
		func(_f): n.queue_free())
	for i in 3:
		_fx("twirl_0%d" % (i + 1), px, 1.3, pz, {"s": 0.2, "s1": 2.2 - i * 0.4, "life": 0.75, "c": [0xff3020, 0x8a2060, 0xffc0a0][i], "vr": 7.0 - i * 2})
	_fx("smoke_10", px, 0.9, pz, {"s": 0.6, "s1": 2.6, "life": 1.0, "c": 0x200810, "add": false, "a": 0.7})

# hasta dónde llega: un abanico en el suelo, como el de Jhin
func _abanico(x: float, z: float, yaw: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 20:
		for q in [[0.0, i], [18.0, i], [18.0, i + 1]]:
			var a: float = yaw - 0.6 + q[1] * 0.06
			var r: float = q[0]
			st.add_vertex(Gen.sube(Vector3(x - sin(a) * r, 0.07, z - cos(a) * r)))
	var bordes := [-0.6, 0.6]
	for b in bordes:
		var a: float = yaw + b
		var d := Vector3(-sin(a), 0, -cos(a))
		var lado := Vector3(d.z, 0, -d.x) * 0.07
		var o := Vector3(x, 0.08, z)
		for p in [o - lado, o + d * 18 - lado, o + d * 18 + lado, o - lado, o + d * 18 + lado, o + lado]:
			st.add_vertex(Gen.sube(p))
	return _mi(self, st.commit(), _mat(Color("ff4030"), 0.09))

func _disparo():
	var P = j.P
	if acto.cd > 0 or acto.n >= 4:
		return
	acto.n += 1
	acto.cd = 0.75
	acto.kick = 1.0
	var f: Vector3 = j._adelante()
	var critico: bool = acto.n == 4
	var o := Vector3(P.x + f.x, 1.55 + P.y + f.y, P.z + f.z)
	arcabuz.get_meta("gemas")[acto.n - 1].visible = false
	_sacude(0.8 if critico else 0.4)
	_sfx("boom" if critico else "heavy")
	_fogonazo(o, 9.0 if critico else 5.0)
	_bala(o, f, critico, true)
	_enviar(2, [o.x, o.y, o.z, f.x, f.y, f.z, 1 if critico else 0])

func _fogonazo(o: Vector3, fuerza: float):
	var l := OmniLight3D.new()
	l.light_color = Color("ff8a60")
	l.light_energy = fuerza
	l.omni_range = 9
	l.position = Gen.sube(o)
	add_child(l)
	_nuevo(0.18, func(f, _dt): l.light_energy = fuerza * (1 - f.t / f.dur), func(_f): l.queue_free())

func _bala(o: Vector3, d: Vector3, critico: bool, mia: bool):
	var c := Color("ffd060") if critico else Color("ff5a4a")
	var n := _nodo(o.x, o.z, o.y)
	var bola := SphereMesh.new()
	bola.radius = 0.22 if critico else 0.12
	bola.height = bola.radius * 2
	_mi(n, bola, _mat(Color.WHITE, 1.0))
	var cola := CylinderMesh.new()
	cola.top_radius = 0.2 if critico else 0.11
	cola.bottom_radius = 0.01
	cola.height = 4.5 if critico else 3.0
	var mc := _mi(n, cola, _mat(c, 0.75))
	mc.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
	mc.position = -d * cola.height / 2
	_fx("muzzle_02", o.x, o.y, o.z, {"s": 0.6, "s1": 2.2 if critico else 1.3, "life": 0.15, "c": c})
	var s := {"p": o, "dados": {}, "stop": false}
	_nuevo(1.3, func(f, dt):
		for i in 4:
			if s.stop:
				break
			s.p += d * 34 * dt / 4
			var p: Vector3 = s.p
			if not _anda(p.x, p.z) or p.y < 0.05 or p.y > 12:
				s.stop = true
			if not mia or s.stop:
				continue
			for e in _enemigos(p.x, p.z, 0.8 if critico else 0.45):
				if s.dados.has(e.id) or p.y > _alto(e) + 0.4:
					continue
				s.dados[e.id] = true
				_golpe(e, (190 if critico else 70) * poder(), 20 if critico else 8, "rayo" if critico else "")
				if not critico:   # el cuarto atraviesa
					s.stop = true
				break
		n.position = Gen.sube(s.p)
		_fx("smoke_07", s.p.x, s.p.y, s.p.z, {"s": 0.25, "s1": 0.8, "life": 0.45, "c": c, "a": 0.35})
		if s.stop:
			f.t = f.dur,
		func(_f):
			_fx("star_09", s.p.x, s.p.y, s.p.z, {"s": 0.6, "s1": 3.2 if critico else 1.4, "life": 0.25, "c": c})
			j.efectos.chispas(s.p, 30 if critico else 12, c, 5.0, 0.09, 0.45)
			n.queue_free())

func _acto_fin(recarga := true):
	if acto.is_empty():
		return
	acto.area.queue_free()
	acto = {}
	arcabuz.visible = false
	if j.manos:
		j.manos.visible = true
	if recarga:
		_recarga()

func _acto_tick(dt: float):
	var P = j.P
	acto.t += dt
	acto.cd = maxf(0, acto.cd - dt)
	acto.kick = maxf(0, acto.kick - dt * 4)
	var movido: bool = Vector2(P.x - acto.x, P.z - acto.z).length() > 0.25 or P.y > 0.05 or P.dash > 0
	if movido or P.down or (acto.n >= 4 and acto.cd <= 0) or acto.t > 10:
		_acto_fin()
		return
	# solo se apunta dentro del abanico
	P.yaw = acto.yaw + clampf(angle_difference(acto.yaw, P.yaw), -0.6, 0.6)
	P.cd = maxf(P.cd, 0.2)
	P.altCd = maxf(P.altCd, 0.2)
	# el arma sale del velo girando
	var o := clampf((acto.t - 0.15) / 0.5, 0, 1)
	var e := 1 - pow(1 - o, 3)
	arcabuz.visible = o > 0
	arcabuz.position = Vector3(0.19, -0.23 - (1 - e) * 0.12 + acto.kick * 0.03, -0.45 - (1 - e) * 0.6 + acto.kick * 0.14)
	arcabuz.rotation = Vector3(acto.kick * 0.22, 0.05, (1 - e) * 2.4)
	arcabuz.scale = Vector3.ONE * (0.2 + 0.8 * e)
	if j.manos:
		j.manos.visible = false

# ============ Cazador: las otras dos ============
func _viento():
	var P = j.P
	if _cercano(P.x, P.z, 10) == null:
		_no("No hay a quién saltar")
		return
	_recarga()
	_sfx("dash")
	var tope := 4 + nivel()
	var s := {"dados": {}, "e": null, "t": 0.0, "n": 0, "x": 0.0, "z": 0.0, "espera": 0.0, "pitch": P.pitch}
	_nuevo(7.0, func(f, dt):
		P.inv = maxf(P.inv, 0.25)
		if s.e == null:
			s.espera -= dt
			if s.espera > 0:
				_pies(1.0, s.espera)
				return
			var e = _cercano(P.x, P.z, 10, s.dados) if s.n < tope else null
			if e == null:
				f.t = f.dur
				return
			s.dados[e.id] = true
			s.n += 1
			s.t = 0.0
			s.e = e
			s.x = P.x
			s.z = P.z
		_encarar(s.e.x, s.e.z)
		s.t += dt / 0.32
		var k := minf(1, s.t)
		var x := lerpf(s.x, s.e.x, k)
		var z := lerpf(s.z, s.e.z, k)
		if _anda(x, z) and not j.F.pit_at(x, z):
			P.x = x
			P.z = z
		P.y = maxf(0.02, _arco(k, 1.5))
		P.vy = 0.0
		P.pitch = lerpf(P.pitch, -0.85, minf(1.0, dt * 10))
		_pies(smoothstep(0.3, 0.9, k), s.t)
		_fx("smoke_07", P.x, 1.0, P.z, {"s": 0.3, "s1": 0.9, "life": 0.3, "c": 0x8affc8, "a": 0.5})
		if k < 1:
			return
		if j.enemigos.has(s.e.id):
			_golpe(s.e, 45 * poder(), 4)
			_fx("slash_02", s.e.x, 1.1, s.e.z, {"s": 1.6, "s1": 2.8, "life": 0.2, "c": 0x8affc8, "vr": 9.0})
		_enviar(12, [P.x, P.z])
		_sfx("dash")
		P.y = 0.0
		s.espera = 0.16
		s.e = null,
		func(_f):
			P.y = 0.0
			if s.n > 0:
				_aterriza(s.pitch))

# proyectil que persigue. Solo el de quien lo lanza hace daño
func _misil(o: Vector3, v: Vector3, c: Color, mio: bool, al_dar: Callable):
	var n := _nodo(o.x, o.z, o.y)
	var bola := SphereMesh.new()
	bola.radius = 0.16
	bola.height = 0.32
	bola.radial_segments = 8
	bola.rings = 4
	_mi(n, bola, _mat(c, 0.95))
	var s := {"p": o, "v": v, "cola": 0.0}
	_nuevo(3.0, func(f, dt):
		var p: Vector3 = s.p
		var e = _cercano(p.x, p.z, 16)
		if e != null and f.t > 0.18:
			var d := Vector3(e.x - p.x, _alto(e) * 0.6 - p.y, e.z - p.z)
			s.v = s.v.lerp(d.normalized() * 17, 1 - exp(-dt * 7))
			if d.length() < 0.8:
				if mio:
					al_dar.call(e)
				f.t = f.dur
		s.p += s.v * dt
		n.position = Gen.sube(s.p)
		s.cola -= dt
		if s.cola <= 0:
			s.cola = 0.04
			_fx("light_02", s.p.x, s.p.y, s.p.z, {"s": 0.3, "s1": 0.05, "life": 0.25, "c": c})
		if not _anda(s.p.x, s.p.z) or s.p.y < 0.05:
			f.t = f.dur,
		func(_f):
			_fx("star_04", s.p.x, s.p.y, s.p.z, {"s": 0.4, "s1": 1.1, "life": 0.25, "c": c})
			n.queue_free())

func _piel():
	var P = j.P
	_recarga()
	_sfx("dark")
	var d := dura(5)
	P.sombra = maxf(P.sombra, d)
	P.sombraA = j.SOMBRA_ANIM
	j.efectos.efk("oscuro", Vector3(P.x, 0.05, P.z), 1.2)
	_enviar(13, [P.x, P.z])
	var s := {"cd": 0.3}
	_nuevo(d, func(f, dt):
		P.sombra = maxf(P.sombra, f.dur - f.t)
		s.cd -= dt
		if s.cd > 0 or _cercano(P.x, P.z, 14) == null:
			return
		s.cd = 0.35
		var fr := _frente()
		var lado := randf_range(-4, 4)
		var v := Vector3(fr.x * 6 - fr.y * lado, 3, fr.y * 6 + fr.x * lado)
		_misil(Vector3(P.x, 1.4, P.z), v, Color("b07cff"), true, func(e): _golpe(e, 24 * poder(), 2))
		_enviar(14, [P.x, P.z, v.x, v.z]),
		func(_f): P.sombra = 0.0)

# ============ Hereje ============
func _ventisca():
	var t := _mira(14)
	var f := _frente()
	var x: float = t.x - (0.0 if t.e != null else f.x * 0.8)
	var z: float = t.z - (0.0 if t.e != null else f.y * 0.8)
	var el := int(j.P.get("elem", 0))
	if not _anda(x, z):
		Snd.sfx("no")
		return
	_recarga()
	_sfx(["dark", "meteor", "frz", "zap"][el])
	var d := dura(5)
	_tormenta(x, z, el, true, d)
	_enviar(3, [x, z, el, d])

# alto de la sala en ese punto, para no atravesar el techo
func _techo(x: float, z: float) -> float:
	var h: float = 0.0
	var k: int = int(floor(z / j.T)) * j.F.W + int(floor(x / j.T))
	if k >= 0 and k < j.F.hgt.size():
		h = j.F.hgt[k]
	return h if h > 1 else 6.0

# un solo tornado (MagicTornade); la mejora elegida le suma su elemento
func _tormenta(x: float, z: float, el: int, mia: bool, d: float):
	var c := Color(ELEM[el][1])
	var h := clampf(_techo(x, z) - 0.2, 2.6, 5.0)
	var radio := 4.2
	var extra: String = ["", "fuego", "hielo", "rayo"][el]
	var s := {"cd": 0.0, "chispa": 0.0, "efk": 0.0, "extra": 0.3}
	_fx("twirl_02", x, 0.1, z, {"flat": true, "s": 7.0, "s1": 8.0, "life": d, "c": c, "a": 0.3, "vr": -6.0})
	_nuevo(d, func(f, dt):
		s.efk -= dt
		if s.efk <= 0 and f.dur - f.t > 0.4:
			s.efk = 0.7
			j.efectos.efk("vacio", Vector3(x, 0.05, z), 1.7)
		if extra != "":
			s.extra -= dt
			if s.extra <= 0:
				s.extra = 1.1
				j.efectos.efk(extra, Vector3(x, 0.1, z), 1.4)
		s.chispa -= dt
		if s.chispa <= 0:
			s.chispa = 0.05
			var a := randf() * TAU
			var y := randf() * h
			var r := 0.5 + y * 0.55
			_fx(["smoke_04", "flame_02", "star_04", "spark_05"][el], x + cos(a) * r, y, z + sin(a) * r,
				{"s": 0.45, "s1": 1.0, "life": 0.4, "c": c, "vr": 5.0, "a": 0.8 if el > 0 else 0.35,
				"vx": -sin(a) * 7, "vz": cos(a) * 7, "vy": 1.6})
		if _auth():
			for e in _enemigos(x, z, radio):
				if e.T.has("boss"):
					continue
				if el == 2:
					e.slow = maxf(e.slow, 2.5)   # al salir siguen helados
				# en el tornado dan vueltas y no pueden atacar
				if e.st != j.STAG:
					j._estado(e, j.STAG)
				e.st_t = 0.0
				e.cd = maxf(e.cd, 0.5)
				var v := Vector2(e.x - x, e.z - z)
				var ang: float = v.angle() + dt * 4
				var nr: float = lerpf(v.length(), 1.7, minf(1, dt * 2.5))
				j.mover(e, x + cos(ang) * nr - e.x, z + sin(ang) * nr - e.z, e.T.r * 0.8, e.room, false)
		# flotando (se ve en todas las pantallas)
		var k := minf(1, minf(f.t * 2, (f.dur - f.t) * 3))
		for e in _enemigos(x, z, radio):
			if not e.T.has("boss"):
				e.m.position.y += (1.1 + sin(f.t * 5 + e.id) * 0.25) * k
				e.m.rotation.y = f.t * 7 + e.id
		s.cd -= dt
		if mia and s.cd <= 0:
			s.cd = 0.5
			for e in _enemigos(x, z, radio):
				if el == 3:
					j.efectos.rayo(Vector3(x, h, z), Vector3(e.x, _alto(e) * 0.5, e.z), c, 0.15)
				_golpe(e, (13 if el > 0 else 7) * poder(), 0, ELEM[el][2]))

const NOTAS := [["ff6a20", "fuego", "flame_02", "meteor", "fuego"], ["6ac8ff", "hielo", "star_04", "frz", "hielo"],
	["c8a0ff", "rayo", "spark_05", "zap", "rayo"], ["ffffff", "rayo", "star_09", "boom", "luz"]]

func _nota(x: float, z: float, i: int, mia: bool):
	var q: Array = NOTAS[i]
	var c := Color(q[0])
	var r := 5.5 if i == 3 else 3.2
	_aro(x, z, r, c)
	_fx(q[2], x, 1.2, z, {"s": 1.5, "s1": r * 1.5, "life": 0.4, "c": c})
	j.efectos.efk(q[4], Vector3(x, 0.05, z), 2.2 if i == 3 else 1.3)
	_sfx(q[3], x, z)
	_sacude(0.8 if i == 3 else 0.3)
	if mia:
		for e in _enemigos(x, z, r):
			_golpe(e, (90 if i == 3 else 30) * poder(), 14 if i == 3 else 4, q[1])

func _sinfonia():
	_recarga()
	var s := {"n": 0, "x": 0.0, "z": 0.0}
	_nuevo(3.0, func(f, _dt):
		if s.n >= 4 or f.t < s.n * 0.7 + 0.05:
			return
		if s.n < 3:   # las tres primeras siguen la mira; la última cae donde la tercera
			var t := _mira(16)
			var fr := _frente()
			s.x = t.x - (0.0 if t.e != null else fr.x * 0.5)
			s.z = t.z - (0.0 if t.e != null else fr.y * 0.5)
		_nota(s.x, s.z, s.n, true)
		_enviar(15, [s.x, s.z, s.n])
		s.n += 1)

func _orbes(x: float, z: float, tope: int, mios: bool):
	var s := {"n": 0}
	_nuevo(tope * 0.09 + 0.1, func(f, _dt):
		while s.n < tope and f.t > s.n * 0.09:
			var a: float = s.n * 2.4
			s.n += 1
			var cx: float = j.P.x if mios else x
			var cz: float = j.P.z if mios else z
			_misil(Vector3(cx, 2.2, cz), Vector3(cos(a) * 7, 2, sin(a) * 7), Color("c8a0ff"), mios, func(e): _golpe(e, 20 * poder(), 2)))

func _enjambre():
	_recarga()
	_sfx("zap")
	var n := 12 + 2 * nivel()
	_orbes(j.P.x, j.P.z, n, true)
	_enviar(16, [j.P.x, j.P.z, n])

# ============ Bárbaro: Coz ============
func _crear_pierna() -> Node3D:
	var g := Node3D.new()
	var piel := _solido(Color("b87a58"))
	var cuero := _solido(Color("3a2416"))
	var pelo := _solido(Color("6a5a48"), 0.0, 1.0)
	var hierro := _solido(Color("62656e"), 0.8, 0.4)
	var capsula := func(r: float, l: float, mat: Material, z: float):
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = l + r * 2
		_mi(g, c, mat, Vector3(0, 0, z)).rotation.x = PI / 2
	var caja := func(t: Vector3, mat: Material, p: Vector3):
		var b := BoxMesh.new()
		b.size = t
		_mi(g, b, mat, p)
	capsula.call(0.13, 0.34, cuero, 0.34)    # muslo
	capsula.call(0.085, 0.36, piel, -0.1)    # espinilla
	capsula.call(0.105, 0.2, cuero, -0.24)   # caña de la bota
	for z in [-0.12, -0.32]:
		capsula.call(0.115, 0.01, hierro, z)
	capsula.call(0.12, 0.03, pelo, -0.09)
	caja.call(Vector3(0.19, 0.3, 0.14), cuero, Vector3(0, 0.08, -0.46))    # pie, con la suela por delante
	caja.call(Vector3(0.21, 0.33, 0.045), hierro, Vector3(0, 0.09, -0.55))
	var l := OmniLight3D.new()
	l.light_color = Color("ffc090")
	l.light_energy = 0.7
	l.omni_range = 1.4
	l.position = Vector3(-0.4, 0.4, 0)
	g.add_child(l)
	g.visible = false
	j.arma_vista.add_child(g)
	return g

func _coz():
	if pierna == null:
		pierna = _crear_pierna()
	_recarga()
	_sfx("rage")
	patada = {"t": 0.0, "dada": false}

func _coz_tick(dt: float):
	var P = j.P
	patada.t += dt
	var t: float = patada.t
	var k := pow(t / 0.18, 2) if t < 0.18 else (1.0 if t < 0.32 else maxf(0, 1 - (t - 0.32) / 0.23))
	pierna.visible = true
	pierna.position = Vector3(0.16 - k * 0.08, -0.78 + k * 0.48, -0.15 - k * 0.55)
	pierna.rotation = Vector3(-0.5 + k * 0.72, 0.12, -0.1)
	if not patada.dada and t >= 0.18:
		patada.dada = true
		var f := _frente()
		_sacude(0.6)
		_sfx("slam")
		for e in _enemigos(P.x, P.z, 3.4):
			if Vector2(e.x - P.x, e.z - P.z).normalized().dot(f) > 0.55:
				_golpe(e, 45 * poder(), 34, "rayo")
				_fx("star_09", e.x, 1.0, e.z, {"s": 0.8, "s1": 2.4, "life": 0.2, "c": 0xffb060})
		_flecha(P.x, P.z, f.x, f.y, dura(5))
		_enviar(4, [P.x, P.z, f.x, f.y, dura(5)])
	if t > 0.55:
		patada = {}
		pierna.visible = false

# la flecha del suelo frena a todos los que la pisan
func _flecha(x: float, z: float, dx: float, dz: float, d: float):
	var largo := 1.0
	while largo < 9 and _anda(x + dx * (largo + 0.5), z + dz * (largo + 0.5)):
		largo += 0.5
	var punta := minf(1.8, largo * 0.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := func(lado: float, a: float):
		st.add_vertex(Gen.sube(Vector3(x + dx * a - dz * lado, 0.1, z + dz * a + dx * lado)))
	var cuerpo := largo - punta
	var a := 0.4
	while a < cuerpo - 0.001:   # a trozos, para seguir el terreno
		var b := minf(cuerpo, a + 1.0)
		for q in [[-0.6, a], [-0.6, b], [0.6, b], [-0.6, a], [0.6, b], [0.6, a]]:
			p.call(q[0], q[1])
		a = b
	p.call(-1.3, cuerpo)
	p.call(0.0, largo)
	p.call(1.3, cuerpo)
	var mat := _mat(Color("ff7a20"), 0.5)
	var mi := _mi(self, st.commit(), mat)
	for i in range(1, int(largo)):
		_fx("scorch_02", x + dx * i, 0.05, z + dz * i, {"flat": true, "s": 1.6, "life": d, "c": 0x0c0806, "add": false, "a": 0.6, "fin": 0.7})
	_nuevo(d, func(f, _dt):
		mat.albedo_color.a = (0.35 + sin(f.t * 6) * 0.12) * minf(1, (f.dur - f.t) / 1.2)
		if not _auth():
			return
		for e in j.enemigos.values():
			var v := Vector2(e.x - x, e.z - z)
			var sigue := v.x * dx + v.y * dz
			if sigue > 0 and sigue < largo and absf(v.x * dz - v.y * dx) < 1.3:
				e.slow = maxf(e.slow, 0.5),
		func(_f): mi.queue_free())

func _presa():
	var mejor = null
	for e in _enemigos(j.P.x, j.P.z, 14):
		if mejor == null or e.hp / e.vida < mejor.hp / mejor.vida:
			mejor = e
	return mejor

func _ejecutor():
	var P = j.P
	if _presa() == null:
		_no("No hay presa")
		return
	_recarga()
	_sfx("rage")
	var tope := 4 + nivel()
	var s := {"e": null, "t": 0.0, "n": 0, "x": 0.0, "z": 0.0, "espera": 0.0, "pitch": P.pitch, "alto": 2.0}
	_nuevo(8.0, func(f, dt):
		P.inv = maxf(P.inv, 0.25)
		if s.e == null:
			s.espera -= dt
			if s.espera > 0:
				_pies(1.0, s.espera)
				P.pitch = MIRA_ABAJO
				return
			var e = _presa() if s.n < tope else null
			if e == null:
				f.t = f.dur
				return
			s.n += 1
			s.t = 0.0
			s.e = e
			s.x = P.x
			s.z = P.z
			s.alto = _alto_salto(3.0)
		_encarar(s.e.x, s.e.z)
		s.t += dt / 0.65
		var k := minf(1, s.t)
		var x := lerpf(s.x, s.e.x, k)
		var z := lerpf(s.z, s.e.z, k)
		if _anda(x, z) and not j.F.pit_at(x, z):
			P.x = x
			P.z = z
		P.y = maxf(0.02, _arco(k, s.alto))
		P.vy = 0.0
		P.pitch = lerpf(s.pitch if s.n == 1 else MIRA_ABAJO, MIRA_ABAJO, smoothstep(0.1, 0.6, k))
		_pies(smoothstep(0.4, 0.95, k), s.t)
		if k < 1:
			return
		P.y = 0.0
		var blanco = s.e
		_aro(P.x, P.z, 3, Color("ff4a40"))
		_enviar(17, [P.x, P.z])
		_sfx("slam")
		_sacude(0.7)
		var antes: float = blanco.hp
		var vivo: bool = j.enemigos.has(blanco.id)
		if vivo:
			_golpe(blanco, 85 * poder(), 10, "rayo")
		for e in _enemigos(P.x, P.z, 3):
			if e != blanco:
				_golpe(e, 30 * poder(), 10)
		# si no muere, se acabó la cadena (el invitado no sabe aún la vida: sigue si estaba casi muerto)
		if vivo and j.enemigos.has(blanco.id) and (_auth() or antes / blanco.vida > 0.25):
			f.t = f.dur
		s.e = null
		s.espera = 0.3,
		func(_f):
			P.y = 0.0
			if s.n > 0:
				_aterriza(s.pitch))

func _aura_sangre(duenio: String, d: float):
	var s := {"cd": 0.0}
	_nuevo(d, func(_f, dt):
		var o = j.P if duenio == "" else j.coop.aliados.get(duenio)
		s.cd -= dt
		if o == null or s.cd > 0:
			return
		s.cd = 0.12
		_fx("flame_02", o.x + randf_range(-0.5, 0.5), 0.3 + randf(), o.z + randf_range(-0.5, 0.5), {"s": 0.5, "s1": 1.2, "life": 0.4, "c": 0xff2a40, "a": 0.55, "vy": 1.2}))

func _ultima_sangre():
	var P = j.P
	_recarga()
	_sfx("rage")
	var d := dura(5)
	_aro(P.x, P.z, 4, Color("ff2a55"))
	_aura_sangre("", d)
	_enviar(18, [d])
	_sangre += 1
	var vistos := {}
	_nuevo(d, func(_f, _dt):
		P.furia = maxf(P.furia, 0.2)
		# cada enemigo cercano que desaparece cuenta como muerte
		for id in vistos.keys():
			if not j.enemigos.has(id):
				vistos.erase(id)
				_cura(0.05)
		for e in _enemigos(P.x, P.z, 9):
			vistos[e.id] = true,
		func(_f): _sangre = maxi(0, _sangre - 1))

# ============ Nigromante: Titán del osario ============
# busca un hueco libre alrededor, dentro de la misma sala
func _hueco():
	var P = j.P
	var sala: int = j._sala_de(P.x, P.z)
	var libre := func(x: float, z: float) -> bool:
		return _anda(x, z) and j._sala_de(x, z) == sala and not j.F.pit_at(x, z)
	# primero a los lados de la mirada, para no taparte la vista
	for r in [4.2, 5.0, 3.4, 6.0]:
		for giro in [1.1, -1.1, 0.8, -0.8, 1.6, -1.6, 2.3, -2.3, PI, 0.4, -0.4, 0.0]:
			var a: float = P.yaw + giro
			var x: float = P.x - sin(a) * r
			var z: float = P.z - cos(a) * r
			var bien: bool = libre.call(x, z)
			for i in 8:
				bien = bien and libre.call(x + cos(i * TAU / 8) * 1.7, z + sin(i * TAU / 8) * 1.7)
			if bien and sala >= 0:
				bien = not j.F.rooms[sala].cols.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.r + 1.4)
			if bien:
				return Vector2(x, z)
	return null

func _titan():
	var p = _hueco()
	if p == null:
		_no("No hay sitio para el titán")
		return
	_recarga()
	_sfx("dark")
	_sfx("boom")
	var d := dura(10)
	_brota_titan(p.x, p.y, true, d)
	_enviar(5, [p.x, p.y, d])

func _brota_titan(x: float, z: float, mio: bool, d: float):
	var alto := clampf(_techo(x, z) - 0.35, 2.4, 4.6)   # nunca atraviesa el techo
	var raiz := _nodo(x, z)
	var cuerpo := Node3D.new()
	raiz.add_child(cuerpo)
	# el coloso del juego hecho piedra y enterrado hasta la cadera
	var bicho: Modelo = Modelos.crear("coloso")
	var esc: float = alto / (bicho.alto * 0.6)
	var k := alto / 4.0
	bicho.scale = Vector3.ONE * esc
	bicho.position.y = -bicho.alto * 0.4 * esc
	cuerpo.add_child(bicho)
	var piedra: Texture2D = Roca.textura()
	for mi in bicho.find_children("*", "MeshInstance3D", true, false):
		var base = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		if base is ShaderMaterial:
			var m: ShaderMaterial = base.duplicate()
			m.set_shader_parameter("albedo", piedra)
			m.set_shader_parameter("tinte", Color("a29c90"))
			m.set_shader_parameter("emision", Color(0.05, 0.02, 0.09))
			mi.material_override = m
	var golpe_anim: String = bicho.K.get("atk", "atk")
	# corro de rocas rotas donde sale de la tierra
	var roca: ArrayMesh = Roca.malla()
	var suelo := _solido(Color("6c665c"), 0.0, 1.0)
	suelo.albedo_texture = piedra
	for i in 9:
		var a := i * TAU / 9.0
		var mi := _mi(cuerpo, roca, suelo, Vector3(cos(a), 0, sin(a)) * 1.15 * k)
		mi.scale = Vector3.ONE * (0.28 + 0.12 * (i % 3)) * k
		mi.rotation.y = a * 2.0
	var luz := OmniLight3D.new()
	luz.light_color = Color("a060ff")
	luz.light_energy = 2.0
	luz.omni_range = 6
	luz.position = Vector3(0, 2.2, 1.2) * k
	cuerpo.add_child(luz)
	j.efectos.efk("meteoro", Vector3(x, 0.05, z), 1.3)
	j.efectos.efk("escudo", Vector3(x, 0.05, z), 1.6)
	var sala: int = j._sala_de(x, z)
	var col := {"x": x, "z": z, "r": 1.05 * k, "h": 99.0, "t": "titan"}
	if sala >= 0:
		j.F.rooms[sala].cols.append(col)
	_fx("scorch_02", x, 0.06, z, {"flat": true, "s": 4.5, "life": d, "c": 0x0c0806, "add": false, "a": 0.8, "fin": 0.85})
	_fx("magic_02", x, 0.09, z, {"flat": true, "s": 3.0, "s1": 5.0, "life": 1.2, "c": 0xb070ff, "vr": 2.0})
	j.efectos.chispas(Vector3(x, 0.3, z), 50, Color("7a7060"), 6.0, 0.22, 1.0)
	var s := {"cd": 1.3, "golpe": {}}
	raiz.rotation.y = atan2(j.P.x - x, j.P.z - z)
	cuerpo.position.y = -alto
	_nuevo(d, func(f, dt):
		var sube := minf(1, f.t / 1.1)
		var baja := minf(1, (f.dur - f.t) / 0.9)
		cuerpo.position.y = (minf(sube, baja) - 1) * alto + sin(f.t * 1.6) * 0.04
		if sube < 1:
			_sacude(0.25)
		s.cd -= dt
		var cerca = _cercano(x, z, 4.2)
		var golpe: Dictionary = s.golpe
		var hacia = null
		if not golpe.is_empty():
			hacia = Vector2(golpe.x, golpe.z)
		elif cerca != null:
			hacia = Vector2(cerca.x, cerca.z)
		if hacia != null:
			raiz.rotation.y += angle_difference(raiz.rotation.y, atan2(hacia.x - x, hacia.y - z)) * minf(1, dt * 7)
		if cerca != null and s.cd <= 0 and sube >= 1 and baja >= 1:
			s.cd = 1.5
			s.golpe = {"t": 0.0, "x": cerca.x, "z": cerca.z, "dado": false}
		if s.golpe.is_empty():
			bicho.animar("idle", f.t * 0.7, true)
			return
		s.golpe.t += dt
		var t: float = s.golpe.t
		var pega: float = bicho.duracion(golpe_anim) * float(bicho.K.get("hit", 0.5))
		bicho.animar(golpe_anim, pega * t / 0.6 if t < 0.6 else pega + (t - 0.6), false, 0.3)
		if t >= 0.6 and not s.golpe.dado:
			s.golpe.dado = true
			var px: float = s.golpe.x
			var pz: float = s.golpe.z
			_aro(px, pz, 1.9, Color("b070ff"))
			j.efectos.efk("meteoro", Vector3(px, 0.05, pz), 0.8)
			_sfx("boom", px, pz)
			_sacude(0.35)
			if mio:
				for e in _enemigos(px, pz, 1.9):
					_golpe(e, 65 * poder(), 12, "rayo")
		if t > 1.1:
			s.golpe = {},
		func(_f):
			if sala >= 0 and sala < j.F.rooms.size():
				j.F.rooms[sala].cols.erase(col)
			j.efectos.chispas(Vector3(x, 1.0, z), 40, Color("7a7060"), 5.0, 0.22, 1.0)
			raiz.queue_free())

func _requiem():
	_recarga()
	var P = j.P
	var s := {"n": 0}
	_nuevo(2.4, func(f, _dt):
		if s.n >= 4 or f.t < s.n * 0.55 + 0.05:
			return
		s.n += 1
		_sfx("dark")
		var fr := _frente()
		var ultima: bool = s.n == 4
		for i in range(-3, 4):
			var v := fr.rotated(i * 0.22) * 12
			var c := Color.WHITE if ultima else Color("a0ffb0")
			_misil(Vector3(P.x, 1.4, P.z), Vector3(v.x, 0, v.y), c, true, func(e):
				_golpe(e, (30 if ultima else 17) * poder(), 3)
				if ultima:
					_cura(0.025))
			if i % 3 == 0:
				_enviar(19, [P.x, P.z, v.x, v.y]))

func _nube(x: float, z: float):
	_fx("smoke_04", x, 1.2, z, {"s": 0.8, "s1": 2.2, "life": 0.6, "c": 0x80a020, "a": 0.6})
	j.efectos.chispas(Vector3(x, 1.0, z), 8, Color("b8e040"), 2.5, 0.08, 0.5, 1.0)

func _plaga():
	var t := _mira(16)
	var primero = t.e if t.e != null else _cercano(t.x, t.z, 6)
	if primero == null:
		_no("No hay a quién infectar")
		return
	_recarga()
	_sfx("dark")
	var enfermos := {primero.id: Vector2(primero.x, primero.z)}
	var tuvieron := {primero.id: true}
	var s := {"cd": 0.0}
	_nuevo(dura(8), func(f, dt):
		s.cd -= dt
		var late: bool = s.cd <= 0
		if late:
			s.cd = 0.5
		for id in enfermos.keys():
			var e = j.enemigos.get(id)
			if e != null and (e.hp > 0):
				enfermos[id] = Vector2(e.x, e.z)
				if late:
					_nube(e.x, e.z)
					_enviar(20, [e.x, e.z])
					_golpe(e, 14 * poder(), 0)
				continue
			var ult: Vector2 = enfermos[id]   # ha muerto: salta a los dos más cercanos
			enfermos.erase(id)
			for i in 2:
				var o = _cercano(ult.x, ult.y, 8, tuvieron)
				if o == null:
					break
				tuvieron[o.id] = true
				enfermos[o.id] = Vector2(o.x, o.z)
				j.efectos.rayo(Vector3(ult.x, 1.0, ult.y), Vector3(o.x, 1.0, o.z), Color("b8e040"), 0.3)
		if enfermos.is_empty():
			f.t = f.dur)

# ============ control ============
# después de colocar los modelos de los enemigos, antes de la cámara
func tick(dt: float):
	if not acto.is_empty():
		_acto_tick(dt)
	if not salto.is_empty():
		_salto_tick(dt)
	if not patada.is_empty():
		_coz_tick(dt)
	for f in vivos.duplicate():
		f.t += dt
		if f.t < f.dur:
			f.tick.call(f, dt)
		if f.t >= f.dur and vivos.has(f):
			vivos.erase(f)
			if f.fin.is_valid():
				f.fin.call(f)

# lo que ha lanzado un compañero: aquí solo se ve (y el anfitrión, además, mueve a los enemigos)
func remoto(de: String, a: Array):
	var k := int(a[0])
	if k == 9:
		if str(a[1]) == j.coop.red.yo:
			j.P.guard = 5.0
		return
	var n := []
	for i in range(1, a.size()):
		n.append(clampf(float(a[i]), -9999, 9999))
	n.resize(8)
	for i in 8:
		if n[i] == null:
			n[i] = 0.0
	match k:
		0: _marca_caida(n[0], n[1])
		1: _velo(n[0], n[1], n[2])
		2: _bala(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6] > 0, false)
		3: _tormenta(n[0], n[1], clampi(int(n[2]), 0, 3), false, clampf(n[3], 1, 20))
		4: _flecha(n[0], n[1], n[2], n[3], clampf(n[4], 1, 20))
		5: _brota_titan(n[0], n[1], false, clampf(n[2], 1, 30))
		10: _aura_santa(de, clampf(n[0], 1, 20), false)
		11: _campanas(n[0], n[1], false)
		12: _fx("slash_02", n[0], 1.1, n[1], {"s": 1.6, "s1": 2.8, "life": 0.2, "c": 0x8affc8, "vr": 9.0})
		13: j.efectos.efk("oscuro", Vector3(n[0], 0.05, n[1]), 1.2)
		14: _misil(Vector3(n[0], 1.4, n[1]), Vector3(n[2], 3, n[3]), Color("b07cff"), false, Callable())
		15: _nota(n[0], n[1], clampi(int(n[2]), 0, 3), false)
		16: _orbes(n[0], n[1], clampi(int(n[2]), 1, 40), false)
		17: _aro(n[0], n[1], 3, Color("ff4a40"))
		18: _aura_sangre(de, clampf(n[0], 1, 20))
		19: _misil(Vector3(n[0], 1.4, n[1]), Vector3(n[2], 0, n[3]), Color("a0ffb0"), false, Callable())
		20: _nube(n[0], n[1])
