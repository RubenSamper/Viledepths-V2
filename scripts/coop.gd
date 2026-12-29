extends RefCounted
# Partida en grupo (netSend, applyWorld, onEv, tickAllies y las caídas de caida.js).
# El anfitrión mueve enemigos, salas y oleadas; cada máquina lleva su personaje, su botín
# y comprueba ella misma si un ataque enemigo la alcanza.
const Red = preload("res://scripts/red.gd")
const Aspecto = preload("res://scripts/aspecto.gd")
const CAIDO_T := 15.0
const LEVANTAR_T := 2.0
const BAJAR_T := 1.5
const CENIZA_LEVANTADO := 0.15
const CENIZA_TARDE := 0.2

var j
var red
var nombre := ""
var aliados := {}      # id -> {m, etiqueta, x, y, z, yaw, ...}
var envio := 0.0
var borrados := {}     # enemigos que ya han muerto aquí: no se vuelven a crear
var wn := 0            # caídas de todo el grupo
var t_todos := 0.0
var levanta_t := 0.0
var levanta_id := ""
var bajar_t := 0.0
var aceptar_t := 0.0   # manteniendo X para aceptar el paso de planta
const ACEPTAR_T := 1.0
var listo_planta := -1
var caido_desde := 0.0
var alarma := 0.0     # borde rojo cuando cae un compañero
var sigue := ""       # caído: compañero al que sigue la cámara
var marca_mia: Node3D
var cerradas := {}    # índices de F.doors cerrados mientras se espera al grupo
var pisadas := {}     # salas sin combate pendiente por las que ya ha pasado alguien
var _nivel_puertas = null
var fuera := false     # nadie llegó a tiempo

func _init(juego):
	j = juego
	red = Red.new()
	nombre = j.meta.nombre
	if nombre == "":
		nombre = OS.get_environment("USER").capitalize()

func activo() -> bool:
	return red.on and red.listo

func invitado() -> bool:
	return red.on and not red.anfitrion

func en_partida() -> bool:
	return activo() and not j.P.is_empty() and not j.en_menu() and j.modo != "fin" and j.modo != "intro"

func jugadores() -> int:
	if not activo():
		return 1
	return 1 + red.pares.values().filter(func(p): return p.has("p")).size()

# enlace por internet para la sala (túnel de Cloudflare)
var tunel: Node

func crear_enlace():
	if tunel == null:
		tunel = load("res://scripts/tunel.gd").new()
		j.add_child(tunel)
	tunel.abrir(red.PUERTO)

func salir():
	progreso_enviado = -1
	if tunel:
		tunel.cerrar()
	red.cerrar()
	_quitar_aliados()

func empezar():
	borrados.clear()
	listo_planta = -1
	fuera = false
	wn = 0

func _quitar_aliados():
	for a in aliados.values():
		_soltar(a)
	aliados.clear()

# el estado del anfitrión, si ya está jugando
func mundo():
	var h = red.pares.get("host")
	if h == null or not (h.get("w") is Dictionary):
		return null
	return h.w

# ---------- cada fotograma
func tick(dt: float):
	if not red.on:
		if not aliados.is_empty():
			_quitar_aliados()
		return
	var antes: bool = red.on
	red.tick(dt)
	if antes and not red.on:
		_quitar_aliados()
		if en_partida() or not j.P.is_empty():
			j.msg(red.error + ". Sigues en solitario")
		return
	var sucesos: Array = red.sucesos
	red.sucesos = []
	sucesos = _sincronizar(sucesos)
	if not en_partida():
		envio -= dt
		if envio <= 0 and activo():
			envio = 0.5
			red.enviar({"n": nombre.left(16)})
		return
	for s in sucesos:
		_suceso(s[0], s[1], s.slice(2))
	if j.nivel != _nivel_puertas:   # planta nueva
		_nivel_puertas = j.nivel
		cerradas.clear()
		pisadas.clear()
	if invitado():
		_aplicar_mundo()
		if not red.on:
			return
	else:
		_tick_puertas()
	_tick_aliados(dt)
	_tick_grupo(dt)
	envio -= dt
	if envio <= 0:
		envio = 0.066
		red.enviar(_estado())

func _r(v: float) -> float:
	return snappedf(v, 0.01)

