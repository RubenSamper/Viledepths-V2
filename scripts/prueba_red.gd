extends Node
# Dos partidas en el mismo proceso, unidas por la red local
var j
var g

func _ready():
	j = get_parent()
	_correr()

func _espera(s: float):
	await get_tree().create_timer(s).timeout

func _preparar(x):
	x.meta.guardar_disco = false
	x.meta.d.guia = true

func _poner(x, id: int, lado: float):
	var r = x.F.rooms[id]
	x.P.x = r.x + lado
	x.P.z = r.z

func _aislar(x, quien: String):
	x.meta.archivo = "user://prueba_%s.json" % quien
	x.meta.partida = "user://prueba_%s.dat" % quien
	x.meta.carpeta = "user://prueba_jugadores"

# progreso: el anfitrión guarda copia y la devuelve a quien la perdió
func _progreso():
	_aislar(j, "host")
	_aislar(g, "inv")
	j.meta.guardar_disco = true
	g.meta.guardar_disco = true
	DirAccess.remove_absolute("user://prueba_jugadores/invitada.json")
	j.coop.red.abrir(18666)
	g.coop.nombre = "Invitada"
	g.meta.d.bones = 500
	g.meta.d.cf = {2: 4}
	g.meta.d.rev = 40
	g.coop.red.unirse("127.0.0.1:18666#" + j.coop.red.codigo, "")
	await _espera(2.0)
	print("copia en anfitrion=", j.meta.de_jugador("Invitada").get("bones"))
	g.coop.salir()
	g.meta.d.bones = 0
	g.meta.d.cf = {}
	g.meta.d.rev = 1
	await _espera(0.5)
	g.coop.red.unirse("127.0.0.1:18666#" + j.coop.red.codigo, "")
	await _espera(2.0)
	print("progreso recuperado=", g.meta.d.bones, " clase2=", g.meta.d.cf.get(2), " rev=", g.meta.d.rev)
	g.meta.nombre = ""
	g.meta.poner_nombre("Uno")
	g.meta.poner_nombre("Dos")
	var otro = load("res://scripts/meta.gd").new(g)
	otro.archivo = g.meta.archivo
	var leido = otro._leer(g.meta.archivo)
	print("nombre fijo=", g.meta.nombre, " json=", leido.nombre, "/", leido.meta.bones)
	g.coop.salir()
	j.coop.salir()
	for x in [j, g]:
		x.meta.guardar_disco = false
	for f in ["user://prueba_host.json", "user://prueba_inv.json", "user://prueba_jugadores/invitada.json"]:
		DirAccess.remove_absolute(f)
	await _espera(0.5)

