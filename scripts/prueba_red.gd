extends Node
# Dos partidas en el mismo proceso, unidas por la red local
var j
var g

func _ready():
	j = get_parent()
	D.lengua.idioma = "es"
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
	# cartas: confirmar al fundir
	var ceniza0: int = j.P.ash
	j.modo = "play"
	j.botin.carta_arma(j.botin.tirar_arma(false), "Prueba. ")
	j._elegir(2)
	print("fundir pregunta=", j.cartas_titulo.begins_with("¿Fundir"), " sin cobrar=", j.P.ash == ceniza0)
	j._elegir(0)
	print("vuelve=", j.cartas.size() == 3 and not j.cartas_titulo.begins_with("¿"))
	j._elegir(2)
	j._elegir(1)
	print("fundida: cobrada=", j.P.ash > ceniza0, " modo=", j.modo)
	# más enemigos por sala
	for pl in [1, 5, 9]:
		j.planta = pl
		var tot := 0
		for k in 20:
			for ola in j._oleadas_de({"kind": "combat"}):
				tot += ola.size()
		print("planta ", pl, " enemigos por sala=", tot / 20)
	# sombra del cazador
	j.P.cls = 1
	j.P.down = false
	j.P.ab = 0.0
	j._habilidad()
	for i in 20:
		await get_tree().process_frame
	print("sombra=", j.P.sombra > 0, " oscuro=", snappedf(j.hud.sombra_k, 0.1), " manos y=", snappedf(j.manos.position.y, 0.01))
	print("versiones=", ac.es_mas_nueva("v1.2.10", "1.2.9"), ac.es_mas_nueva("v1.0.0", "1.0.0"), ac.es_mas_nueva("v0.9", "1.0.0"))
	await _ataques()
	await _grupo_guardado()
	await _ingles()
	await _horda_nueva()
	print("FIN")

func _ataques():
	j.modo_horda = false
	j.nueva_partida(0, 4242)
	j.cine.fin()
	j.P.inv = 999.0
	var sala := -1
	for i in j.F.rooms.size():
		if j.F.rooms[i].kind == "combat":
			sala = i
			break
	_poner(j, sala, 0.0)
	await _espera(2.5)
	for tipo in ["esqueleto", "verdugo", "penitente"]:
		var k: int = D.ET.map(func(t): return t.k).find(tipo)
		var e = j.enemigos.values()[0]
		e.T = D.ET[k]
		for dist in [2.0, 7.0]:
			e.x = j.P.x + dist
			e.z = j.P.z
			j.ia.caos = 20
			var antes: int = j.zonas.size()
			var hecho: bool = j.ia._ataque_especial(e, {"esp": 0.0}, dist, -PI / 2)
			print("ataque ", tipo, " a ", dist, " m: ", hecho, " avisos=", j.zonas.size() - antes)
	await _espera(3.0)

func _grupo_guardado():
	_aislar(j, "host")
	_aislar(g, "inv")
	for x in [j, g]:
		x.meta.guardar_disco = true
		x.modo = "menu"
	j.coop.red.abrir(18666)
	g.coop.red.unirse("127.0.0.1:18666", j.coop.red.codigo)
	await _espera(0.6)
	j.nueva_partida(2, 909)
	j.cine.fin()
	await _espera(0.6)
	g.hud.clase = 3
	g.hud.descender()
	g.cine.fin()
	await _espera(0.6)
	j.P.ash = 321
	g.P.ash = 123
	j.planta = 1
	j._cargar_planta(4)
	await _espera(1.0)
	g.meta.guardar()
	j.meta.guardar()
	j.coop.salir()
	g.coop.salir()
	for x in [j, g]:
		x.modo = "menu"
	await _espera(0.6)
	var r = j.meta.leer_partida(j.meta.ruta_grupo())
	print("guardada en grupo: planta=", r.planta if r else -1, " ceniza=", r.p.ash if r else -1, " invitada=", g.meta.leer_partida(g.meta.ruta_invitado()) != null)
	j.coop.red.abrir(18666)
	g.coop.red.unirse("127.0.0.1:18666", j.coop.red.codigo)
	await _espera(0.6)
	j.meta.continuar(j.meta.ruta_grupo())
	j.cine.fin()
	await _espera(0.8)
	g.hud.clase = 0
	g.hud.descender()
	g.cine.fin()
	await _espera(0.8)
	print("continuada: planta h/i=", j.planta, "/", g.planta, " ceniza h/i=", j.P.ash, "/", g.P.ash, " clase i=", g.P.cls)
	j.coop.salir()
	g.coop.salir()
	for x in [j, g]:
		for ruta in [x.meta.ruta_grupo(), x.meta.ruta_invitado(), x.meta.partida, x.meta.archivo]:
			DirAccess.remove_absolute(ruta)
		x.meta.guardar_disco = false
	await _espera(0.5)