func _estado() -> Dictionary:
	var P = j.P
	var st := {
		"n": nombre.left(16), "cls": P.cls, "lk": Aspecto.de(j.meta, P.cls), "p": [_r(P.x), _r(P.y), _r(P.z), _r(P.yaw), _r(P.pitch)],
		"an": P.an, "bl": 1 if P.block > 0 else 0, "dn": (2 if fuera else 1) if P.down else 0, "sm": 1 if P.sombra > 0 else 0,
		"v": [_r(P.vx), _r(P.vz)], "fl": j.planta, "hp": _r(P.hp / maxf(1.0, j.S.hp)), "lv": P.lv, "cu": P.cur,
		"wp": P.w.map(func(w): return {"b": w.b, "r": w.r, "lvl": w.lvl, "a": w.a}), "eq": P.eq, "bo": P.boons,
		"rdy": listo_planta, "lf": levanta_id, "lt": _tiempo_levantar(), "lp": _r(levanta_t / _tiempo_levantar()), "mhp": j.S.hp,
	}
	if red.anfitrion:
		var H = j.horda.h
		st.w = {
			"r": j.semilla, "f": j.planta, "d": j.dif, "l": j.vidas, "wn": wn,
			"c": j.limpias.keys(), "a": j.activas.keys(), "esc": j.escala, "pc": cerradas.keys(),
			"hz": 0 if H == null else [H.w, H.s, _r(H.t), H.left, 1 if H.boss else 0, H.c, _r(H.ct), _r(H.dur), _r(H.cd), _r(H.lad)],
			"e": _ladron_primero(j.enemigos.values()).slice(0, 60).map(func(e):
				return [e.id, D.ET.find(e.T), _r(e.x), _r(e.z), _r(e.yaw), _r(e.hp), _r(e.vida), e.st, e.elite, e.lv,
					(1 if e.burn > 0 else 0) | (2 if e.slow > 0 else 0), e.room]),
		}
	return st

# ---------- invitado: copiar el mundo del anfitrión
func unirse_al_mundo() -> bool:
	var w = mundo()
	if w == null:
		return false
	j.dif = int(w.d)
	j.modo_horda = w.hz is Array
	wn = int(w.wn)
	return true

func _aplicar_mundo():
	var w = mundo()
	if w == null:
		if red.listo and not red.pares.has("host"):
			salir()
			j.msg("El anfitrión se ha ido. Sigues en solitario")
		return
	j.dif = int(w.d)
	var f := int(w.f)
	var semilla := int(w.r)
	var horda: bool = w.hz is Array
	if semilla != j.semilla or horda != (j.horda.h != null) or (not horda and f != j.planta):
		var nueva: bool = semilla != j.semilla
		j.semilla = semilla
		if horda and j.horda.h == null:
			j.horda.empezar(int(w.hz[0]))
		elif not horda:
			j.horda.h = null
		borrados.clear()
		listo_planta = -1
		if nueva:
			j.P.abiertos = {}
		j._cargar_planta(f)
		if j.P.down and fuera:
			_volver(CENIZA_TARDE, false)
	if horda:
		j.planta = f
		j.horda.sincronizar(w.hz)
	if w.get("esc") is Dictionary:
		j.escala = w.esc
	j.vidas = int(w.l)
	var activas := {}
	for id in w.a:
		activas[int(id)] = true
	for id in w.c:
		var s := int(id)
		if j.limpias.has(s) or s >= j.F.rooms.size():
			continue
		j.limpias[s] = true
		j.activas.erase(s)
		j.nivel.cerrar_sala(s, false)
		Snd.sfx("gate")
		j.botin.cofre_premio(s)
		if s == j.F.exit:
			j._abrir_pozo(j.F.rooms[s])
		else:
			j.msg("Sala purgada")
	for s in activas:
		if not j.activas.has(s) and s < j.F.rooms.size():
			j.activas[s] = true
			j.nivel.cerrar_sala(s, true)
			Snd.sfx("gate")
	for s in j.activas.keys():
		if not activas.has(s):
			j.activas.erase(s)
			j.nivel.cerrar_sala(s, false)
	var pc := {}
	for k in w.get("pc", []):
		if int(k) < j.F.doors.size():
			pc[int(k)] = true
	_poner_puertas(pc)
	_aplicar_enemigos(w.e)
	if int(w.wn) != wn:
		wn = int(w.wn)
		al_caer_todos()

