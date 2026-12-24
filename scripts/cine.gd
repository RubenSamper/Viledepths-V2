extends Node3D
# Animaciones de cámara: la llegada por un portal al empezar, y la entrada y muerte de los jefes (cine.js).
# Se saltan con cualquier tecla o clic. Mientras duran nadie te hace daño.
const Ambiente = preload("res://scripts/ambiente.gd")
const DENTRO := 7.2
const DENTRO_CORTA := 2.6
const FUERA := 3.8
const LLEGADA := 5.4

var j
var c := {}
var lento := 0.0
var pedido := []   # jefe que acaba de salir: [id, segundos que faltan]
var figura: Node3D
var portal: Node3D
var extras: Node3D   # luces y rayos que solo existen durante la cinemática

func _init(juego):
	j = juego

func activo() -> bool:
	return not c.is_empty()

# en la llegada y en la presentación del jefe el mundo espera
func bloquea() -> bool:
	return activo() and c.k != "fuera"

static func suave(a: float, b: float, t: float) -> float:
	var k := clampf((t - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)

# ---------- llegada por el portal
func entrada():
	fin()
	var P = j.P
	var ini := Vector3(P.x, 0, P.z)
	var f := Vector3(-sin(P.yaw), 0, -cos(P.yaw))
	var largo := 2.8
	while largo > 0.8 and not j._libre(ini.x + f.x * largo, ini.z + f.z * largo, 0.42, -1, true):
		largo -= 0.2
	var hasta := ini + f * largo
	P.x = hasta.x
	P.z = hasta.z
	P.vx = 0.0
	P.vz = 0.0
	P.safe = Vector2(P.x, P.z)
	var medio := ini.lerp(hasta, 0.5)
	c = {"k": "llegada", "t": 0.0, "dur": LLEGADA, "ini": ini, "hasta": hasta, "f": f, "cierre": false,
		"cam": _hueco(medio.x, medio.z, atan2(f.x, f.z) + 0.7, 4.8, 2.1, 2.6)}
	portal = _portal()
	portal.position = ini + Vector3(0, 1.25, 0)
	portal.rotation.y = atan2(f.x, f.z)
	portal.scale = Vector3.ONE * 0.001
	var cls: int = P.cls
	var piel: Dictionary = Modelos.mon_datos().SKINS["aliado%d" % cls].duplicate()
	var arma: String = P.w[P.cur].b
	piel.erase("R")
	piel.erase("L")
	if Modelos.mx_datos().has("w_" + arma):
		piel.R = "w_" + arma
	if D.WP[arma].get("sh", 0) and Modelos.mx_datos().has("w_escudo"):
		piel.L = "w_escudo"
	piel.tinte = [cls] + j.Aspecto.de(j.meta, cls)
	figura = Modelo.new()
	figura.montar_esqueleto(piel)
	figura.visible = false
	figura.rotation.y = atan2(f.x, f.z)
	add_child(figura)
	c.nombre = "Planta %d · %s" % [j.planta, j.F.nombre]
	c.lore = "Comienza el descenso"
	if j.horda.h != null:
		c.nombre = "Modo Horda"
		c.lore = "Aguanta las oleadas"
	c.t_cartel = 3.0
	Snd.sfx("portal")
	j.efectos.anillo(ini.x, ini.z, 3.0, Color("a060ff"), 0.9)
	j.sacudida = maxf(j.sacudida, 0.35)
	tick(0.0)

func _portal() -> Node3D:
	var raiz := Node3D.new()
	add_child(raiz)
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded,cull_disabled,fog_disabled;\nvoid fragment(){vec2 p=(UV-.5)*2.;float r=length(p);if(r>1.)discard;float a=atan(p.y,p.x);float g=.5+.5*sin(a*3.+r*11.-TIME*5.);float h=.5+.5*sin(a*7.-r*19.-TIME*3.);vec3 k=mix(vec3(.04,0.,.1),vec3(.42,.16,.95),g*h+.25*g);k+=vec3(.7,.55,1.)*pow(r,6.)*1.8;k+=vec3(.9,.8,1.)*pow(max(0.,1.-r*2.6),2.);ALBEDO=k*1.4;}"
	var disco := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.1, 2.5)
	disco.mesh = q
	var m := ShaderMaterial.new()
	m.shader = sh
	disco.material_override = m
	raiz.add_child(disco)
	var aro := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 1.0
	t.outer_radius = 1.14
	aro.mesh = t
	var ma := StandardMaterial3D.new()
	ma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ma.albedo_color = Color(1.7, 1.1, 3.0)
	aro.material_override = ma
	aro.rotation.x = PI / 2
	aro.scale = Vector3(1.0, 1.0, 1.19)
	raiz.add_child(aro)
	var chispas := Ambiente.particulas(110, Vector3(1.05, 1.25, 0.1), Color(0.72, 0.5, 1.0, 0.9), Vector3(0, 0.35, 0), 0.07, 1.1)
	raiz.add_child(chispas)
	var l := OmniLight3D.new()
	l.light_color = Color(0.62, 0.38, 1.0)
	l.light_energy = 3.5
	l.omni_range = 9.0
	l.position = Vector3(0, 0, 0.6)
	raiz.add_child(l)
	return raiz

