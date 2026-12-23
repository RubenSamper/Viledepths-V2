extends RefCounted
# Red (port de net.js + server.js). El propio juego del anfitrión reparte los mensajes por WebSocket,
# así que no hace falta node y un túnel de cloudflared sigue sirviendo para jugar por internet.
# Cada jugador manda su estado y una lista de sucesos; TCP no pierde mensajes, así que cada suceso va una vez.
const PUERTO := 8666
const MAXIMO := 8
const SIN_CONEXION := "No se ha podido conectar. Usa el enlace de la sala abierta ahora"

var on := false
var anfitrion := false
var codigo := ""
var yo := "host"
var error := ""
var listo := false          # conectado y con respuesta del anfitrión
var pares := {}             # id -> estado último
var sucesos := []           # [de, tipo, ...] recibidos y sin atender
var pendientes := []        # sucesos propios que aún no han salido
var _tcp: TCPServer
var _clientes := []         # anfitrión: {ws, id, dentro, t}
var _ws: WebSocketPeer      # invitado
var _saludado := false
var _espera := 0.0
var _sig := 1

static func nuevo_codigo() -> String:
	var a := "ABCDEFGHJKLMNPRSTUVWXYZ"
	var s := ""
	for i in 4:
		s += a[randi() % a.length()]
	return s

func abrir(puerto := PUERTO) -> bool:
	cerrar()
	_tcp = TCPServer.new()
	if _tcp.listen(puerto) != OK:
		_tcp = null
		error = "El puerto %d está ocupado" % puerto
		return false
	codigo = nuevo_codigo()
	anfitrion = true
	on = true
	listo = true
	yo = "host"
	return true

# «192.168.1.20», «192.168.1.20:8666» o la dirección https del túnel
static func url_de(direccion: String) -> String:
	var d := direccion.strip_edges().trim_suffix("/")
	var i := d.find("/#")
	if i >= 0:
		d = d.substr(0, i)
	if d.begins_with("https://"):
		return "wss://" + d.substr(8) + "/ws"
	d = d.trim_prefix("http://").trim_prefix("ws://")
	if d.ends_with(".trycloudflare.com"):
		return "wss://" + d + "/ws"
	if not d.contains(":"):
		d += ":%d" % PUERTO
	return "ws://" + d + "/ws"

func unirse(direccion: String, cod: String) -> bool:
	cerrar()
	var i := direccion.find("#")   # el enlace de invitación ya lleva el código detrás
	if i >= 0:
		cod = direccion.substr(i + 1)
		direccion = direccion.substr(0, i).strip_edges().trim_suffix("/")
	_ws = _nuevo_ws()
	codigo = cod.strip_edges().to_upper()
	if direccion.strip_edges() == "" or codigo.length() != 4 or _ws.connect_to_url(url_de(direccion)) != OK:
		_ws = null
		error = "Revisa la dirección y el código"
		return false
	on = true
	_espera = 0.0
	return true

func _nuevo_ws() -> WebSocketPeer:
	var w := WebSocketPeer.new()
	w.inbound_buffer_size = 1 << 18
	w.outbound_buffer_size = 1 << 18
	return w

func cerrar():
	for c in _clientes:
		c.ws.close()
	_clientes.clear()
	if _tcp:
		_tcp.stop()
		_tcp = null
	if _ws:
		_ws.close()
		_ws = null
	on = false
	anfitrion = false
	listo = false
	_saludado = false
	yo = "host"
	pares.clear()
	sucesos.clear()
	pendientes.clear()

func emitir(tipo: String, args: Array = []):
	if on and listo:
		pendientes.append([tipo] + args)

func enviar(estado: Dictionary):
	if not on or not listo:
		return
	estado.ev = pendientes
	if anfitrion:
		_repartir(JSON.stringify({"id": yo, "p": estado}), "")
	else:
		_ws.send_text(JSON.stringify({"p": estado}))
	pendientes = []

func _repartir(texto: String, menos: String):
	for c in _clientes:
		if c.dentro and c.id != menos and c.ws.get_current_outbound_buffered_amount() < (1 << 17):
			c.ws.send_text(texto)

func _recibido(id: String, p):
	if not (p is Dictionary):
		return
	var ev = p.get("ev", [])
	p.erase("ev")
	pares[id] = p
	if ev is Array:
		for e in ev:
			if e is Array and not e.is_empty():
				sucesos.append([id] + e)

func _fuera(id: String):
	pares.erase(id)

func tick(dt: float):
	if not on:
		return
	if anfitrion:
		_tick_anfitrion(dt)
	else:
		_tick_invitado(dt)

func _tick_anfitrion(dt: float):
	while _tcp.is_connection_available():
		var s := _tcp.take_connection()
		var w := _nuevo_ws()
		if _clientes.size() < MAXIMO - 1 and w.accept_stream(s) == OK:
			_clientes.append({"ws": w, "id": "j%d" % _sig, "dentro": false, "t": 0.0})
			_sig += 1
	for i in range(_clientes.size() - 1, -1, -1):
		var c = _clientes[i]
		var w: WebSocketPeer = c.ws
		w.poll()
		c.t += dt
		if w.get_ready_state() == WebSocketPeer.STATE_CLOSED or (not c.dentro and c.t > 8.0):
			w.close()
			_clientes.remove_at(i)
			if c.dentro:
				_fuera(c.id)
				_repartir(JSON.stringify({"x": c.id}), c.id)
			continue
		while w.get_ready_state() == WebSocketPeer.STATE_OPEN and w.get_available_packet_count() > 0:
			var d = JSON.parse_string(w.get_packet().get_string_from_utf8())
			if not (d is Dictionary):
				continue
			if not c.dentro:
				if str(d.get("j", "")) == codigo:
					c.dentro = true
					w.send_text(JSON.stringify({"me": c.id, "all": pares}))
				else:
					w.close(4000, "codigo")
					break
			elif d.get("p") is Dictionary:
				_repartir(JSON.stringify({"id": c.id, "p": d.p}), c.id)
				_recibido(c.id, d.p)

func _tick_invitado(dt: float):
	_ws.poll()
	var estado := _ws.get_ready_state()
	if estado == WebSocketPeer.STATE_OPEN:
		if not _saludado:
			_saludado = true
			_ws.send_text(JSON.stringify({"j": codigo}))
		while _ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
			if not (d is Dictionary):
				continue
			if d.has("me"):
				yo = d.me
				pares = d.all
				pares.erase(yo)
				listo = true
			elif d.has("x"):
				_fuera(d.x)
			elif d.has("id"):
				_recibido(d.id, d.p)
	if estado == WebSocketPeer.STATE_CLOSED:
		var motivo := "Código incorrecto" if _ws.get_close_code() == 4000 else ("Se ha perdido la conexión" if listo else SIN_CONEXION)
		cerrar()
		error = motivo
		return
	if not listo:
		_espera += dt
		if _espera > 10.0:
			cerrar()
			error = SIN_CONEXION