func _aplicar_enemigos(lista: Array):
	var vistos := {}
	for q in lista:
		var id := int(q[0])
		if borrados.has(id):
			continue
		vistos[id] = true
		var e = j.enemigos.get(id)
		if e == null:
			e = j._crear_copia(id, int(q[1]), q[2], q[3], int(q[8]), int(q[11]), int(q[9]))
			e.yaw = q[4]
		j.ia.d_(e).hacia = Vector3(q[2], q[4], q[3])
		e.vida = q[6]
		e.hp = q[5]
		e.burn = 1.0 if int(q[10]) & 1 else 0.0
		e.slow = 1.0 if int(q[10]) & 2 else 0.0
		e.room = int(q[11])
		var s := int(q[7])
		if s != e.st:
			j._estado_copia(e, s)
	for id in j.enemigos.keys():
		if not vistos.has(id):
			j.enemigos[id].m.queue_free()
			j.enemigos.erase(id)

# invitado: mover las copias y comprobar si sus golpes cuerpo a cuerpo me alcanzan
func tick_copias(dt: float):
	var P = j.P
	var k := 1.0 - exp(-dt * 13)
	for e in j.enemigos.values():
		var D_ = j.ia.d_(e)
		if D_.has("hacia"):
			e.x = lerpf(e.x, D_.hacia.x, k)
			e.z = lerpf(e.z, D_.hacia.z, k)
			e.yaw = lerp_angle(e.yaw, D_.hacia.y, k)
		e.st_t += dt
		e.flash = maxf(0.0, e.flash - dt)
		if e.done or P.sombra > 0 or P.down:
			continue
		var d := Vector2(P.x - e.x, P.z - e.z).length()
		if e.st == j.WIND and e.T.ai == "melee" and e.st_t >= e.T.wind:
			e.done = true
			Snd.sfx("swing", d)
			if d < e.T.rng * maxf(1.0, e.sc) + 0.55 and P.y < 1.9 and absf(angle_difference(e.yaw, atan2(P.x - e.x, P.z - e.z))) < e.T.get("arc", 1.2):
				j._herir(j._dano_enemigo(e), e)
		elif e.st == j.RUSH and e.T.ai != "pounce" and d < e.r() + 0.75 and P.y < 1.5:
			e.done = true
			j._herir(j._dano_enemigo(e) * 0.9, e)

# ---------- progreso: cada invitado sube el suyo y el anfitrión le guarda una copia
var progreso_enviado := -1

func _sincronizar(sucesos: Array) -> Array:
	var resto := []
	for s in sucesos:
		match str(s[1]):
			"pg":
				if red.anfitrion and s.size() > 3 and s[3] is Dictionary and str(s[2]) != "":
					_copia_de(str(s[0]), str(s[2]).left(16), s[3])
			"pr":
				if invitado() and str(s[0]) == "host" and s.size() > 4 and str(s[2]) == red.yo and str(s[3]) == nombre.left(16) and s[4] is Dictionary:
					if j.meta.recibir(s[4]):
						progreso_enviado = int(j.meta.d.get("rev", 0))
						j.msg("Progreso recuperado de la copia del anfitrión")
			_:
				resto.append(s)
	if not activo():
		progreso_enviado = -1
	elif invitado() and int(j.meta.d.get("rev", 0)) != progreso_enviado:
		progreso_enviado = int(j.meta.d.get("rev", 0))
		red.emitir("pg", [nombre.left(16), j.meta.d])
	return resto

func _copia_de(de: String, n: String, datos: Dictionary):
	if JSON.stringify(datos).length() > 20000:
		return
	var guardado: Dictionary = j.meta.de_jugador(n)
	if int(guardado.get("rev", 0)) > int(datos.get("rev", 0)):
		red.emitir("pr", [de, n, guardado])
	else:
		j.meta.guardar_de_jugador(n, datos)