func _ingles():
	var Roca = load("res://scripts/roca.gd")
	print("roca: caras=", Roca.malla().get_faces().size() / 3, " textura=", Roca.textura() != null)
	D.lengua.idioma = ""
	j.modo = "menu"
	j.hud.pantalla = "titulo"
	await _espera(0.3)
	print("banderas pendientes=", j.hud.nombre_nuevo.pendiente(), " zonas=", j.hud.zonas.size())
	D.lengua.idioma = "en"
	D.lengua._cache.clear()
	for p in ["Planta 3 · Catacumbas", "%d de ceniza · llevas %d" % [20, 45], "Unirse a la partida", "Continuar partida · planta %d" % 4, "¿Fundir %s?" % "Mandoble"]:
		print("en: ", p, " -> ", D.t(p))
	for pantalla in ["titulo", "elegir", "grupo"]:
		j.modo = "menu"
		j.hud.pantalla = pantalla
		await _espera(0.3)
	j.hud.pantalla = "titulo"
	for menu in [j.menu_reliquias, j.menu_logros]:
		menu.call()
		await _espera(0.3)
		j.cerrar_cartas()
	for capa in ["historia", "manual"]:
		j.hud.capa = capa
		await _espera(0.3)
	j.hud.capa = ""
	j.nueva_partida(1, 11)
	j.cine.fin()
	j.P.inv = 999.0
	await _espera(0.3)
	j.ver_panel = true
	await _espera(0.3)
	j.ver_panel = false
	j.ver_mapa = true
	await _espera(0.3)
	j.ver_mapa = false
	j.opciones.menu()
	await _espera(0.3)
	j.opciones.controles()
	await _espera(0.3)
	j.opciones.armeria(0)
	await _espera(0.3)
	j.cerrar_cartas()
	# todos los textos de datos
	for cls in D.CLS:
		for t in [cls.n, cls.d, cls.ab.n, cls.ab.d]:
			D.t(t)
	for k in D.WP:
		D.t(D.WP[k].n)
		D.t(D.WP[k].get("e", ""))
	for k in D.BOONS:
		D.t(D.BOONS[k].n)
		D.t(D.BOONS[k].d)
	for k in D.META:
		D.t(D.META[k][0])
		D.t(D.META[k][1])
	for e in D.ET:
		D.t(e.n)
		D.t(e.get("lore", ""))
	for l in j.meta.LOGROS:
		D.t(l[2])
		D.t(l[3])
	print("dibujados=", D.lengua._cache.size(), " sin traducir=", D.lengua.faltan.size())
	for k in D.lengua.faltan:
		print("FALTA: ", k)
	D.lengua.idioma = "es"

