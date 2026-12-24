extends RefCounted
# «Jugar con amigos»: crear una sala o unirse, con los pasos a la vista. Y los avisos del grupo en partida.
const GUARDADO := "user://red.cfg"
const APAGADO := Color("8f8369")

var h              # Hud
var unirse := false
var campos := []   # nombre, dirección, código
var copiado := 0.0

func _init(hud):
	h = hud
	var cfg := ConfigFile.new()
	cfg.load(GUARDADO)
	var coop = h.juego.coop
	var ultima: String = cfg.get_value("red", "direccion", "")
	if ultima.contains("trycloudflare"):   # esos enlaces cambian en cada sala: no se recuerdan
		ultima = ""
	for d in [["Tu nombre", 16, coop.nombre], ["https://….trycloudflare.com/#ABCD", 120, ultima], ["ABCD", 4, ""]]:
		var c := LineEdit.new()
		c.placeholder_text = d[0]
		c.max_length = d[1]
		c.text = d[2]
		c.visible = false
		c.add_theme_font_override("font", h.fuente)
		c.text_submitted.connect(func(_t): conectar())
		h.add_child(c)
		campos.append(c)

func _guardar():
	if not h.juego.meta.guardar_disco:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("red", "direccion", campos[1].text)
	cfg.save(GUARDADO)

func crear():
	h.juego.opciones.probando = false
	if h.juego.coop.red.abrir():
		h.juego.coop.red.error = ""
		h.juego.coop.crear_enlace()
		_guardar()

func conectar():
	h.juego.opciones.probando = false
	var red = h.juego.coop.red
	if not red.on and red.unirse(campos[1].text, campos[2].text):
		red.error = ""
		_guardar()