# ---------- sucesos
func _suceso(de: String, tipo: String, a: Array):
	var P = j.P
	var p = red.pares.get(de, {})
	var misma: bool = int(p.get("fl", -1)) == j.planta
	match tipo:
		"ul":
			if misma and j.modo != "menu" and not a.is_empty():
				j.ultis.remoto(de, a)
		"h":
			if red.anfitrion and misma:
				j.golpe_remoto(int(a[0]), a[1], a[2], a[3], int(a[4]))
		"d":
			if invitado():
				var id := int(a[0])
				borrados[id] = true
				var e = j.enemigos.get(id)
				if e != null:
					j._matar_local(e)
		"z":
			if invitado() and misma:
				var e = j.enemigos.get(int(a[5]))
				if int(a[5]) < 0 or e != null:
					j._zona(a[0], a[1], a[2], a[3], a[4], e)
		"on":
			if invitado() and misma:
				j.ondas.append({"x": a[0], "z": a[1], "r": 0.0, "max": a[2], "v": a[3], "dmg": a[4], "dado": false, "de": null})
				j.efectos.anillo(a[0], a[1], a[2], Color("ff3a2a"), a[2] / a[3])
				Snd.sfx("boom")
		"fp":
			if invitado() and misma:
				var e = j.enemigos.get(int(a[8]))
				j._proyectil("foe", Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), a[6], {"de": e, "k": a[7], "color": Color(a[9])})
		"pj":
			if misma:
				j._proyectil("aliado", Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), 0.0, {"k": a[6], "color": Color(a[7]), "pr": a[8]})
		"hl":
			if misma and str(a[0]) == red.yo and not P.down:
				P.hp = minf(j.S.hp, P.hp + j.S.hp * clampf(a[1], 0.0, 0.2))
				Snd.sfx("heal")
		"up":
			if misma and str(a[0]) == red.yo and P.down and not fuera:
				_volver(CENIZA_LEVANTADO, true)
		"baja":
			if red.anfitrion and int(a[0]) == j.planta:
				_bajar()

func curar_aliados(x: float, z: float, radio: float, frac: float):
	for id in aliados:
		var a = aliados[id]
		if not a.caido and Vector2(a.x - x, a.z - z).length() < radio:
			red.emitir("hl", [id, frac])

# ---------- objetivos de los enemigos (solo anfitrión)
func objetivos() -> Array:
	var P = j.P
	var l := [{"x": P.x, "y": P.y, "z": P.z, "vx": P.vx, "vz": P.vz, "down": P.down, "sombra": P.sombra, "yo": true}]
	for q in red.pares.values():
		if not q.has("p") or (j.horda.h == null and int(q.get("fl", -1)) != j.planta):
			continue
		l.append({"x": q.p[0], "y": q.p[1], "z": q.p[2], "vx": q.v[0], "vz": q.v[1], "down": int(q.dn) > 0, "sombra": 1.0 if int(q.sm) else 0.0, "yo": false})
	return l

# todos dentro de la sala antes de cerrarla
func todos_dentro(id: int) -> bool:
	var vivos := objetivos().filter(func(o): return not o.down)
	return not vivos.is_empty() and vivos.all(func(o): return j._dentro(o.x, o.z, id, 1.6))

func _tiempo_levantar() -> float:
	return LEVANTAR_T * (1 - 0.15 * j.meta.up("vela"))

# quién me está levantando: {nombre, p (0..1), t (segundos)} o vacío
func me_levantan() -> Dictionary:
	for q in red.pares.values():
		if str(q.get("lf", "")) == red.yo:
			return {"nombre": str(q.get("n", "Alguien")), "p": float(q.get("lp", 0.0)), "t": float(q.get("lt", LEVANTAR_T))}
	return {}

# ---------- caído: mirar a los compañeros (spectate)
func _en_pie() -> Array:
	return aliados.keys().filter(func(id): return not aliados[id].caido)

func espectado():
	if not activo() or j.P.is_empty() or not j.P.down or caido_desde <= 1.8:
		return null
	var l := _en_pie()
	if l.is_empty():
		return null
	if not sigue in l:
		sigue = l[0]
	return aliados[sigue]

func cambiar_de_jugador(paso: int):
	var l := _en_pie()
	if l.size() > 1:
		sigue = l[posmod(l.find(sigue) + paso, l.size())]

# ---------- salidas cerradas mientras falta gente
func _por_limpiar(id: int) -> bool:
	return j.F.rooms[id].kind in ["combat", "elite", "exit", "boss"] and not j.limpias.has(id)

# si alguien está en una sala sin limpiar y faltan otros, se cierran las salidas hacia delante;
# queda abierto el camino por el que vienen los demás
func _tick_puertas():
	var nuevas := {}
	if jugadores() > 1 and j.horda.h == null:
		var esperando := {}
		for o in objetivos():
			var s: int = j._sala_de(o.x, o.z)
			if s < 0 or o.down:
				continue
			if not _por_limpiar(s):
				pisadas[s] = true
			elif not j.activas.has(s):
				esperando[s] = true
		for k in j.F.doors.size():
			var d = j.F.doors[k]
			if esperando.has(d.room) and d.to != 0 and not j.limpias.has(d.to) and not pisadas.has(d.to):
				nuevas[k] = true
	_poner_puertas(nuevas)

