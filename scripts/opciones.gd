extends RefCounted
# Opciones (volumen, sensibilidad, teclas), modo «Probar armas» (practica.js) y mando (mando.js)
const ACCIONES := {"fwd": "Avanzar", "back": "Retroceder", "left": "Izquierda", "right": "Derecha", "dash": "Esquivar", "jump": "Saltar", "use": "Usar", "flask": "Frasco", "swap": "Cambiar de arma", "ab": "Habilidad", "ulti": "Ulti"}
const BOTONES := {JOY_BUTTON_A: "jump", JOY_BUTTON_B: "dash", JOY_BUTTON_X: "use", JOY_BUTTON_Y: "swap", JOY_BUTTON_LEFT_SHOULDER: "flask", JOY_BUTTON_RIGHT_SHOULDER: "ab", JOY_BUTTON_RIGHT_STICK: "ulti"}
const ZONA_MUERTA := 0.18
const GIRO := 3.2
var j
var archivo := "user://opciones.cfg"
var sens := 1.0
var volumen := 80
var musica := 70
var completa := true    # pantalla completa (F11)
var esperando := ""     # acción que espera una tecla nueva
var probando := false   # elegido «Probar armas» en el título
var activa := false     # práctica en curso: no se muere ni se guarda nada
var copia := {}
var antes_guardar := true
var sel := 0            # carta marcada con el mando
var mando := false
var defecto := {}

func _init(juego):
	j = juego
	defecto = j.TECLAS.duplicate()
	var c = ConfigFile.new()
	if c.load(archivo) == OK:
		sens = c.get_value("o", "sens", sens)
		volumen = c.get_value("o", "volumen", volumen)
		musica = c.get_value("o", "musica", musica)
		completa = c.get_value("o", "completa", completa)
		D.lengua.idioma = c.get_value("o", "idioma", "")
		for a in ACCIONES:
			j.TECLAS[a] = c.get_value("teclas", a, j.TECLAS[a])
	aplicar()
	aplicar_pantalla()

func aplicar():
	Snd.volumen = volumen / 100.0
	Snd.vol_musica = musica / 100.0

# dentro del panel «Game» del editor la ventana no se puede tocar
func aplicar_pantalla():
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if completa else DisplayServer.WINDOW_MODE_WINDOWED)

func poner_idioma(i: String):
	D.lengua.idioma = i
	guardar()

func alternar_pantalla():
	completa = not completa
	aplicar_pantalla()
	guardar()

func guardar():
	if not j.meta.guardar_disco:
		return
	var c = ConfigFile.new()
	c.set_value("o", "sens", sens)
	c.set_value("o", "volumen", volumen)
	c.set_value("o", "musica", musica)
	c.set_value("o", "completa", completa)
	c.set_value("o", "idioma", D.lengua.idioma)
	for a in ACCIONES:
		c.set_value("teclas", a, j.TECLAS[a])
	c.save(archivo)

# ---------- menú de opciones
func _carta(n: String, d: String, f: Callable) -> Dictionary:
	return {"n": n, "d": d, "f": f, "c": Color("e8dcc0"), "x": false}

func menu():
	var ops = [
		_carta("Volumen: %d %%" % volumen, "Clic para subir de 10 en 10", func(): volumen = (volumen + 10) % 110; aplicar(); guardar(); menu()),
		_carta("Música: %d %%" % musica, "Clic para subir de 10 en 10", func(): musica = (musica + 10) % 110; aplicar(); guardar(); menu()),
		_carta("Sensibilidad: %d %%" % roundi(sens * 100), "Ratón y palanca derecha", func(): sens = 0.25 if sens >= 2.0 else sens + 0.25; guardar(); menu()),
		_carta("Pantalla completa: %s" % ("sí" if completa else "no"), "También con F11", func(): alternar_pantalla(); menu()),
		_carta("Idioma: Español", "Español / English", func(): poner_idioma("es" if D.lengua.idioma == "en" else "en"); menu()),
		_carta("Teclas", "Cambiar los controles", controles),
		_carta("Volver", "Esc", j.cerrar_cartas),
	]
	_abrir("Opciones", "", ops, "opciones")

func controles():
	var ops = []
	for a in ACCIONES:
		ops.append(_carta("%s: %s" % [ACCIONES[a], OS.get_keycode_string(j.TECLAS[a])], "Clic y pulsa la tecla nueva", func(): esperando = a; j.cartas_sub = "Pulsa la tecla para «%s»  ·  Esc cancela" % ACCIONES[a]))
	ops.append(_carta("Volver", "", menu))
	_abrir("Teclas", "", ops, "teclas")

func restablecer():
	for a in ACCIONES:
		j.TECLAS[a] = defecto[a]
	esperando = ""
	guardar()
	controles()

func _abrir(t: String, sub: String, ops: Array, tipo := ""):
	if j.modo != "cartas":
		j.cartas_volver = j.modo
	sel = 0
	j.mostrar_cartas(t, sub, ops, true, {"tipo": tipo})

func tecla_nueva(k: int):
	if k != KEY_ESCAPE:
		# si otra acción ya usaba esa tecla, se intercambian
		for a in ACCIONES:
			if j.TECLAS[a] == k:
				j.TECLAS[a] = j.TECLAS[esperando]
		j.TECLAS[esperando] = k
		guardar()
	esperando = ""
	controles()

# ---------- probar armas
func empezar_practica():
	activa = true
	antes_guardar = j.meta.guardar_disco
	j.meta.guardar_disco = false
	copia = j.meta.d.duplicate(true)

func terminar_practica():
	activa = false
	j.meta.d = copia
	j.meta.guardar_disco = antes_guardar