func _correr():
	await _espera(0.5)
	g = load("res://scripts/juego.gd").new()
	get_tree().root.add_child(g)
	await _espera(0.5)
	_preparar(j)
	_preparar(g)
	await _progreso()
	print("abrir=", j.coop.red.abrir(18666))
	g.coop.nombre = "Invitada"
	print("unirse=", g.coop.red.unirse("127.0.0.1:18666", j.coop.red.codigo))
	await _espera(0.6)
	print("conectado=", g.coop.activo(), " pares=", j.coop.red.pares.size(), " mundo=", g.coop.mundo() != null)
	j.nueva_partida(0, 4242)
	j.cine.fin()
	j.P.inv = 999.0
	await _espera(0.6)
	g.hud.clase = 1
	g.hud.descender()
	g.cine.fin()
	g.P.inv = 999.0
	await _espera(0.8)
	print("planta h/i=", j.planta, "/", g.planta, " aliados=", j.coop.aliados.size(), "/", g.coop.aliados.size(), " grupo=", j.companeros.size())
	var sala := -1
	for i in j.F.rooms.size():
		if j.F.rooms[i].kind == "combat" and j.F.rooms[i].doors.size() > 1:
			sala = i
			break
	_poner(j, sala, -0.8)
	await _espera(0.6)
	var salidas: int = j.coop.cerradas.size()
	var bloquea := false
	if salidas:
		var d = j.F.doors[j.coop.cerradas.keys()[0]]
		bloquea = not j._libre(d.x, d.z, 0.42, -1, true)
	print("esperando: activas=", j.activas.size(), " salidas cerradas h/i=", salidas, "/", g.coop.cerradas.size(), " de ", j.F.rooms[sala].doors.size(), " bloquea=", bloquea)
	_poner(g, sala, 0.8)
	g.P.inv = 999.0
	await _espera(1.8)
	print("puertas sueltas tras activar=", j.coop.cerradas.size(), "/", g.coop.cerradas.size())
	print("activas h=", j.activas.keys(), " i=", g.activas.keys(), " enemigos=", j.enemigos.size(), "/", g.enemigos.size(), " escala=", j.escala)
	var e = g.enemigos.values()[0]
	var id: int = e.id
	var xp: float = g.P.xp
	g._golpear(e, 99999.0, g.P.w[0], 1.0, true)
	await _espera(0.8)
	print("muerto h=", not j.enemigos.has(id), " i=", not g.enemigos.has(id), " xp invitada ", xp, "->", g.P.xp)
	g.P.inv = 0.0
	g._herir(1e6, null, true)
	await _espera(0.6)
	print("caida=", g.P.down, " vista por anfitrion=", j.coop.aliados.values()[0].caido, " vidas=", j.vidas)
	var al = j.coop.aliados.values()[0]
	await _espera(1.8)
	var cam_g: Vector3 = g.cam.position
	print("marca=", al.marca.visible, " queda=", snappedf(al.queda, 0.1), " camara sigue=", g.coop.espectado() != null, " mirando=", g.mirando, " brazos=", g.arma_vista.visible, " distancia=", snappedf(Vector2(cam_g.x - g.P.x, cam_g.z - g.P.z).length(), 0.1))
	j.P.x = al.x
	j.P.z = al.z
	var tecla := InputEventKey.new()
	tecla.physical_keycode = j.TECLAS.use
	tecla.keycode = j.TECLAS.use
	tecla.pressed = true
	Input.parse_input_event(tecla)
	await _espera(1.0)
	var antes: float = al.queda
	print("carga vista por el caido=", g.coop.me_levantan(), " cuenta=", snappedf(al.queda, 0.1))
	await _espera(0.4)
	print("pausada=", absf(al.queda - antes) < 0.1)
	await _espera(1.2)
	tecla = tecla.duplicate()
	tecla.pressed = false
	Input.parse_input_event(tecla)
	await _espera(0.3)
	print("camara vuelve=", not g.mirando, " brazos=", g.arma_vista.visible)
	print("levantada=", not g.P.down)
	g.P.inv = 999.0
	j._proyectil("foe", Vector3(j.P.x, 1.5, j.P.z + 6), Vector3(0, 0, -1), 1.0, {"de": j.enemigos.values()[0], "k": "orbe"})
	j._zona(j.P.x, j.P.z, 1.0, 1.0, 1.0, null)
	await _espera(0.3)
	print("proys i=", g.proys.size(), " zonas i=", g.zonas.size())
	for k in 14:
		for q in j.enemigos.values():
			j._golpe_directo(q, 1e6, 0, 0, true)
		await _espera(0.35)
		if j.limpias.has(sala):
			break
	await _espera(0.6)
	print("limpia h=", j.limpias.has(sala), " i=", g.limpias.has(sala), " activas i=", g.activas.keys(), " enemigos i=", g.enemigos.size(), " nivel i=", g.P.lv)
	for x in [j, g]:
		if x.modo == "cartas":
			x.cerrar_cartas()
	var salida = j.F.rooms[j.F.exit]
	var premio: Array = salida.cols.filter(func(c): return c.t == "premio")
	j.botin.cofre_premio(j.F.exit)
	await _espera(1.1)
	var cf = j.botin.cofres.filter(func(c): return c.id == j.F.exit)
	print("altar salida=", premio.size(), " cofre en altar=", not cf.is_empty() and Vector2(cf[0].x - premio[0].x, cf[0].z - premio[0].z).length() < 0.01, " lejos del pozo=", snappedf(Vector2(cf[0].x - salida.x, cf[0].z - salida.z).length(), 0.1))
	j._abrir_pozo(j.F.rooms[j.F.exit])
	g._abrir_pozo(g.F.rooms[g.F.exit]) if g.pozo == null else null
	_poner(g, 0, 0.0)
	j.coop.listo_planta = j.planta
	await _espera(0.5)
	print("boton X en invitada=", g.coop.piden_bajar(), " en quien pide=", j.coop.piden_bajar())
	var equis := InputEventKey.new()
	equis.physical_keycode = KEY_X
	equis.keycode = KEY_X
	equis.pressed = true
	Input.parse_input_event(equis)
	await _espera(0.5)
	print("a medias: planta=", j.planta, " carga=", g.coop.aceptar_t > 0.2)
	await _espera(1.0)
	equis = equis.duplicate()
	equis.pressed = false
	Input.parse_input_event(equis)
	await _espera(0.8)
	print("bajada planta h/i=", j.planta, "/", g.planta)
	j.coop.red.cerrar()
	await _espera(1.0)
	print("invitada sola=", not g.coop.red.on, " aviso=", g.aviso)
	for x in [j, g]:
		x.modo = "menu"
		x.hud.pantalla = "grupo"
	await _espera(0.3)
	j.hud.grupo.unirse = true
	await _espera(0.3)
	j.coop.red.abrir(18666)
	await _espera(0.3)
	j.coop.salir()
	j.modo_horda = true
	j.coop.red.abrir(18666)
	g.coop.red.unirse("127.0.0.1:18666", j.coop.red.codigo)
	await _espera(0.6)
	j.nueva_partida(2, 77)
	j.cine.fin()
	j.P.inv = 999.0
	await _espera(0.6)
	g.hud.clase = 4
	g.hud.descender()
	g.cine.fin()
	g.P.inv = 999.0
	await _espera(0.6)
	j.horda.h.t = 0.2
	await _espera(2.5)
	print("horda oleada h/i=", j.horda.h.w, "/", g.horda.h.w, " estado=", g.horda.h.s, " enemigos=", j.enemigos.size(), "/", g.enemigos.size())
	var tn = load("res://scripts/tunel.gd").new()
	j.add_child(tn)
	var f := FileAccess.open(tn.REGISTRO, FileAccess.WRITE)
	f.store_string('{"message":"|  https://abc-def-1.trycloudflare.com  |"} Registered tunnel connection')
	f.close()
	tn.estado = "abriendo"
	await _espera(7.0)
	print("enlace leido=", tn.url, " estado=", tn.estado)
	j.coop.tunel = tn
	j.coop.red.abrir(18666)
	j.modo = "menu"
	j.hud.pantalla = "grupo"
	await _espera(0.5)
	j.coop.salir()
	print("enlace cerrado=", tn.estado == "")
	var ac = load("res://scripts/actualizador.gd")
	var P = j.P
	P.down = false
	P.altCd = 0.0
	P.cd = 0.0
	P.swap = 0.0
	P.st = 100.0
	P.carga = null
	P.cargaH = false
	P.gancho = null
	var wa = {"b": "ancla", "r": 0}
	for i in 3:
		j.armas.cargando(0.6, wa, D.WP["ancla"], true)
	print("ancla cargando: brazo atras=", P.atk != null and P.atk.has("anc"), " aro=", j.armas.marca_ancla.visible)
	j.armas.cargando(0.02, wa, D.WP["ancla"], false)
	var an = j.armas.ancla
	print("ancla lanzada: modelo=", an.m.mesh.get_aabb().size, " escala=", snappedf(an.m.scale.x, 0.01), " alcance=", an.rng)
	j.armas._soltar_ancla()
	print("versiones=", ac.es_mas_nueva("v1.2.10", "1.2.9"), ac.es_mas_nueva("v1.0.0", "1.0.0"), ac.es_mas_nueva("v0.9", "1.0.0"))
	print("FIN")