func _poner_puertas(nuevas: Dictionary):
	var aviso := false
	for k in nuevas:
		if not cerradas.has(k):
			j.nivel.cerrar_puerta(k, true)
			aviso = aviso or j._sala_de(j.P.x, j.P.z) == j.F.doors[k].room
	for k in cerradas:
		if not nuevas.has(k) and not j.activas.has(j.F.doors[k].room):
			j.nivel.cerrar_puerta(k, false)
	cerradas = nuevas
	if aviso:
		Snd.sfx("gate")
		j.msg("La salida se cierra hasta que estéis todos")

# una reja cerrada no deja pasar (salvo para salir de debajo)
func puerta_libre(x: float, z: float) -> bool:
	for k in cerradas:
		var d = j.F.doors[k]
		if _bajo_reja(d, x, z) and not _bajo_reja(d, j.P.x, j.P.z):
			return false
	return true

func _bajo_reja(d, x: float, z: float) -> bool:
	return absf((x - d.x) * d.dx + (z - d.z) * d.dy) < 0.55 and absf((x - d.x) * d.dy - (z - d.z) * d.dx) < 1.6

# ---------- reglas de grupo
func _tick_grupo(dt: float):
	var P = j.P
	var jugando: bool = j.modo == "play"
	var usando: bool = jugando and Input.is_physical_key_pressed(j.TECLAS.use)
	# levantar a un caído
	var cerca := caido_cerca()
	if usando and cerca != "" and not P.down:
		levanta_id = cerca
		levanta_t += dt
		if levanta_t >= _tiempo_levantar():
			levanta_t = 0.0
			levanta_id = ""
			aliados[cerca].levantado = j.tiempo + 3.0
			red.emitir("up", [cerca])
			Snd.sfx("altar")
			j.msg("Levantas a " + aliados[cerca].nombre)
	else:
		levanta_t = 0.0
		levanta_id = ""
	# listo para bajar (mantener Usar junto al pozo)
	if usando and junto_al_pozo() and not P.down:
		if bajar_t >= 0:
			bajar_t += dt
			if bajar_t >= BAJAR_T:
				bajar_t = -1.0
				listo_planta = -1 if listo_planta == j.planta else j.planta
				Snd.sfx("portal" if listo_planta == j.planta else "no")
				if not aliados.is_empty():
					j.msg("Estás listo. Esperando al resto" if listo_planta == j.planta else "Ya no estás listo")
	else:
		bajar_t = 0.0
	# un compañero ya quiere bajar: se acepta desde cualquier sitio manteniendo X
	var x: bool = Input.is_physical_key_pressed(KEY_X) or Input.get_connected_joypads().any(func(d): return Input.is_joy_button_pressed(d, JOY_BUTTON_X))
	if jugando and x and not piden_bajar().is_empty():
		aceptar_t += dt
		if aceptar_t >= ACEPTAR_T:
			aceptar_t = 0.0
			listo_planta = j.planta
			Snd.sfx("portal")
			j.msg("Aceptas el traspaso de planta")
	else:
		aceptar_t = 0.0
	if P.down:
		caido_desde += dt
		var alguien: bool = aliados.values().any(func(a): return not a.caido)
		var levantando: bool = red.pares.values().any(func(q): return str(q.get("lf", "")) == red.yo)
		if levantando:
			caido_desde -= dt
		if not fuera and alguien and caido_desde > CAIDO_T:
			fuera = true
			j.msg("Nadie llegó a tiempo. " + ("Vuelves al acabar la oleada" if j.horda.h != null else "Vuelves en la siguiente planta"))
		if j.horda.h != null and j.horda.h.s != 1 and alguien and caido_desde > 1.0:
			_volver(CENIZA_TARDE if fuera else CENIZA_LEVANTADO, true)
	if not red.anfitrion:
		return
	# todos caídos: se gasta un cirio
	var todos: bool = P.down and aliados.values().all(func(a): return a.caido)
	if todos:
		t_todos += dt
		if t_todos > 2.6:
			t_todos = 0.0
			j.vidas -= 1
			wn += 1
			al_caer_todos()
	else:
		t_todos = 0.0
	if j.pozo and s_listos().falta.is_empty():
		_bajar()