func _horda_nueva():
	j.coop.salir()
	g.coop.salir()
	j.modo_horda = true
	j.modo = "menu"
	j.hud.clase = 0
	j.hud.descender()
	print("cine horda=", j.cine.activo(), " tipo=", j.cine.c.get("k", ""), " nombre=", j.cine.c.get("nombre", ""))
	await _espera(1.5)
	print("cine en marcha=", j.cine.activo(), " portal=", j.cine.portal != null)
	j.cine.fin()
	j.P.inv = 999.0
	var F = j.F
	print("lava=", F.lava.size(), " colinas=", Gen.colinas.size(), " casas=", F.get_meta("casas").size(), " puestos=", F.get_meta("puestos").size(), " arboles=", F.get_meta("arboles").size(), " inicio en lava=", F.lava_at(j.P.x, j.P.z))
	var pz: Vector2 = F.get_meta("plaza")
	var altar = F.rooms[0].cols.filter(func(o): return o.t == "altar")[0]
	var hueco := INF
	var casas: Array = F.get_meta("casas")
	for x in casas.size():
		for y in range(x + 1, casas.size()):
			var a = casas[x]
			var b = casas[y]
			hueco = minf(hueco, Vector2(a.x - b.x, a.z - b.z).length() - load("res://scripts/aldea.gd").radio(a.m) - load("res://scripts/aldea.gd").radio(b.m))
	var cerca: int = F.rooms[0].cols.filter(func(o): return Vector2(o.x - pz.x, o.z - pz.y).length() < 17.0).size()
	print("altar en centro=", Vector2(altar.x, altar.z).distance_to(pz) < 0.1, " inicio a ", snappedf(Vector2(j.P.x, j.P.z).distance_to(pz), 0.1), " m, hueco minimo entre casas=", snappedf(hueco, 0.1), " cosas a <17 m=", cerca)
	var libres := 0
	for rumbo in 24:
		var q := {"x": pz.x, "z": pz.y + 3.0}
		var hasta := Vector2(q.x, q.z) + Vector2.from_angle(rumbo * TAU / 24.0) * 14.0
		if j._libre(hasta.x, hasta.y, 0.42, -1, true):
			libres += 1
	print("rumbos libres desde la plaza=", libres, "/24")
	var c = Gen.colinas[0]
	j.P.x = c.x
	j.P.z = c.z
	await _espera(0.5)
	print("cima: alto=", snappedf(Gen.alto(c.x, c.z), 0.1), " camara y=", snappedf(j.cam.position.y, 0.1))
	for q in ["herrero", "posadera", "buhonero"]:
		j.P.ash = 9999
		j.botin.puesto(q)
		var nombres: Array = j.botin.genero(q).map(func(o): return o.n)
		j.horda.h.w += 1
		print("puesto ", q, " cartas=", j.cartas.size(), " cambia=", nombres != j.botin.genero(q).map(func(o): return o.n))
		j.horda.h.w -= 1
		j.cerrar_cartas()
	for v in F.get_meta("puestos"):
		j.P.x = v.x
		j.P.z = v.z
		print("usar en ", v.q, "=", j.botin.usable().get("t", ""))
	j.P.x = F.start.x
	j.P.z = F.start.z
	j.P.inv = 0.0
	var k: int = F.lava.keys()[0]
	j.P.x = (k % F.W + 0.5) * 3.0
	j.P.z = (k / F.W + 0.5) * 3.0
	var hp: float = j.P.hp
	await _espera(1.0)
	print("lava: daño=", j.P.hp < hp, " ardiendo=", snappedf(j.P.ardiendo, 0.1))
	j.P.x = F.start.x
	j.P.z = F.start.z
	hp = j.P.hp
	await _espera(1.5)
	print("fuera de la lava sigue quemando=", j.P.hp < hp)
	j.P.inv = 999.0
	j.P.hp = j.S.hp
	for tiempo_ in 4:
		j.horda.h.c = tiempo_ + 1
		j.horda.h.ct = 20.0
		j.horda.h.dur = 30.0
		var antes := Vector2(j.P.x, j.P.z)
		await _espera(1.2)
		print("clima ", tiempo_ + 1, " empuja=", snappedf(Vector2(j.P.x, j.P.z).distance_to(antes), 0.1))
	j.horda.h.c = 0
	j.horda.h.ct = 999.0
	j.horda.h.t = 0.1
	await _espera(0.5)
	j.horda.h.plad = 0.1
	await _espera(1.2)
	var e = j.horda.ladron()
	print("ladron sale=", e != null)
	if e != null:
		var d0 := Vector2(e.x - j.P.x, e.z - j.P.z).length()
		await _espera(2.0)
		print("ladron huye: ", snappedf(d0, 0.1), " -> ", snappedf(Vector2(e.x - j.P.x, e.z - j.P.z).length(), 0.1), " vida=", int(e.vida))
		var ceniza: int = j.P.ash
		j._matar(e)
		print("premio=", j.P.ash - ceniza > 100)
	j.horda.h.plad = 0.1
	await _espera(0.6)
	j.horda.h.lad = 0.1
	await _espera(0.6)
	print("ladron escapa=", j.horda.ladron() == null)