# ---------- jefes
func pedir(id: int):
	pedido = [id, 0.35]

func _jefe_entra(id: int):
	var e = j.enemigos.get(id)
	if e == null:
		return
	fin()
	var vistos: Dictionary = j.meta.d.get("cine", {})
	var corta: bool = vistos.has(e.T.k)
	vistos[e.T.k] = 1
	j.meta.d.cine = vistos
	var P = j.P
	var R := maxf(6.0, float(e.T.get("r", 1.0)) * 5 + 3)
	var a0 := atan2(P.x - e.x, P.z - e.z)
	c = {"k": "dentro", "t": 0.0, "dur": DENTRO_CORTA if corta else DENTRO, "corta": corta, "id": id, "nombre": e.T.n, "lore": e.T.get("lore", ""),
		"bx": e.x, "bz": e.z, "a0": a0, "R": R, "r": float(e.T.get("r", 1.0)), "h": e.m.alto * e.sc,
		"ojo": Vector3(P.x, P.y + 1.65, P.z), "rugido": false, "cartel": false, "t_cartel": 0.5 if corta else 3.1, "t_rugido": 0.6 if corta else 2.7}
	e.yaw = a0   # el jefe mira al que llega
	Snd.sfx("gate")
	# luz de contra del color del pozo y luz baja de frente, para que se recorte
	extras = Node3D.new()
	add_child(extras)
	var d := Vector3(sin(a0), 0, cos(a0))
	var pie := Vector3(e.x, 0, e.z)
	_luz(pie - d * 1.8 + Vector3(0, c.h * 0.9, 0), Color("ff3a1a"), 5.0, 7.0)
	_luz(pie + d * 2.2 + Vector3(0, 0.35, 0), Color("ffb060"), 1.6, 6.0)