func _bajar():
	if j.pozo == null:
		return
	listo_planta = -1
	Snd.sfx("portal")
	j._cargar_planta(j.planta + 1)
	if j.P.down:
		_volver(CENIZA_TARDE, false)

# compañeros que esperan a que yo acepte (vacío si no hay nada que aceptar)
func piden_bajar() -> Array:
	var quienes := []
	if j.pozo == null or j.P.down or listo_planta == j.planta:
		return quienes
	for id in aliados:
		if int(red.pares.get(id, {}).get("rdy", -1)) == j.planta:
			quienes.append(aliados[id].nombre)
	return quienes

# quién falta por pasar
func s_listos() -> Dictionary:
	var falta := []
	var n := 1
	if not (listo_planta == j.planta or j.P.down):
		falta.append("tú")
	for id in aliados:
		n += 1
		var q = red.pares.get(id, {})
		if not (aliados[id].caido or int(q.get("rdy", -1)) == j.planta):
			falta.append(aliados[id].nombre)
	return {"n": n, "falta": falta}

func junto_al_pozo() -> bool:
	return j.pozo != null and Vector2(j.pozo.position.x - j.P.x, j.pozo.position.z - j.P.z).length() < 2.6

func caido_cerca() -> String:
	for id in aliados:
		var a = aliados[id]
		if a.caido and not a.fuera and a.levantado < j.tiempo and Vector2(j.P.x - a.x, j.P.z - a.z).length() < 2.4:
			return id
	return ""

func al_caer_todos():
	var P = j.P
	for e in j.enemigos.values():
		e.m.queue_free()
	j.enemigos.clear()
	for p in j.proys:
		p.m.queue_free()
	j.proys.clear()
	for id in j.activas:
		j.nivel.cerrar_sala(id, false)
	j.activas.clear()
	j.oleadas.clear()
	j.armas.limpiar()
	if j.vidas <= 0:
		j.huesos_ganados = j.meta.fin_derrota()
		j.modo = "fin"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if red.anfitrion and j.horda.h != null and j.horda.h.s != 3:
		j.horda.h.s = 0
		j.horda.h.t = 14.0
	for k in ["spinS", "leap", "chg", "mcar", "tor", "roca", "gancho", "carga", "atk"]:
		P[k] = null
	P.down = false
	fuera = false
	P.hp = j.S.hp
	P.st = j.S.st
	P.mp = j.S.mp
	P.flasks = maxi(P.flasks, 2)
	j._a_la_entrada()
	P.inv = 2.0
	Snd.sfx("altar")
	j.msg("Te queda un cirio" if j.vidas == 1 else "Te quedan %d cirios" % j.vidas)

func al_derribar():
	caido_desde = 0.0
	fuera = false

func _volver(parte: float, aqui: bool):
	var P = j.P
	var pierde := roundi(P.ash * parte)
	P.ash -= pierde
	P.down = false
	fuera = false
	P.hp = roundf(j.S.hp * (0.4 if aqui else 0.6))
	P.st = j.S.st
	P.mp = maxf(P.mp, j.S.mp * 0.5)
	P.inv = 2.5
	Snd.sfx("altar")
	j.msg(("Te han levantado. " if aqui else "Vuelves a la vigilia. ") + ("Pierdes %d de ceniza" % pierde if pierde else ""))

# ---------- compañeros en pantalla
# animación de ataque según el arma (ATKC de gfx.js)
const ATAQUE := {
	"espada": "slice", "lanza": "stab", "mandoble": "big", "maza": "chop", "martillo": "big", "arco": "shoot",
	"ballesta": "shoot", "dagas": "dual", "hoz": "slice", "cuchillos": "throw", "fuego": "cast", "hielo": "cast",
	"rayo": "cast", "luz": "raise", "baculo": "cast", "hachas": "dual", "hachon": "big", "alfanje": "slice",
	"garrote": "big", "arrojadiza": "throw", "guadana": "big", "grimorio": "cast", "calaveras": "cast",
	"drenar": "cast", "hueso": "cast", "colonia": "cast", "estandarte": "stab", "ancla": "big", "disco": "throw",
	"vacio": "cast", "geoda": "throw", "jabalinas": "throw"}