var clase_armeria := 0   # pestaña que se está viendo
var mano := 0            # en qué hueco se pone el arma elegida
var ver_ultis := false   # armas o ultis
const Ultis = preload("res://scripts/ultis.gd")

func armeria(clase := -1):
	clase_armeria = j.P.cls if clase < 0 else clase
	mano = j.P.cur if clase < 0 else mano
	var ops = []
	if ver_ultis:
		for i in 3:
			var q: Array = Ultis.LISTA[clase_armeria][i]
			ops.append(_carta(q[0], q[1], probar_ulti.bind(i, 0)))
		if clase_armeria == 2:
			for i in range(1, Ultis.ELEM.size()):
				ops.append(_carta(Ultis.ELEM[i][0], "La Ventisca con este elemento", probar_ulti.bind(0, i)))
	else:
		for k in armas_de(clase_armeria):
			var w = D.WP[k]
			ops.append(_carta(w.n, w.get("e", ""), probar.bind(k)))
	_abrir("Armería de pruebas", "No puedes morir y no se guarda nada. Tab vuelve a abrirla.", ops, "armeria")

static func armas_de(clase: int) -> Array:
	var a: Array = D.CLS[clase].w.duplicate()
	for k in D.WP:
		if int(D.WP[k].get("c", -1)) == clase and not a.has(k):
			a.append(k)
	return a

# pone el arma en la mano elegida; si es de otra clase, primero cambia de personaje
func probar(k: String):
	var c := clase_armeria
	j.cerrar_cartas()
	if c != j.P.cls:
		j.nueva_partida(c)
	j.P.cur = mano
	j.P.w[mano] = {"b": k, "r": 2, "lvl": 1, "a": []}
	j._montar_arma()

func pestana(ultis: bool):
	ver_ultis = ultis
	armeria(clase_armeria)

func probar_ulti(i: int, elem: int):
	var c := clase_armeria
	j.cerrar_cartas()
	if c != j.P.cls:
		j.nueva_partida(c)
	j.ultis.limpiar()
	j.P.uown = [true, true, true]
	j.P.elems = [true, true, true, true]
	j.P.ulti = i
	j.P.elem = elem
	j.P.ab = 0.0
	j.P.ucd = 0.0
	j.msg("Pulsa %s para lanzarla" % j.hud.nombre_tecla("ulti"))

# ---------- cada fotograma
func tick(dt: float):
	if activa and j.modo == "menu":
		terminar_practica()
	if j.modo != "play":
		return
	var v = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	v = palanca(v)
	if v != Vector2.ZERO:
		j.P.yaw -= v.x * GIRO * sens * dt
		j.P.pitch = clampf(j.P.pitch - v.y * GIRO * 0.7 * sens * dt, -1.45, 1.45)

static func palanca(v: Vector2) -> Vector2:
	var l = v.length()
	if l < ZONA_MUERTA:
		return Vector2.ZERO
	return v / l * minf(1, (l - ZONA_MUERTA) / (1 - ZONA_MUERTA))

func mover_palanca() -> Vector2:
	return palanca(Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)))

func gatillo(derecho: bool) -> bool:
	return Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT if derecho else JOY_AXIS_TRIGGER_LEFT) > 0.5

func _tecla(k: int):
	var e = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	j._unhandled_input(e)

func boton(b: int):
	mando = true
	var n = j.cartas.size()
	match j.modo:
		"cartas":
			var cols = 6 if j.cartas_extra.get("tipo", "") == "reliquias" else (3 if n > 18 else (2 if n > 7 else 1))
			if b == JOY_BUTTON_DPAD_UP: sel = posmod(sel - cols, n)
			elif b == JOY_BUTTON_DPAD_DOWN: sel = posmod(sel + cols, n)
			elif b == JOY_BUTTON_DPAD_LEFT: sel = posmod(sel - 1, n)
			elif b == JOY_BUTTON_DPAD_RIGHT: sel = posmod(sel + 1, n)
			elif b == JOY_BUTTON_A: j._elegir(mini(sel, n - 1))
			elif b == JOY_BUTTON_B: _tecla(KEY_ESCAPE)
		"menu":
			if b == JOY_BUTTON_DPAD_LEFT: sel = posmod(sel - 1, 5)
			elif b == JOY_BUTTON_DPAD_RIGHT: sel = posmod(sel + 1, 5)
			elif b == JOY_BUTTON_A: _tecla(KEY_1 + mini(sel, 4))
			elif b == JOY_BUTTON_X: _tecla(KEY_C)
			elif b == JOY_BUTTON_Y: _tecla(KEY_H)
			elif b == JOY_BUTTON_BACK: _tecla(KEY_P)
			elif b == JOY_BUTTON_START: _tecla(KEY_O)
			elif b == JOY_BUTTON_LEFT_SHOULDER: _tecla(KEY_R)
			elif b == JOY_BUTTON_RIGHT_SHOULDER: _tecla(KEY_L)
		"fin":
			if b == JOY_BUTTON_A: _tecla(KEY_ENTER)
		"pausa":
			if b == JOY_BUTTON_START or b == JOY_BUTTON_B: _tecla(KEY_ESCAPE)
			elif b == JOY_BUTTON_BACK: _tecla(KEY_BACKSPACE)
		"play":
			if BOTONES.has(b): _tecla(j.TECLAS[BOTONES[b]])
			elif b == JOY_BUTTON_START: _tecla(KEY_ESCAPE)
			elif b == JOY_BUTTON_BACK: _tecla(KEY_M)
			elif b == JOY_BUTTON_DPAD_UP: _tecla(KEY_C)
			elif b == JOY_BUTTON_DPAD_DOWN: _tecla(KEY_TAB)