# direcciones de este equipo en la red local
static func direcciones() -> Array:
	var l := Array(IP.get_local_addresses()).filter(func(a): return a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)))
	l.sort_custom(func(a, b): return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return l.slice(0, 2)

# los campos solo se ven en la pestaña «Unirse»
func campos_visibles():
	var j = h.juego
	var ver: bool = j.modo == "menu" and h.pantalla == "grupo" and h.capa == "" and not j.coop.red.on
	for i in campos.size():
		var c: LineEdit = campos[i]
		c.visible = ver and i > 0 and unirse and not (i == 2 and _lleva_codigo())

func _lleva_codigo() -> bool:
	return campos[1].text.contains("#")

func _campo(i: int, etiqueta: String, x: float, y: float, ancho: float):
	h.txt(etiqueta, x, y - 8, 15, APAGADO)
	var c: LineEdit = campos[i]
	c.position = Vector2(x, y) * h.s
	c.size = Vector2(ancho, 36) * h.s
	c.add_theme_font_size_override("font_size", int(18 * h.s))

func _paso(n: int, t: String, x: float, y: float) -> float:
	h.draw_circle(Vector2(x + 10, y - 6), 11, Color(0.88, 0.72, 0.38, 0.16))
	h.txt(str(n), x + 10, y, 15, h.LIT, h.negrita, 1)
	return maxf(30.0, h.parrafo(t, x + 34, y, 400, 16, Color("d9cdb0"), 1.3) + 12)

func dibujar():
	var j = h.juego
	var coop = j.coop
	var red = coop.red
	h._velo_lateral([[0.0, 0.94], [500.0, 0.8], [820.0, 0.0]])
	var x := 64.0
	h.txt("Jugar con amigos", x, 92, 52, h.WAX, h.titulo)
	var y := 140.0
	if not red.on:
		var w: float = h._pestana(x, y, "Crear sala", not unirse, func(): unirse = false, 22)
		h._pestana(x + w + 36, y, "Unirse", unirse, func(): unirse = true, 22)
		h.txt("Juegas como " + coop.nombre, x, 198, 20, h.WAX, h.negrita)
		if not unirse:
			y = 270
			y += _paso(1, "Pulsa «Crear sala»: te daré un enlace.", x, y)
			y += _paso(2, "Pásaselo a tus amigos.", x, y)
			y += _paso(3, "Elige personaje y desciende. Pueden entrar cuando quieran.", x, y)
			h.boton(Rect2(x, y + 10, 220, 52), "Crear sala", crear, 1, 22)
			y += 100
		else:
			_campo(1, "Enlace de invitación", x, 260, 420)
			if _lleva_codigo():
				h.txt("El enlace ya lleva el código", x, 340, 17, Color("8dffb0"))
			else:
				_campo(2, "Código (solo si el enlace no lo lleva)", x, 330, 120)
			y = 410
			y += _paso(1, "Pide al anfitrión su enlace.", x, y)
			y += _paso(2, "Pégalo arriba y pulsa «Conectar».", x, y)
			h.boton(Rect2(x, y + 6, 220, 52), "Conectar", conectar, 1, 22)
			y += 92
	elif not red.listo:
		h.txt("Conectando…", x, 200, 24, h.LIT)
		y = 250
	elif red.anfitrion:
		h.txt("Código de la sala", x, 148, 15, APAGADO)
		h.txt(red.codigo, x, 204, 62, h.LIT, h.negrita)
		var t = coop.tunel
		var enlace: String = t.url + "/#" + red.codigo if t and t.url != "" else ""
		h.txt("Enlace para tus amigos", x, 240, 15, APAGADO)
		if enlace != "":
			var tam := 19
			while tam > 13 and h.ancho_de(enlace, tam, h.negrita) > 520:
				tam -= 1
			h.txt(enlace, x, 268, tam, h.WAX, h.negrita)
			var listo_: bool = copiado > j.tiempo_ui
			h.boton(Rect2(x, 282, 260, 38), "Copiado" if listo_ else "Copiar enlace", func():
				DisplayServer.clipboard_set(enlace)
				copiado = j.tiempo_ui + 1.5, 0, 15)
		elif t and t.estado == "error":
			h.parrafo(t.error, x, 268, 440, 17, Color("ff8a6a"), 1.3)
			h.boton(Rect2(x, 298, 180, 34), "Reintentar", coop.crear_enlace, 0, 15)
		elif t and t.estado == "descargando":
			h.txt("Descargando cloudflared (solo la primera vez)… %d %%" % t.pct, x, 268, 19, h.LIT)
		elif t:
			h.txt("Creando enlace…", x, 268, 19, h.LIT)
		else:
			h.boton(Rect2(x, 256, 180, 34), "Crear enlace", coop.crear_enlace, 0, 15)
		y = 356
		y += _paso(1, "Pásales el enlace.", x, y)
		y += _paso(2, "Elige personaje y desciende.", x, y)
		var ips := direcciones()
		if not ips.is_empty():
			h.txt("En la misma wifi también vale: " + " o ".join(ips.map(func(ip): return ip + "#" + red.codigo)), x, y + 2, 15, APAGADO)
			y += 28
		var n: int = red.pares.size()
		h.txt("Nadie conectado todavía" if n == 0 else "Conectados: " + ", ".join(red.pares.values().map(func(q): return str(q.get("n", "alguien")))), x, y + 6, 17, Color("8dffb0") if n else APAGADO)
		y += 24
		h.boton(Rect2(x, y + 6, 220, 52), "Elegir personaje", func(): h.pantalla = "elegir", 1, 21)
		var guardada = j.meta.leer_partida(j.meta.ruta_grupo())
		if guardada != null:
			h.boton(Rect2(x + 236, y + 6, 340, 52), "Continuar partida · planta %d" % guardada.planta, func(): j.meta.continuar(j.meta.ruta_grupo()), 1, 19)
		y += 80
	else:
		var host = red.pares.get("host", {})
		h.txt("Conectado a la sala " + red.codigo, x, 160, 26, Color("8dffb0"))
		h.txt("Anfitrión: " + str(host.get("n", "…")), x, 190, 18, h.WAX)
		y = 240
		y += _paso(1, "Elige tu personaje.", x, y)
		y += _paso(2, "Cuando el anfitrión esté jugando, pulsa «Unirse a la partida».", x, y)
		h.boton(Rect2(x, y + 6, 220, 52), "Elegir personaje", func(): h.pantalla = "elegir", 1, 21)
		y += 80
	if red.error != "":
		h.txt(red.error, x, y + 4, 17, Color("ff8a6a"))
	var volver: bool = h.zona(Rect2(x - 6, h.H - 66, 260, 34), func():
		if red.on:
			coop.salir()
		else:
			h.pantalla = "titulo")
	h.txt("Salir de la sala" if red.on else "Volver", x, h.H - 44, 17, h.WAX if volver else APAGADO, h.negrita)
	if red.on:
		var atras: bool = h.zona(Rect2(x + 270, h.H - 66, 120, 34), func(): h.pantalla = "titulo")
		h.txt("Al título", x + 280, h.H - 44, 17, h.WAX if atras else APAGADO, h.negrita)

# ---------- en partida: sala, listos, levantar y caída
func _boton_traspaso(quienes: Array, k: float, y: float):
	var r := Rect2(h.W / 2 - 200, y, 400, 76)
	h.caja(r)
	h.txt("%s quiere pasar de planta" % ", ".join(quienes), h.W / 2, y + 26, 17, Color("ffe3a8"), h.negrita, 1)
	var t := "Mantén para aceptar el traspaso"
	var x: float = h.W / 2 - (h.ancho_de(t, 15) + 37) / 2
	h.tecla(x, y + 38, "X")
	h.txt(t, x + 37, y + 56, 15, Color("bff5d2"))
	h.draw_rect(Rect2(r.position.x, r.end.y - 5, r.size.x * clampf(k, 0, 1), 5), Color("58d68a"))

func _barra(t: String, k: float, y: float):
	var w := 340.0
	var x: float = h.W / 2 - w / 2
	h.txt(t, h.W / 2, y - 10, 19, Color("bff5d2"), null, 1)
	h.draw_rect(Rect2(x, y, w, 10), Color(0, 0, 0, 0.6))
	h.draw_rect(Rect2(x, y, w * clampf(k, 0, 1), 10), Color("58d68a"))

# borde rojo al caer alguien y, sobre cada caído, cuánto le queda; si está fuera de la vista, una flecha
func _caidos(j, coop):
	if coop.alarma > 0:
		var k: float = minf(1.0, coop.alarma) * (0.55 + 0.45 * sin(j.tiempo * 14))
		for i in 8:
			var m := i * 9.0
			h.draw_rect(Rect2(m, m, h.W - 2 * m, h.H - 2 * m), Color(0.78, 0.12, 0.08, 0.3 * k * (1.0 - i / 8.0)), false, 10.0)
	if j.P.down or j.modo != "play":
		return
	for a in coop.aliados.values():
		if not a.caido or a.fuera:
			continue
		var dist: float = Vector2(j.P.x - a.x, j.P.z - a.z).length()
		var c := Color("ff5a40") if a.queda <= 5 else Color("ffb08a")
		var mundo := Vector3(a.x, 1.0, a.z)
		var p: Vector2 = j.cam.unproject_position(mundo) / h.s
		var margen := 46.0
		if not j.cam.is_position_behind(mundo) and p.x > margen and p.x < h.W - margen and p.y > margen and p.y < h.H - margen:
			h.ico("tumba", p + Vector2(0, 26), 26, c)
			h.txt("Levántalo · %d s · %d m" % [ceili(a.queda), roundi(dist)], p.x, p.y + 56, 17, c, h.negrita, 1)
			continue
		# dirección en pantalla (derecha, delante)
		var dx: float = a.x - j.P.x
		var dz: float = a.z - j.P.z
		var v := Vector2(dx * cos(j.P.yaw) - dz * sin(j.P.yaw), dx * sin(j.P.yaw) + dz * cos(j.P.yaw)).normalized()
		var t: float = minf((h.W / 2 - margen) / maxf(0.01, absf(v.x)), (h.H / 2 - margen) / maxf(0.01, absf(v.y)))
		var q := Vector2(h.W / 2 + v.x * t, clampf(h.H / 2 + v.y * t, h.H * 0.16, h.H * 0.72))
		var ang := v.angle()
		var flecha := PackedVector2Array()
		for punto in [Vector2(18, 0), Vector2(-8, -12), Vector2(-3, 0), Vector2(-8, 12)]:
			flecha.append(q + punto.rotated(ang))
		h.draw_colored_polygon(flecha, c)
		h.txt("%s · %d s" % [a.nombre, ceili(a.queda)], clampf(q.x, 90, h.W - 90), clampf(q.y + (-24 if q.y > h.H / 2 else 34), 30, h.H - 20), 16, c, h.negrita, 1)

func juego():
	var j = h.juego
	var coop = j.coop
	if not coop.activo():
		return
	h.txt("Sala %s · %d jugadores" % [coop.red.codigo, coop.jugadores()], 22, 84, 14, APAGADO)
	_caidos(j, coop)
	if j.pozo and coop.jugadores() > 1:
		var s: Dictionary = coop.s_listos()
		if s.falta.size() < s.n:
			h.txt("Listos para bajar: %d/%d · falta %s" % [s.n - s.falta.size(), s.n, ", ".join(s.falta)], h.W / 2, 96, 18, Color("ffe3a8"), h.negrita, 1)
		if coop.bajar_t > 0:
			_barra("Mantén pulsado", coop.bajar_t / coop.BAJAR_T, h.H * 0.72)
		var piden: Array = coop.piden_bajar()
		if not piden.is_empty():
			_boton_traspaso(piden, coop.aceptar_t / coop.ACEPTAR_T, h.H * 0.6)
	if coop.levanta_t > 0 and coop.aliados.has(coop.levanta_id):
		_barra("Levantando a " + coop.aliados[coop.levanta_id].nombre, coop.levanta_t / (coop.LEVANTAR_T * (1 - 0.15 * j.meta.up("vela"))), h.H * 0.72)
	_perfiles(j, coop)
	if j.P.down and coop.jugadores() > 1:
		_mi_caida(j, coop)

# arriba a la izquierda: cada compañero con su vida; caído, calavera y la barra de lo que le queda
func _perfiles(j, coop):
	var y := 98.0
	for id in coop.aliados:
		var a = coop.aliados[id]
		var q = coop.red.pares.get(id, {})
		var r := Rect2(22, y, 230, 42)
		var levantando: bool = coop.levanta_id == id or coop.red.pares.values().any(func(o): return str(o.get("lf", "")) == id)
		var urgente: bool = a.caido and not a.fuera and a.queda <= 5
		h.draw_rect(r, Color(0.25, 0.03, 0.02, 0.75) if a.caido and not a.fuera else Color(0.04, 0.027, 0.02, 0.6))
		var c := Vector2(r.position.x + 21, r.position.y + 21)
		if a.caido:
			var tam: float = 28.0 + (3.0 * sin(j.tiempo_ui * 10) if urgente else 0.0)
			h.ico("s_kill", c, tam, Color("8f8369") if a.fuera else Color("ff5a40"))
		else:
			h.ico("cl%d" % a.cls, c, 28, Color(D.CLS[a.cls].col))
		h.txt(a.nombre, r.position.x + 44, r.position.y + 18, 16, Color("ff8a6a") if a.caido else h.WAX, h.negrita)
		var barra := Rect2(r.position.x + 44, r.position.y + 26, 176, 8)
		h.draw_rect(barra, Color(0, 0, 0, 0.65))
		var k: float = clampf(float(q.get("hp", 0.0)), 0, 1)
		var color := Color("d4352a")
		var dato := ""
		if a.fuera:
			k = 0.0
			dato = "vuelve luego"
		elif a.caido:
			k = a.queda / coop.CAIDO_T
			color = Color("58d68a") if levantando else (Color("ff3b28") if urgente else Color("ff8a3a"))
			dato = "reviviendo" if levantando else "%d s" % ceili(a.queda)
		h.draw_rect(Rect2(barra.position, Vector2(barra.size.x * k, barra.size.y)), color)
		if dato != "":
			h.txt(dato, r.end.x - 10, r.position.y + 18, 14, Color("e8dcc0"), h.negrita, 2)
		y += 48.0

# tu propio aviso en el suelo: a quién sigues, lo que te queda y la carga de quien te revive
func _mi_caida(j, coop):
	var y: float = h.H * 0.64
	var a = coop.espectado()
	h.txt("Has caído. Sigues a " + a.nombre if a != null else "Has caído", h.W / 2, y, 30, Color("ff8a6a"), h.titulo, 1)
	var w := 340.0
	var x: float = h.W / 2 - w / 2
	var queda: float = maxf(0.0, coop.CAIDO_T - coop.caido_desde)
	var r: Dictionary = coop.me_levantan()
	if coop.fuera:
		h.txt("Vuelves al acabar la oleada" if j.horda.h != null else "Vuelves en la siguiente planta", h.W / 2, y + 30, 18, Color("b8ad93"), null, 1)
	else:
		h.txt("Te quedan %d s" % ceili(queda), h.W / 2, y + 28, 17, h.WAX, h.negrita, 1)
		h.draw_rect(Rect2(x, y + 36, w, 12), Color(0, 0, 0, 0.65))
		h.draw_rect(Rect2(x, y + 36, w * queda / coop.CAIDO_T, 12), Color("ff3b28") if queda <= 5 else Color("ff8a3a"))
	if not r.is_empty():
		_barra("%s te está reviviendo · %.1f s" % [r.nombre, maxf(0.0, (1.0 - r.p) * r.t)], r.p, y + 82)
	if coop._en_pie().size() > 1:
		h.txt("Clic izquierdo o derecho: cambiar de jugador", h.W / 2, y + 116, 16, Color("ffd27a"), null, 1)