func _luz(pos: Vector3, color: Color, fuerza: float, alcance: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = fuerza
	l.omni_range = alcance
	l.position = pos
	extras.add_child(l)
	return l

func jefe_cae(e):
	fin()
	var P = j.P
	var alto: float = e.m.alto * e.sc
	c = {"k": "fuera", "t": 0.0, "dur": FUERA, "nombre": "Vencido", "lore": e.T.n, "bx": e.x, "bz": e.z, "a1": atan2(P.x - e.x, P.z - e.z),
		"R": maxf(7.0, float(e.T.get("r", 1.0)) * 5 + 4), "h": alto, "r": float(e.T.get("r", 1.0)), "cartel": false, "t_cartel": 1.7, "estallo": false}
	lento = 1.6
	Snd.sfx("boom")
	j.sacudida = maxf(j.sacudida, 0.7)
	extras = Node3D.new()
	extras.position = Vector3(e.x, alto * 0.45, e.z)
	add_child(extras)
	# rayos de luz que salen del cuerpo hasta reventar
	for i in 11:
		var eje := Node3D.new()
		eje.rotation = Vector3(randf_range(-1.3, 1.3), randf() * TAU, randf_range(-1.3, 1.3))
		var haz := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = randf_range(0.12, 0.3)
		cil.bottom_radius = 0.015
		cil.height = randf_range(2.5, 4.5)
		cil.radial_segments = 6
		haz.mesh = cil
		haz.position.y = cil.height / 2
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(2.2, 1.5, 0.7, 0.4)
		haz.material_override = m
		eje.add_child(haz)
		eje.scale = Vector3.ONE * 0.001
		eje.set_meta("sale", 0.1 + i * 0.1)
		extras.add_child(eje)
	_luz(Vector3.ZERO, Color("ffc070"), 0.0, 14.0).set_meta("centro", true)

# un punto de cámara dentro de la sala, sin pilares ni paredes delante
func _hueco(cx: float, cz: float, ang: float, R: float, h: float, minimo := 3.5) -> Vector3:
	var F = j.F
	var id: int = F.cell_at(cx, cz)
	var vale := func(x: float, z: float) -> bool:
		var cel: int = F.cell_at(x, z)
		if (cel == -1) if id == -1 else (cel != id):
			return false
		if id >= 0 and id < 1000:
			for q in F.rooms[id].cols:
				if Vector2(q.x - x, q.z - z).length() < q.get("r", 0.5) + 0.5:
					return false
		return true
	for da in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.4, -2.4, 3.1]:
		var a: float = ang + da
		var r := R
		while r >= minimo:
			var x := cx + sin(a) * r
			var z := cz + cos(a) * r
			if vale.call(x, z) and vale.call(x + 0.8, z) and vale.call(x - 0.8, z) and vale.call(x, z + 0.8) and vale.call(x, z - 0.8):
				return Vector3(x, h, z)
			r -= 0.3
	return Vector3(cx + sin(ang) * minimo, h + 1.0, cz + cos(ang) * minimo)

# ---------- cada fotograma
func esperar_jefe(dt: float):
	if not pedido.is_empty():
		pedido[1] -= dt
		if pedido[1] <= 0:
			var id: int = pedido[0]
			pedido = []
			_jefe_entra(id)

func tick(dt: float):
	if not activo():
		return
	c.t += dt
	j.P.inv = maxf(j.P.inv, 0.6)
	j.arma_vista.visible = false
	match c.k:
		"llegada":
			_tick_llegada()
		"dentro":
			_tick_dentro()
		"fuera":
			_tick_fuera()
	if activo() and c.t >= c.dur:
		fin()

func _tick_llegada():
	var t: float = c.t
	if not c.get("cartel", false) and t > c.t_cartel:
		c.cartel = true
	var abre := suave(0.0, 0.8, t)
	var cierra := suave(2.9, 3.5, t)
	if portal:
		var k := maxf(0.001, abre * (1.0 - cierra) * (1.0 + 0.12 * sin(abre * PI)))
		portal.scale = Vector3(k, k, 1.0)
		portal.visible = cierra < 1.0
	if not c.cierre and t > 2.9:
		c.cierre = true
		Snd.sfx("portal")
		j.efectos.chispas(c.ini + Vector3(0, 1.2, 0), 40, Color("b080ff"), 4.0, 0.08, 0.7, 2.0)
	var andar := clampf((t - 1.0) / 1.7, 0.0, 1.0)
	var pos: Vector3 = (c.ini - c.f * 0.35).lerp(c.hasta, andar)
	var mezcla := suave(3.7, c.dur, t)
	if figura:
		figura.visible = t > 1.0 and mezcla < 0.55
		figura.position = pos
		figura.animar("walk" if andar < 1.0 else "idle", t, true, 0.5)
	var mira: Vector3 = c.ini.lerp(pos, suave(1.0, 2.2, t)) + Vector3(0, 1.2, 0)
	var ojos: Vector3 = c.hasta + Vector3(0, 1.65, 0)
	var cam_pos: Vector3 = c.cam.lerp(ojos, mezcla)
	_mirar(cam_pos, mira.lerp(ojos + c.f * 5.0, mezcla))
	j.cam.fov = lerpf(66.0, 80.0, mezcla)