func _crear_aliado(q: Dictionary) -> Dictionary:
	var cls := int(q.cls)
	var arma: String = q.wp[int(q.cu)].b
	var piel: Dictionary = Modelos.mon_datos().SKINS["aliado%d" % cls].duplicate()
	piel.erase("R")
	piel.erase("L")
	if Modelos.mx_datos().has("w_" + arma):
		piel.R = "w_" + arma
	if D.WP[arma].get("sh", 0) and Modelos.mx_datos().has("w_escudo"):
		piel.L = "w_escudo"
	piel.tinte = [cls] + q.lk.map(func(v): return int(v))
	var m := Modelo.new()
	m.montar_esqueleto(piel)
	j.add_child(m)
	var t := Label3D.new()
	t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t.no_depth_test = true
	t.fixed_size = true
	t.pixel_size = 0.0011
	t.font = j.hud.titulo
	t.font_size = 30
	t.outline_size = 8
	t.modulate = Color(D.CLS[cls].col)
	j.add_child(t)
	return {"m": m, "etiqueta": t, "clave": [cls, arma, q.lk], "cls": cls, "x": q.p[0], "y": q.p[1], "z": q.p[2], "yaw": q.p[3], "an": q.an, "golpe": 0.0, "t": 0.0, "t_caido": 0.0, "caido": false, "fuera": false, "levantado": 0.0, "nombre": str(q.n), "marca": _crear_marca(), "queda": CAIDO_T}

# rayo y aro rojos sobre un caído: se ven a través de las paredes
func _crear_marca() -> Node3D:
	var g := Node3D.new()
	var rayo := CylinderMesh.new()
	rayo.top_radius = 0.14
	rayo.bottom_radius = 0.32
	rayo.height = 16.0
	rayo.cap_top = false
	rayo.cap_bottom = false
	var aro := TorusMesh.new()
	aro.inner_radius = 0.85
	aro.outer_radius = 1.15
	for par in [[rayo, 8.0, 0.3], [aro, 0.08, 0.85]]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = true
		mat.disable_fog = true
		mat.albedo_color = Color(1.0, 0.29, 0.19, par[2])
		var mi := MeshInstance3D.new()
		mi.mesh = par[0]
		mi.material_override = mat
		mi.position.y = par[1]
		g.add_child(mi)
	g.visible = false
	j.add_child(g)
	return g

func _soltar(a: Dictionary):
	a.m.queue_free()
	a.etiqueta.queue_free()
	a.marca.queue_free()

func _tick_mi_marca():
	var ver: bool = espectado() != null
	if ver and marca_mia == null:
		marca_mia = _crear_marca()
		for mi in marca_mia.get_children():
			mi.material_override.albedo_color = Color(1.0, 0.91, 0.66, mi.material_override.albedo_color.a)
	if marca_mia != null:
		marca_mia.visible = ver
		if ver:
			marca_mia.position = Gen.sube(Vector3(j.P.x, 0, j.P.z))