func _tick_fuera():
	var t: float = c.t
	if not c.cartel and t > c.t_cartel:
		c.cartel = true
		Snd.sfx("pick")
	var centro := Vector3(c.bx, c.h * 0.45, c.bz)
	if extras:
		for n in extras.get_children():
			if n is OmniLight3D:
				n.light_energy = suave(0.0, 1.5, t) * 8.0 if t < 1.5 else 14.0 * (1.0 - suave(1.5, 2.6, t))
			else:
				var k := suave(n.get_meta("sale"), n.get_meta("sale") + 0.25, t) * (1.0 - suave(1.5, 1.8, t))
				n.scale = Vector3.ONE * maxf(0.001, k)
				n.rotate_y(0.004)
	if not c.estallo and t > 1.5:
		c.estallo = true
		Snd.sfx("boom")
		Snd.sfx("roar")
		j.sacudida = maxf(j.sacudida, 0.95)
		j.efectos.chispas(centro, 70, Color("ffd080"), 9.0, 0.16, 1.4, 4.0)
		j.efectos.chispas(centro, 40, Color("e8e0ff"), 3.0, 0.1, 2.2, -2.0)
		j.efectos.anillo(c.bx, c.bz, 9.0, Color("ffc070"), 0.8)
	if t < 1.5:
		# primer plano girando mientras la luz lo rompe
		var cerca: float = maxf(3.2, c.r * 2.2 + 2.0)
		_mirar(_hueco(c.bx, c.bz, c.a1 + 0.5 - t * 0.35, cerca - suave(0.0, 1.5, t) * 0.8, 1.0 + t * 0.3, 2.2), centro)
		j.cam.fov = lerpf(72.0, 58.0, suave(0.0, 1.5, t))
	else:
		var u := suave(1.5, c.dur, t)
		_mirar(_hueco(c.bx, c.bz, c.a1 - 0.2 + u * 1.1, c.R * (0.75 + 0.25 * u), 2.0 + u * 2.0, 4.0), Vector3(c.bx, lerpf(centro.y, 0.6, u), c.bz))
		j.cam.fov = lerpf(88.0, 74.0, suave(1.5, 2.4, t))

func _tick_dentro():
	var t: float = c.t
	var e = j.enemigos.get(c.id)
	if e != null:
		c.bx = e.x
		c.bz = e.z
	var tr: float = c.t_rugido
	if not c.cartel and t > c.t_cartel:
		c.cartel = true
		Snd.sfx("gate")
	if not c.rugido and t > tr:
		c.rugido = true
		Snd.sfx("roar")
		Snd.sfx("boom")
		j.sacudida = maxf(j.sacudida, 1.0)
		j.efectos.chispas(Vector3(c.bx, 0.2, c.bz), 60, Color("8a7a60"), 8.0, 0.16, 1.2, 9.0)
		j.efectos.chispas(Vector3(c.bx, c.h * 0.6, c.bz), 40, Color("ff7030"), 5.0, 0.09, 1.6, -1.5)
		j.efectos.anillo(c.bx, c.bz, 8.0, Color("ff5a20"), 0.7)
		j.efectos.anillo(c.bx, c.bz, 4.5, Color("ffc080"), 0.45)
	# el rugido se ve en el cuerpo: hace su ataque mientras brama
	if e != null and t > tr - 0.3 and t < tr + 1.3:
		var atk: String = e.m.K.get("atk", "atk")
		e.m.animar(atk, e.m.duracion(atk) * clampf((t - tr + 0.3) / 1.4, 0.0, 1.0), false, 0.7)
	var cabeza := Vector3(c.bx, c.h * 0.78, c.bz)
	var medio := Vector3(c.bx, c.h * 0.55, c.bz)
	var minimo := maxf(2.4, c.r * 2.0 + 1.0)
	j.cam.fov = 80.0
	if c.corta:
		var k := suave(0.0, 0.45, t) * (1.0 - suave(c.dur - 0.5, c.dur, t))
		if not c.has("p2"):
			c.p2 = _hueco(c.bx, c.bz, c.a0, minimo + 1.6, 1.3, minimo)
		var golpe := suave(tr, tr + 0.2, t) * (1.0 - suave(tr + 0.5, tr + 1.2, t))
		_mirar(c.ojo.lerp(c.p2, k), c.ojo.lerp(medio, minf(1.0, k * 1.5)))
		j.cam.fov = 80.0 - 14.0 * k + 18.0 * golpe
		return
	if not c.has("p1"):
		c.p1 = _hueco(c.bx, c.bz, c.a0 + 0.65, minimo + 0.8, 0.45, minimo)
		c.p2 = _hueco(c.bx, c.bz, c.a0 - 0.1, minimo + 3.0, 1.5, minimo)
		c.p3 = _hueco(c.bx, c.bz, c.a0 - 0.6, c.R, 1.3, minimo)
	if t < 0.4:
		var adelante := Vector3(-sin(j.P.yaw), sin(j.P.pitch), -cos(j.P.yaw))
		_mirar(c.ojo, c.ojo + adelante * 5.0)
	elif t < tr - 0.3:
		# 1: desde el suelo, subiendo de los pies a la cara
		var u := suave(0.4, tr - 0.3, t)
		_mirar(c.p1.lerp(c.p1 + Vector3(0, 0.35, 0), u), Vector3(c.bx, lerpf(0.25, c.h * 0.85, u), c.bz))
		j.cam.fov = 70.0 - 8.0 * u
	elif t < 4.6:
		# 2: de frente, y la cámara se le echa encima al rugir
		var u := suave(tr - 0.3, tr + 0.35, t)
		var cerca: Vector3 = c.p2.lerp(Vector3(c.bx, c.h * 0.6, c.bz), 0.28)
		_mirar(c.p2.lerp(cerca, u), medio.lerp(cabeza, u))
		var golpe := suave(tr, tr + 0.15, t) * (1.0 - suave(tr + 0.35, tr + 1.4, t))
		j.cam.fov = 72.0 + 22.0 * golpe
		j.cam.rotate_object_local(Vector3.FORWARD, 0.07 * golpe)
	else:
		# 3: vuelta lenta de presentación, con su nombre
		var u := suave(4.6, c.dur - 0.3, t)
		var a := atan2(c.p3.x - c.bx, c.p3.z - c.bz) + u * 0.75
		var R := Vector2(c.p3.x - c.bx, c.p3.z - c.bz).length()
		_mirar(_hueco(c.bx, c.bz, a, R - u * 0.8, 1.3 + u * 0.7, minimo), medio)
		j.cam.fov = 66.0
	if t > c.dur - 0.45:   # vuelta a tus ojos bajo el negro
		var adelante := Vector3(-sin(j.P.yaw), sin(j.P.pitch), -cos(j.P.yaw))
		_mirar(c.ojo, c.ojo + adelante * 5.0)
		j.cam.fov = 80.0

func _mirar(pos: Vector3, punto: Vector3):
	var k: float = j.sacudida * j.sacudida * 0.25
	j.cam.position = pos + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * k
	if j.cam.position.distance_to(punto) > 0.05:
		j.cam.look_at(punto)

# fundido a negro de la presentación del jefe
func negro() -> float:
	if not activo():
		return 0.0
	if c.k == "llegada":
		return 1.0 - suave(0.0, 0.7, c.t)
	if c.k == "fuera":   # fogonazo al reventar
		return 0.0
	if c.corta:
		return 0.0
	var t: float = c.t
	var sale := suave(0.0, 0.35, t) if t < 0.4 else 1.0 - suave(0.4, 1.0, t)
	var d: float = c.dur
	var vuelve := suave(d - 0.9, d - 0.45, t) if t < d - 0.45 else 1.0 - suave(d - 0.45, d, t)
	var corte := 1.0 - suave(0.0, 0.25, absf(t - 4.6))   # parpadeo entre el rugido y la presentación
	return maxf(maxf(sale, vuelve), corte)

# fogonazo blanco del rugido y de la muerte
func blanco() -> float:
	if not activo() or c.k == "llegada":
		return 0.0
	var en: float = c.t_rugido if c.k == "dentro" else 1.5
	if c.t < en:
		return 0.0
	return (0.35 if c.k == "dentro" else 0.85) * (1.0 - suave(en, en + 0.6, c.t))

func fin():
	if portal:
		portal.queue_free()
		portal = null
	if figura:
		figura.queue_free()
		figura = null
	if extras:
		extras.queue_free()
		extras = null
	if c.is_empty():
		return
	c = {}
	lento = 0.0
	j.cam.fov = 80
	j.arma_vista.visible = true
	j.cam.position = Vector3(j.P.x, j.P.y + 1.65, j.P.z)
	j.cam.rotation = Vector3(j.P.pitch, j.P.yaw, 0)