func _tick_aliados(dt: float):
	_tick_mi_marca()
	alarma = maxf(0.0, alarma - dt)
	var ids := {}
	for id in red.pares:
		var q: Dictionary = red.pares[id]
		if not q.has("p") or (j.horda.h == null and int(q.get("fl", -1)) != j.planta):
			continue
		ids[id] = true
		var a = aliados.get(id)
		if a == null or a.clave != [int(q.cls), str(q.wp[int(q.cu)].b), q.lk]:
			var nuevo: bool = a == null
			if a != null:
				_soltar(a)
			a = _crear_aliado(q)
			aliados[id] = a
			if nuevo:
				j.msg(a.nombre + " se une a la vigilia")
				Snd.sfx("altar")
		var cayo: bool = int(q.dn) > 0
		if cayo and not a.caido:
			a.queda = CAIDO_T
			alarma = 1.6
			Snd.sfx("death")
			j.msg("%s ha caído. ¡Levántalo antes de %d s!" % [a.nombre, int(CAIDO_T)])
		a.caido = cayo
		if int(q.dn) == 2 and not a.fuera:
			j.msg("Nadie llegó a tiempo: %s vuelve %s" % [a.nombre, "al acabar la oleada" if j.horda.h != null else "en la siguiente planta"])
		a.fuera = int(q.dn) == 2
		var s := 1.0 - exp(-dt * 14)
		var ox: float = a.x
		var oz: float = a.z
		if Vector2(q.p[0] - a.x, q.p[2] - a.z).length() > 8:
			a.x = q.p[0]
			a.z = q.p[2]
		a.x = lerpf(a.x, q.p[0], s)
		a.y = lerpf(a.y, q.p[1], s)
		a.z = lerpf(a.z, q.p[2], s)
		a.yaw = lerp_angle(a.yaw, q.p[3] + PI, s)
		var v := Vector2(a.x - ox, a.z - oz).length() / maxf(dt, 0.001)
		if int(q.an) != int(a.an):
			a.an = q.an
			a.golpe = 0.42
			Snd.sfx("swing", Vector2(a.x - j.P.x, a.z - j.P.z).length() + 8)
		a.golpe = maxf(0.0, a.golpe - dt)
		a.t += dt * (clampf(v / 5.0, 0.6, 1.8) if v > 0.4 else 1.0)
		a.t_caido = a.t_caido + dt if a.caido else 0.0
		var m: Modelo = a.m
		m.position = Gen.sube(Vector3(a.x, a.y, a.z))
		m.rotation = Vector3(0, a.yaw, 0)
		var arma: String = a.clave[1]
		var golpe: String = ATAQUE.get(arma, "chop")
		if a.caido:
			m.animar("fall", a.t_caido, false, 1.0 - exp(-dt * 12))
		elif a.golpe > 0:
			m.animar(golpe, m.duracion(golpe) * (0.18 + 0.62 * (1 - a.golpe / 0.42)), false, 0.6)
		elif int(q.get("bl", 0)) > 0:
			m.animar("guard", a.t, true, 0.3)
		elif a.y > 0.25:
			m.animar("air", a.t, true, 0.3)
		elif v > 0.4:
			var avanza: float = (a.x - ox) * sin(a.yaw) + (a.z - oz) * cos(a.yaw)
			m.animar("back" if avanza < -0.01 else ("jog" if v > 2.6 else "walk"), a.t, true, 0.5)
		else:
			m.animar("aim" if golpe == "shoot" else "stand", a.t, true, 0.3)
		# la cuenta atrás se para mientras alguien lo está levantando
		var levantando: bool = levanta_id == id or red.pares.values().any(func(o): return str(o.get("lf", "")) == id)
		if a.caido and not levantando:
			a.queda = maxf(0.0, a.queda - dt)
		a.marca.visible = a.caido and not a.fuera
		if a.marca.visible:
			var pulso := 0.5 + 0.5 * sin(j.tiempo * (10.0 if a.queda <= 5 else 4.0))
			var cerca := clampf((Vector2(j.P.x - a.x, j.P.z - a.z).length() - 1.5) / 5.0, 0.12, 1.0)
			a.marca.position = Gen.sube(Vector3(a.x, 0, a.z))
			a.marca.get_child(0).material_override.albedo_color.a = (0.16 + 0.18 * pulso) * cerca
			a.marca.get_child(1).material_override.albedo_color.a = 0.45 + 0.5 * pulso
			a.marca.get_child(1).scale = Vector3(1 + 0.3 * pulso, 0.15, 1 + 0.3 * pulso)
		a.etiqueta.modulate = Color("ff5a40") if a.caido else Color(D.CLS[a.cls].col)
		a.etiqueta.no_depth_test = true
		a.etiqueta.position = Gen.sube(Vector3(a.x, 2.35 if not a.caido else 0.9, a.z))
		a.etiqueta.text = a.nombre + (D.t(" ha caído") if a.caido else "  %d%%" % roundi(float(q.hp) * 100))
	for id in aliados.keys():
		if not ids.has(id):
			var a = aliados[id]
			if not red.pares.has(id):
				j.msg(a.nombre + " se ha ido")
			_soltar(a)
			aliados.erase(id)
	j.companeros = []
	for id in aliados:
		var q: Dictionary = red.pares[id]
		var bo := {}
		for k in q.bo:
			bo[k] = int(q.bo[k])
		j.companeros.append({"nombre": aliados[id].nombre, "cls": int(q.cls), "lv": int(q.lv), "cur": int(q.cu), "boons": bo,
			"w": q.wp.map(func(w): return {"b": w.b, "r": int(w.r), "lvl": int(w.lvl), "a": w.a}),
			"eq": q.eq.map(func(it): return null if it == null else _entero(it))})

func _entero(it: Dictionary) -> Dictionary:
	var o := it.duplicate()
	if o.has("r"):
		o.r = int(o.r)
	return o

# en la foto solo caben 60 enemigos: que el ladrón nunca se quede fuera
func _ladron_primero(lista: Array) -> Array:
	for i in lista.size():
		if lista[i].T.has("huye"):
			lista.push_front(lista.pop_at(i))
			break
	return lista
