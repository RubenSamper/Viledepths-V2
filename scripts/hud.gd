class_name Hud
extends Control
# La interfaz del original (index.html y hud() de game.js): título, elegir clase, HUD, ayuda, pausa, cartas y final.
# Se dibuja en una pantalla virtual de 720 de alto (W de ancho).
const Aspecto = preload("res://scripts/aspecto.gd")
var juego
const Paneles = preload("res://scripts/paneles.gd")
const MenuGrupo = preload("res://scripts/menu_grupo.gd")
var grupo
const WAX = Color("efe2bd")
const DIM = Color("b8ab8c")
const BRASS = Color("c9a458")
const LIT = Color("ffd27a")
const HISTORIA = ["Bajo la abadía hay un pozo. Durante mil años, la Orden de la Vigilia mantuvo encendidos sus cirios en el borde para que lo de abajo no subiera. La noche en que el Rey juró no dormir jamás, el Dios Hambriento le tomó la palabra: la abadía ardió, los cirios se apagaron uno a uno y las campanas empezaron a tocar solas.",
	"Eres de los últimos vigilantes. Bajas con tres cirios encendidos: mientras arda uno, vuelves al altar cada vez que caes. Purga cada sala, recoge la ceniza de los muertos para el altar y los huesos de los santos para las reliquias, y llega al fondo. Allí el Rey sigue despierto. Mientras él no cierre los ojos, nadie en el reino podrá descansar."]

var fuente: Font
var negrita: Font
var titulo: Font
var zonas_cartas := []    # en píxeles (las usa el juego)
var zonas := []           # [rect virtual, función]
var pantalla := "titulo"  # titulo | elegir | grupo
var clase := 0
var arma_sobre := ""     # arma bajo el ratón en la selección de personaje
var ficha_pendiente := ""
# el puntero de index.html: el mismo en todas las pantallas, sin cambiar al pasar por botones
const CURSOR = '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><defs><linearGradient id="a" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f8dc94"/><stop offset="1" stop-color="#9c6a24"/></linearGradient></defs><path d="M3 3V22.5L8.2 17.6L11.8 26.6L15.4 25L11.9 16.3H19.2Z" fill="url(#a)" stroke="#140b05" stroke-width="1.6" stroke-linejoin="round"/><path d="M5 7.2V17.6L7.8 15" fill="none" stroke="#fff3cf" stroke-width="1" stroke-linecap="round" opacity=".8"/><circle cx="9.6" cy="13.2" r="1.3" fill="#140b05"/></svg>'
var capa := ""            # historia | ayuda, encima de todo
var vuelve := "play"
var s := 1.0
var W := 1280.0
var H := 720.0
var iconos := {}
var salt := {}
var alt := {}
var _texturas := {}
var _maximos := {}
var _hp_lag := 1.0
const PANEL_C = preload("res://scripts/panel.gd")
var _nombres := {}
var pestana := 0
var caja_panel := Rect2()
var nombre_nuevo   # pantalla del primer arranque
const MENUS = preload("res://scripts/menus.gd")
var pagina := 0
var desliz := 0   # columna del deslizador de logros

func _ready():
	_poner_cursor()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fuente = _cargar("Grenze_0")
	negrita = _cargar("Grenze_1")
	titulo = _cargar("GrenzeGotisch_2")
	var d = D.cargar("iconos")
	iconos = d.iconos
	salt = d.salt
	alt = d.alt
	for k in D.WP:
		_nombres[D.WP[k].n] = "w_" + k
	for k in D.BOONS:
		_nombres[D.BOONS[k].n] = k
	grupo = MenuGrupo.new(self)
	nombre_nuevo = load("res://scripts/nombre.gd").new(self)

func _poner_cursor():
	var img := Image.new()
	if img.load_svg_from_string(CURSOR) != OK:
		return
	var tex := ImageTexture.create_from_image(img)
	for forma in range(Input.CURSOR_ARROW, Input.CURSOR_HELP + 1):
		Input.set_custom_mouse_cursor(tex, forma, Vector2(3, 3))

func _cargar(n: String) -> Font:
	var f = FontFile.new()
	f.data = FileAccess.get_file_as_bytes("res://datos/fuentes/%s.woff2" % n)
	return f if not f.data.is_empty() else ThemeDB.fallback_font

# ---------- utilidades
# texto centrado en toda la pantalla (lo usan los paneles de mapa y personaje)
func texto(t: String, y: float, tam := 22, c := Color("e8dcc0"), f: Font = null):
	if f == null:
		f = fuente
	t = D.t(t)
	draw_string_outline(f, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, tam, 5, Color(0, 0, 0, 0.8))
	draw_string(f, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, tam, c)

# al: 0 izquierda, 1 centro, 2 derecha
func txt(t, x: float, y: float, tam := 16, c := WAX, f: Font = null, al := 0):
	if f == null:
		f = fuente
	_pintar(D.t(str(t)), x, y, tam, c, f, al)

# texto ya traducido
func _pintar(cad: String, x: float, y: float, tam: int, c: Color, f: Font, al: int):
	var p = Vector2(x - _ancho(cad, tam, f) * al / 2.0, y)
	draw_string(f, p + Vector2(1.5, 1.5), cad, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, 0.85 * c.a))
	draw_string(f, p, cad, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, c)

func ancho_de(t: String, tam: int, f: Font = null) -> float:
	return _ancho(D.t(t), tam, f)

func _ancho(t: String, tam: int, f: Font = null) -> float:
	return (f if f else fuente).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x

# párrafo con saltos de línea; devuelve su alto
func parrafo(t: String, x: float, y: float, ancho: float, tam := 16, c := DIM, interlinea := 1.4, f: Font = null, al := 0) -> float:
	if f == null:
		f = fuente
	var lineas := []
	for bloque in D.t(t).split("\n"):
		var linea := ""
		for p in bloque.split(" "):
			var prueba: String = p if linea == "" else linea + " " + p
			if linea != "" and _ancho(prueba, tam, f) > ancho:
				lineas.append(linea)
				linea = p
			else:
				linea = prueba
		lineas.append(linea)
	for i in lineas.size():
		_pintar(lineas[i], x + ancho * al / 2.0, y + i * tam * interlinea, tam, c, f, al)
	return lineas.size() * tam * interlinea

func ico(k: String, centro: Vector2, tam: float, c: Color):
	if not iconos.has(k):
		return
	if not _texturas.has(k):
		var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 512 512">%s</svg>' % iconos[k].replace("currentColor", "#ffffff")
		var img = Image.new()
		if img.load_svg_from_string(svg) != OK:
			_texturas[k] = null
		else:
			img.generate_mipmaps()
			_texturas[k] = ImageTexture.create_from_image(img)
	if _texturas[k]:
		draw_texture_rect(_texturas[k], Rect2(centro - Vector2.ONE * tam / 2, Vector2.ONE * tam), false, c)

# polígono con degradado vertical
func degradado(p: PackedVector2Array, arriba: Color, abajo: Color):
	var y0 := 1e9
	var y1 := -1e9
	for v in p:
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	if Geometry2D.triangulate_polygon(p).is_empty():   # barra vacía o fuera de pantalla: nada que pintar
		return
	var c := PackedColorArray()
	for v in p:
		c.append(arriba.lerp(abajo, (v.y - y0) / maxf(0.001, y1 - y0)))
	draw_polygon(p, c)

func _r(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

# sombra lateral de izquierda a derecha
func _velo_lateral(paradas: Array):
	for i in paradas.size() - 1:
		var a = paradas[i]
		var b = paradas[i + 1]
		var ca = Color(0.02, 0.016, 0.012, a[1])
		var cb = Color(0.02, 0.016, 0.012, b[1])
		draw_polygon(PackedVector2Array([Vector2(a[0], 0), Vector2(b[0], 0), Vector2(b[0], H), Vector2(a[0], H)]), PackedColorArray([ca, cb, cb, ca]))

func caja(r: Rect2, fondo := Color(0.063, 0.047, 0.035, 0.95), borde := Color(0.85, 0.71, 0.37, 0.22)):
	draw_rect(r, fondo)
	draw_rect(r, borde, false, 1.0)

func raton() -> Vector2:
	return get_local_mouse_position() / s

func zona(r: Rect2, f: Callable) -> bool:
	zonas.append([r, f])
	return r.has_point(raton())

func clic(pos: Vector2) -> bool:
	var p = pos / s
	for i in range(zonas.size() - 1, -1, -1):
		if zonas[i][0].has_point(p):
			zonas[i][1].call()
			return true
	return capa != ""

# tipo: 0 normal, 1 principal (dorado), 2 rojo, 3 opción elegida, 4 bloqueado
func boton(r: Rect2, t: String, f: Callable, tipo := 0, tam := 18):
	var sobre = false
	if tipo != 4:
		sobre = zona(r, f)
	match tipo:
		2:
			degradado(_r(r), Color("d23f2a") if sobre else Color("b5301f"), Color("86190f") if sobre else Color("6d150f"))
			draw_rect(r, LIT if sobre else Color("e08a5c"), false, 1.0)
		1, 3:
			draw_rect(r, Color(0.88, 0.72, 0.38, 0.2 if sobre else 0.13))
			draw_rect(r, Color("e0b860"), false, 1.0)
		_:
			draw_rect(r, Color(0.88, 0.72, 0.38, 0.08) if sobre else Color(0, 0, 0, 0.25))
			draw_rect(r, Color("e0b860") if sobre else Color(0.85, 0.71, 0.37, 0.32), false, 1.0)
	txt(t, r.get_center().x, r.get_center().y + tam * 0.33, tam, Color(0.6, 0.55, 0.45, 0.6) if tipo == 4 else Color("fff3d2"), negrita, 1)

# opción de menú con la llama de vela al lado
func opcion(x: float, y: float, t: String, f: Callable):
	var r = Rect2(x - 34, y - 27, maxf(230.0, ancho_de(t, 23) + 60), 40)
	var sobre = zona(r, f)
	if sobre:
		var k = 1.0 + 0.12 * sin(juego.tiempo_ui * 9)
		draw_circle(Vector2(x - 18, y - 6), 9 * k, Color(1, 0.55, 0.2, 0.22))
		_llama(Vector2(x - 18, y + 1), 15 * k)
	txt(t, x, y, 23, Color("ffe7b4") if sobre else Color("a89a7c"))

func _llama(p: Vector2, tam: float):
	var w = sin(juego.tiempo_ui * 11 + p.x) * tam * 0.08
	for par in [[1.0, Color("ff7a22")], [0.6, Color("ffd27a")]]:
		var k: float = par[0]
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(tam * 0.3 * k, -tam * 0.2), p + Vector2(tam * 0.16 * k, -tam * 0.55 * k), p + Vector2(w, -tam * k),
			p + Vector2(-tam * 0.17 * k, -tam * 0.52 * k), p + Vector2(-tam * 0.3 * k, -tam * 0.2)]), par[1])

func tecla(x: float, y: float, t: String) -> float:
	var w = maxf(27.0, ancho_de(t, 13, negrita) + 16)
	var r = Rect2(x, y, w, 26)
	draw_rect(r, Color("1c140e"))
	draw_rect(r, BRASS, false, 1.0)
	draw_rect(Rect2(x, y + 24, w, 2), BRASS)
	txt(t, x + w / 2, y + 17, 13, Color("fff0cc"), negrita, 1)
	return w

func nombre_tecla(accion: String) -> String:
	var n = OS.get_keycode_string(juego.TECLAS[accion])
	return {"Shift": "Mayús izq.", "Space": "Espacio"}.get(n, n)

# ---------- dibujo
func _virtual():
	draw_set_transform(Vector2.ZERO, 0, Vector2(s, s))

func _draw():
	var j = juego
	s = maxf(0.5, minf(size.y / 720.0, size.x / 1100.0))
	W = size.x / s
	H = size.y / s
	zonas.clear()
	zonas_cartas.clear()
	_virtual()
	grupo.campos_visibles.call_deferred()
	nombre_nuevo.campo_visible.call_deferred()
	if nombre_nuevo.pendiente():
		zonas.clear()
		_virtual()
		nombre_nuevo.dibujar()
		return
	if j.en_menu():
		if j.opciones.mando and j.modo == "menu":
			pantalla = "elegir"
			clase = mini(j.opciones.sel, D.CLS.size() - 1)
		if j.modo == "cartas":
			_cartas(j)
		elif pantalla == "titulo":
			_titulo(j)
		elif pantalla == "grupo":
			grupo.dibujar()
		else:
			_elegir_clase(j)
	elif not j.P.is_empty() and j.cine.activo():
		_cine(j)
		if j.modo == "pausa":
			_pausa(j)
	elif not j.P.is_empty():
		_juego(j)
		_virtual()
		match j.modo:
			"cartas":
				_cartas(j)
			"pausa":
				_pausa(j)
			"fin":
				_fin(j)
	if capa != "":
		_virtual()
		zonas.clear()
		if capa == "historia":
			_historia()
		elif capa == "manual":
			MENUS.manual(self, j)
		else:
			_ayuda(j)

# franjas de cine, fundido y rótulo
func _cine(j):
	var c: Dictionary = j.cine.c
	var entra := clampf(c.t / 0.6, 0.0, 1.0)
	# viñeta
	for k in 6:
		var m := 10.0 + k * 16.0
		draw_rect(Rect2(m / 2, m / 2, W - m, H - m), Color(0, 0, 0, 0.11 * entra * (1.0 - k / 6.0)), false, 18.0)
	var blanco: float = j.cine.blanco()
	if blanco > 0:
		draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.92, 0.8, blanco))
	var negro: float = j.cine.negro()
	if negro > 0:
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, negro))
	var alto := H * 0.11 * (1.0 - pow(1.0 - entra, 3.0))
	draw_rect(Rect2(0, 0, W, alto), Color.BLACK)
	draw_rect(Rect2(0, H - alto, W, alto), Color.BLACK)
	draw_line(Vector2(0, alto), Vector2(W, alto), Color(0.79, 0.64, 0.35, 0.55 * entra), 1.0)
	draw_line(Vector2(0, H - alto), Vector2(W, H - alto), Color(0.79, 0.64, 0.35, 0.55 * entra), 1.0)
	if c.get("cartel", false):
		var u: float = c.t - c.t_cartel
		var a := clampf(u / 0.35, 0.0, 1.0)
		var y := H * 0.72
		var sombra := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.7 * a), Color(0, 0, 0, 0)])
		for lado in [-1, 1]:
			draw_polygon(PackedVector2Array([Vector2(W / 2 + lado * 520, y - 70), Vector2(W / 2, y - 70), Vector2(W / 2 + lado * 520, y + 70)]), sombra)
		draw_rect(Rect2(W / 2 - 260, y - 62, 520, 124), Color(0, 0, 0, 0.35 * a))
		var tam := int(lerpf(96.0, 66.0, 1.0 - pow(1.0 - a, 3.0)))
		txt(c.nombre, W / 2 + 3, y + 3, tam, Color(0.25, 0.02, 0.0, a), titulo, 1)
		txt(c.nombre, W / 2, y, tam, Color(1.0, 0.89, 0.66, a), titulo, 1)
		var largo := 300.0 * clampf((u - 0.15) / 0.6, 0.0, 1.0)
		if largo > 1:
			draw_line(Vector2(W / 2 - largo, y + 18), Vector2(W / 2 + largo, y + 18), Color(0.79, 0.64, 0.35, a), 1.5)
			var r := Vector2(W / 2, y + 18)
			draw_colored_polygon(PackedVector2Array([r + Vector2(0, -6), r + Vector2(7, 0), r + Vector2(0, 6), r + Vector2(-7, 0)]), Color(0.93, 0.76, 0.4, a))
		var letras := int(maxf(0.0, u - 0.5) * 45.0)
		if letras > 0:
			txt(str(c.lore).substr(0, letras), W / 2, y + 46, 20, Color("d9cdb0"), null, 1)
	txt("Pulsa cualquier tecla para saltar", W - 24, H - 18, 12, Color("8a7a5a"), null, 2)

# ---------- título
func _titulo(j):
	_velo_lateral([[0.0, 0.86], [W * 0.34, 0.5], [W * 0.62, 0.0]])
	var ver := str(ProjectSettings.get_setting("application/config/version", ""))
	txt("Versión %s" % ver if ver != "" else "Versión de desarrollo", W - 24, 38, 18, Color("c8b47f"), negrita, 2)
	txt("Viledepths", 62, 134, 116, WAX, titulo)
	draw_line(Vector2(66, 254), Vector2(66, 286 + 44 * 5), Color(0.85, 0.71, 0.37, 0.22), 1.0)
	var ops := []
	if j.meta.hay_partida():
		ops.append(["Continuar", func(): j.meta.continuar()])
	ops.append(["Nueva partida", func():
		j.opciones.probando = false
		pantalla = "elegir"])
	ops.append(["Jugar con amigos", func():
		j.opciones.probando = false
		pantalla = "grupo"])
	ops.append(["Probar armas", func():
		j.coop.salir()
		j.opciones.probando = true
		pantalla = "elegir"])
	ops.append(["Opciones", func(): j.opciones.menu()])
	ops.append(["Salir del juego", func():
		j.coop.salir()
		j.get_tree().quit()])
	var y = 286.0
	for o in ops:
		opcion(105, y, o[0], o[1])
		y += 44
	# reliquias y logros, en su propio apartado
	draw_line(Vector2(66, 564), Vector2(420, 564), Color(0.85, 0.71, 0.37, 0.22), 1.0)
	boton(Rect2(66, 580, 170, 44), "Reliquias", j.menu_reliquias, 0, 20)
	boton(Rect2(250, 580, 170, 44), "Logros", j.menu_logros, 0, 20)
	txt("Nueve plantas hasta el Rey. Después, ninguna es la última.", 64, H - 36, 15, DIM)
	var t1 = "Un juego de Rubén Samper"
	var t2 = "© 2026 · github.com/RubenSamper/Viledepths-V2"
	var w = maxf(ancho_de(t1, 13), ancho_de(t2, 11)) + 24
	var r = Rect2(W - w - 18, H - 58, w, 44)
	var sobre := zona(r, func(): OS.shell_open("https://github.com/RubenSamper/Viledepths-V2"))
	caja(r, Color(0.12, 0.085, 0.05, 0.85) if sobre else Color(0.04, 0.027, 0.02, 0.6))
	txt(t1, r.position.x + 12, r.position.y + 19, 13, Color("d9cdb0"))
	txt(t2, r.position.x + 12, r.position.y + 35, 11, Color("8a7a5a"))

# ---------- quién baja esta noche (minimalista: solo lo necesario; el detalle, al pasar el ratón)
const X0 := 64.0

# botón de solo texto con subrayado cuando está elegido
func _pestana(x: float, y: float, t: String, elegida: bool, f: Callable, tam := 18) -> float:
	var w := ancho_de(t, tam, negrita)
	var sobre := zona(Rect2(x - 6, y - tam - 2, w + 12, tam + 14), f)
	txt(t, x, y, tam, LIT if elegida else (WAX if sobre else Color("8f8369")), negrita)
	if elegida:
		draw_rect(Rect2(x, y + 7, w, 2), LIT)
	return w

# burbuja de ayuda junto al ratón
func _nota(t: String):
	var ancho := minf(340.0, ancho_de(t, 14) + 26)
	var filas := maxi(1, _lineas(t, ancho - 24, 14))
	var p := raton() + Vector2(18, -12)
	var r := Rect2(minf(p.x, W - ancho - 10), minf(p.y, H - filas * 19 - 26), ancho, filas * 19 + 16)
	draw_rect(r, Color(0.06, 0.045, 0.032, 0.97))
	draw_rect(r, BRASS, false, 1.0)
	parrafo(t, r.position.x + 12, r.position.y + 21, ancho - 24, 14, Color("e4d8bc"), 1.3)

func _elegir_clase(j):
	_velo_lateral([[0.0, 0.9], [380.0, 0.72], [640.0, 0.0]])
	var C = D.CLS[clase]
	var nota := ""
	# clases: cinco iconos
	for i in D.CLS.size():
		var c := Vector2(X0 + 24 + i * 70, 62)
		var sobre := zona(Rect2(c.x - 30, c.y - 30, 60, 60), func(): clase = i)
		ico("cl%d" % i, c, 40 if i == clase else 32, Color(Color(D.CLS[i].col), 1.0 if i == clase else (0.8 if sobre else 0.4)))
		if i == clase:
			draw_rect(Rect2(c.x - 18, c.y + 28, 36, 2), LIT)
		elif sobre:
			nota = D.CLS[i].n
	txt(C.n, X0, 146, 40, WAX, titulo)
	var y := 174.0
	y += parrafo(C.d, X0, y, 360, 15, Color("b8ab8c"), 1.3)
	# cada clase enseña lo que gastan sus armas: maná, aguante o los dos
	var armas_ := []
	for k in C.w:
		armas_.append(k)
	for k in D.WP:
		if int(D.WP[k].get("c", -1)) == clase and not armas_.has(k):
			armas_.append(k)
	var usa_mana := false
	var usa_aguante := false
	for k in armas_:
		if D.WP[k].get("mana", 0.0) > 0:
			usa_mana = true
		else:
			usa_aguante = true
	var barras := [["Vida", C.hp / 140.0, str(int(C.hp)), Color("c8342a")]]
	if usa_mana:
		barras.append(["Maná", C.mp / 120.0, str(int(C.mp)), Color("4a8ae0")])
	if usa_aguante:
		barras.append(["Aguante", C.st / 130.0, str(int(C.st)), Color("9fb454")])
	barras.append(["Velocidad", (C.sp - 4.0) / 3.6, ("%.1f" % C.sp).replace(".", ","), Color("cdb878")])
	y += 16
	for b in barras:
		txt(b[0], X0, y, 14, Color("9c9076"))
		draw_rect(Rect2(X0 + 84, y - 6, 220, 3), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(X0 + 84, y - 6, 220 * clampf(b[1], 0.05, 1.0), 3), b[3])
		txt(b[2], X0 + 350, y, 14, WAX, negrita, 2)
		y += 22
	# habilidad de clase
	y += 26
	ico("a%d" % clase, Vector2(X0 + 14, y - 7), 30, Color("d9b45f"))
	txt(C.ab.n, X0 + 40, y, 22, WAX, titulo)
	parrafo(C.ab.d, X0, y + 26, 360, 14, Color("b8ab8c"), 1.3)
	# armas: solo iconos; las dos con las que empieza van subrayadas
	arma_sobre = ""
	var paso := minf(52.0, 364.0 / armas_.size())
	for i in armas_.size():
		var k: String = armas_[i]
		var c := Vector2(X0 + 17 + i * paso, 492)
		var propia: int = C.w.find(k)
		var encima := Rect2(c.x - paso / 2, c.y - 24, paso, 48).has_point(raton())
		if encima:
			arma_sobre = k
		ico("w_" + k, c, 30 if encima else 26, LIT if encima else (WAX if propia >= 0 else Color("7f745d")))
		if propia >= 0:
			draw_rect(Rect2(c.x - 11, c.y + 19, 22, 2), BRASS)
	var pie: String = D.WP[arma_sobre].n if arma_sobre != "" else " · ".join(C.w.map(func(k): return D.WP[k].n))
	txt(pie, X0, 533, 14, WAX if arma_sobre != "" else Color("9c9076"))
	# modo
	var x := X0
	for m in [["Vigilia", false, "Bajas planta a planta, sala a sala."], ["Horda", true, "Oleadas en un solo campo de batalla."]]:
		var w := _pestana(x, 577, m[0], j.modo_horda == m[1], func(): j.modo_horda = m[1])
		if Rect2(x - 6, 557, w + 12, 32).has_point(raton()):
			nota = m[2]
		x += w + 24
	# dificultad: flechas a los lados del nombre
	var maxd: int = j.meta.dificultad_max()
	j.dif = mini(j.dif, maxd)
	var F = D.DIFS[j.dif]
	var centro := X0 + 250
	for paso_ in [-1, 1]:
		var p := Vector2(centro + paso_ * 70, 571)
		var libre: bool = j.dif + paso_ >= 0 and j.dif + paso_ <= maxd
		var r := Rect2(p.x - 16, p.y - 16, 32, 32)
		var sobre := r.has_point(raton())
		if libre:
			zona(r, func(): j.dif += paso_)
		draw_polyline(PackedVector2Array([p + Vector2(-4 * paso_, -7), p + Vector2(4 * paso_, 0), p + Vector2(-4 * paso_, 7)]),
			(LIT if sobre else WAX) if libre else Color(0.55, 0.48, 0.34, 0.3), 2.0)
		if sobre and not libre and j.dif + paso_ < D.DIFS.size() and j.dif + paso_ >= 0:
			nota = "%s: todavía bloqueada." % D.DIFS[j.dif + paso_].n
	txt(F.n, centro, 577, 20, WAX, titulo, 1)
	if Rect2(centro - 52, 555, 104, 32).has_point(raton()):
		nota = "%s. %s, %+d %% de daño enemigo, recompensa ×%s, cantidad de enemigos ×%s." % [F.d,
			"enemigos de tu nivel" if int(F.lv) == 0 else "enemigos %d niveles por encima" % int(F.lv), roundi((F.dm - 1.0) * 100), str(F.r), str(F.b)]
	_selector_aspecto(j)
	var invitado: bool = j.coop.invitado()
	var espera: bool = invitado and j.coop.mundo() == null
	boton(Rect2(X0, 620, 220, 54), ("Esperando…" if espera else "Unirse a la partida") if invitado else "Descender", descender, 4 if espera else 1, 22)
	if j.coop.red.on:
		txt("Sala %s · %s" % [j.coop.red.codigo, "esperando a que el anfitrión descienda" if espera else "%d en la sala" % (j.coop.red.pares.size() + 1)], X0, 696, 15, Color("8dffb0"))
	var volver := zona(Rect2(X0 + 244, 630, 80, 34), func():
		pantalla = "titulo"
		j.opciones.probando = false)
	txt("Volver", X0 + 254, 653, 17, WAX if volver else Color("8f8369"), negrita)
	if arma_sobre != "":
		ficha_arma(arma_sobre, raton() + Vector2(22, -10))
	elif nota != "":
		_nota(nota)

# color de piel y de traje: una barra bajo el personaje, con flechas para pasar de color
const PIEL_ORIGINAL := Color("1c130e")
const TRAJE_ORIGINAL := ["8c2a22", "2f5a34", "5c1414", "5a4636", "3a2058"]

func _selector_aspecto(j):
	var v: Array = Aspecto.de(j.meta, clase)
	var listas := [["Piel", Aspecto.PIELES, PIEL_ORIGINAL], ["Traje", Aspecto.TRAJES, Color(TRAJE_ORIGINAL[clase])]]
	var cx := W / 2.0 + 346.0   # donde posa la figura
	var r := Rect2(cx - 170, H - 64, 340, 42)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.035, 0.025, 0.018, 0.82)
	fondo.set_corner_radius_all(21)
	fondo.set_border_width_all(1)
	fondo.border_color = Color(0.79, 0.64, 0.35, 0.35)
	draw_style_box(fondo, r)
	draw_line(Vector2(cx, r.position.y + 11), Vector2(cx, r.end.y - 11), Color(0.79, 0.64, 0.35, 0.3), 1.0)
	var y := r.get_center().y
	for f in 2:
		var x := r.position.x + f * 170.0
		var total: int = listas[f][1].size()
		txt(listas[f][0], x + 22, y + 5, 16, WAX, titulo)
		for paso in [-1, 1]:
			var p := Vector2(x + 112 + paso * 30, y)
			var sobre := zona(Rect2(p.x - 14, p.y - 16, 28, 32), func(): Aspecto.poner(j.meta, clase, f, posmod(v[f] + paso, total)))
			draw_polyline(PackedVector2Array([p + Vector2(-3 * paso, -6), p + Vector2(3 * paso, 0), p + Vector2(-3 * paso, 6)]), LIT if sobre else Color("9c9076"), 2.0, true)
		var centro := Vector2(x + 112, y)
		zona(Rect2(centro.x - 13, y - 16, 26, 32), func(): Aspecto.poner(j.meta, clase, f, posmod(v[f] + 1, total)))
		var tono = listas[f][1][v[f]]
		draw_circle(centro, 11.0, listas[f][2] if tono == null else tono, true, -1.0, true)
		draw_arc(centro, 11.0, 0, TAU, 32, Color(1, 0.93, 0.75, 0.55), 1.0, true)

# ficha emergente con lo que hace un arma
func ficha_arma(k: String, p: Vector2):
	var d: Dictionary = D.WP[k]
	var e: String = d.get("e", "")
	var i := e.findn("Clic derecho:")
	var basico := (e.substr(0, i) if i >= 0 else e).strip_edges()
	var derecho: String = PANEL_C._derecho(null, k, d)
	var ancho := 390.0
	var dano := "Daño %d  ·  cada %s s" % [int(d.dmg), ("%.2f" % d.rate).replace(".", ",")]
	if d.get("mana", 0):
		dano += "  ·  %d de maná" % int(d.mana)
	elif d.get("st", 0):
		dano += "  ·  %d de aguante" % int(d.st)
	var alto := 96.0 + (_lineas(basico, ancho - 30, 15) + _lineas(derecho, ancho - 30, 14)) * 20.0 + 22.0
	var r := Rect2(minf(p.x, W - ancho - 10), clampf(p.y, 10.0, H - alto - 10), ancho, alto)
	degradado(_r(r), Color("2f251d"), Color("14100e"))
	draw_rect(r, LIT, false, 1.5)
	ico("w_" + k, r.position + Vector2(34, 36), 42, LIT)
	txt(d.n, r.position.x + 64, r.position.y + 32, 22, WAX, titulo)
	txt(dano, r.position.x + 64, r.position.y + 52, 13, Color("c4a870"))
	var y := r.position.y + 84
	y += parrafo(basico, r.position.x + 15, y, ancho - 30, 15, Color("d9cdb0"), 1.3) + 14
	txt("Clic derecho", r.position.x + 15, y, 15, LIT, negrita)
	parrafo(derecho, r.position.x + 15, y + 19, ancho - 30, 14, DIM, 1.3)

func _lineas(t: String, ancho: float, tam: int) -> int:
	return ceili(ancho_de(t, tam) * 1.08 / ancho)

func descender():
	var j = juego
	if j.coop.invitado():
		_entrar_en_partida(j)
		return
	if j.opciones.probando:
		j.opciones.empezar_practica()
		j.opciones.probando = false
	var primera = not j.meta.d.get("guia", false) and not j.opciones.activa
	j.nueva_partida(clase)
	if j.opciones.activa:
		j.opciones.armeria()
	elif primera:
		abrir("historia")
	if not j.opciones.activa:
		j.cine.entrada()

# invitado: entra en la planta en la que está el anfitrión; quien llega tarde se pone al nivel del grupo
func _entrar_en_partida(j):
	var w = j.coop.mundo()
	if not j.coop.activo() or w == null:
		return
	j.dif = int(w.d)
	j.modo_horda = w.hz is Array
	j.meta.unirse_con_guardado(clase, int(w.r))
	j.coop.unirse_al_mundo()
	var f := int(w.f)
	var niveles: Array = j.coop.red.pares.values().filter(func(q): return q.has("p")).map(func(q): return int(q.lv))
	var media := 1
	if not niveles.is_empty():
		media = maxi(1, roundi(niveles.reduce(func(a, b): return a + b, 0) / float(niveles.size())))
	if f > 1 or media > 2:
		j.P.lv = media
		j.P.lvQ = media - 1
		for arma in j.P.w:
			arma.lvl = maxi(1, roundi(f * 0.85))
			arma.r = 1 if f > 4 else 0
		j._recalc()
		j.P.hp = j.S.hp
	j.cine.entrada()

# ---------- historia y ayuda
func abrir(cual: String):
	if capa == "":
		vuelve = juego.modo
	capa = cual
	juego.modo = "intro"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func avanzar():
	var j = juego
	if capa == "historia":
		capa = "ayuda"
		return
	capa = ""
	j.modo = vuelve
	if vuelve == "play":
		j.meta.d.guia = true
		j.meta.escribir()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _historia():
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.015, 0.008, 0.88))
	var r = Rect2(W / 2 - 320, H / 2 - 204, 640, 410)
	caja(r)
	txt("La Vigilia", r.position.x + 35, r.position.y + 61, 34, Color("ffe7b4"), titulo)
	var y = r.position.y + 100
	for p in HISTORIA:
		y += parrafo(p, r.position.x + 35, y, 570, 15, Color("e4d8bc"), 1.7) + 14
	boton(Rect2(r.position.x + 35, r.end.y - 72, 156, 52), "Descender", avanzar, 2, 20)

func _ayuda(j):
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.015, 0.008, 0.82))
	var r = Rect2(W / 2 - 460, H / 2 - 289, 920, 578)
	caja(r)
	var x0 = r.position.x + 33
	txt("Antes de bajar", x0, r.position.y + 76, 44, WAX, titulo)
	var mover := []
	for a in ["fwd", "left", "back", "right"]:
		mover.append(OS.get_keycode_string(j.TECLAS[a]))
	var cols = [["Moverte", [[mover, "Andar"], [["Ratón"], "Mirar y apuntar"], [[nombre_tecla("jump")], "Saltar"], [[nombre_tecla("dash")], "Esquivar: no recibes daño mientras dura"]]],
		["Luchar", [[["Clic izq."], "Atacar o lanzar el hechizo"], [["Clic der."], "Escudo, golpe especial o curarte"], [[nombre_tecla("ab")], "Habilidad de tu clase"], [[nombre_tecla("ulti")], "Tu ulti, si tienes una"], [[nombre_tecla("swap")], "Cambiar de arma"], [[nombre_tecla("flask")], "Beber un frasco: te cura"]]],
		["Lo demás", [[[nombre_tecla("use")], "Usar el altar, los cofres o el mercader"], [["C"], "Ver tus estadísticas y tu equipo"], [["1", "2", "3"], "Elegir una carta"], [["M"], "Mapa grande"], [["Esc", "P"], "Pausa"]]]]
	for i in 3:
		var x = x0 + i * 294
		txt(cols[i][0], x, r.position.y + 116, 18, LIT, titulo)
		var y = r.position.y + 128
		for f in cols[i][1]:
			var px = x
			for t in f[0]:
				px += tecla(px, y, t) + 4
			var alto = parrafo(f[1], maxf(px + 8, x + 138), y + 16, 140, 13, Color("d9cdb0"), 1.45)
			y += maxf(34.0, alto + 8)
	draw_line(Vector2(x0, r.position.y + 353), Vector2(r.end.x - 33, r.position.y + 353), Color("6b5330"), 1.0)
	txt("Modo Horda" if j.modo_horda else "Modo Vigilia", x0, r.position.y + 382, 18, LIT, titulo)
	parrafo("Aguanta las oleadas en el campo de batalla. Cada vez que subes de nivel eliges un don." if j.modo_horda else
		"Empiezas junto al altar. Cuando entras en una sala, se cierra y salen enemigos: mátalos a todos para abrirla. Limpia la planta y baja por el pozo. Cada vez que subes de nivel eliges un don.",
		x0, r.position.y + 413, 854, 15, DIM, 1.7)
	txt("Puedes cambiar las teclas en Opciones.", x0, r.position.y + 477, 12, Color("d9cdb0"))
	boton(Rect2(x0, r.end.y - 85, 230, 52), "Entendido, a jugar" if vuelve == "play" else "Volver", avanzar, 1, 20)
	boton(Rect2(x0 + 250, r.end.y - 85, 230, 52), "Todas las reglas", func():
		pagina = 0
		capa = "manual", 0, 20)

# ---------- pausa y final
func _pausa(j):
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.016, 0.012, 0.82))
	var cx = W / 2
	txt("Pausa", cx, H / 2 - 170, 58, WAX, titulo, 1)
	var ops = [["Seguir", func():
		j.modo = "play"
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED],
		["Opciones", func(): j.opciones.menu()]]
	if j.opciones.activa:
		ops.append(["Probar armas", func():
			j.modo = "play"
			j.opciones.armeria()])
	ops.append(["Guardar y salir", func():
		j.meta.guardar()
		j.coop.salir()
		pantalla = "titulo"
		j.modo = "menu"])
	txt("Planta %d · %s" % [j.planta, j.F.nombre], cx, H / 2 - 132, 17, DIM, null, 1)
	var y = H / 2 - 100
	for o in ops:
		boton(Rect2(cx - 150, y, 300, 46), o[0], o[1], 0, 21)
		y += 58
	txt("Ceniza %d · Cirios %d" % [j.P.ash, j.vidas], cx, y + 22, 15, DIM, null, 1)
	txt("Esc para seguir", cx, y + 46, 13, Color("8a7a5a"), null, 1)

func _fin(j):
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.012, 0.01, 0.86))
	var r = Rect2(W / 2 - 300, H / 2 - 220, 600, 440)
	caja(r)
	var cx = W / 2
	ico("tumba", Vector2(cx, r.position.y + 80), 88, Color("c8503c"))
	txt("Se apagó el último cirio", cx, r.position.y + 175, 42, WAX, titulo, 1)
	var datos = [["puerta", str(j.planta), "planta"], ["corona", str(j.P.lv), "nivel"], ["s_kill", str(j.P.kills), "bajas"], ["hueso", str(j.huesos_ganados), "huesos"]]
	for i in datos.size():
		var x = cx + (i - 1.5) * 110
		ico(datos[i][0], Vector2(x, r.position.y + 232), 30, Color("d9b45f"))
		txt(datos[i][1], x, r.position.y + 280, 26, WAX, negrita, 1)
		txt(datos[i][2], x, r.position.y + 302, 14, DIM, null, 1)
	boton(Rect2(cx - 110, r.end.y - 80, 220, 52), "Volver al título", func():
		j.coop.salir()
		pantalla = "titulo"
		j.modo = "menu", 2, 20)

# foto del modelo 3D del arma, puesta en diagonal; las que no tienen modelo se quedan con su icono
var _fotos := {}

func _foto_arma(icono: String, centro: Vector2, tam: float, a: float) -> bool:
	if not icono.begins_with("w_"):
		return false
	var b := icono.substr(2)
	if not _fotos.has(b):
		_fotos[b] = _fotografiar(b)
	if _fotos[b] == null:
		return false
	draw_texture_rect(_fotos[b].get_texture(), Rect2(centro - Vector2.ONE * tam / 2, Vector2.ONE * tam), false, Color(1, 1, 1, a))
	return true

func _fotografiar(b: String):
	var m = juego.manos
	if m == null or not m.datos.armas.has(b):
		return null
	var v := SubViewport.new()
	v.size = Vector2i(192, 192)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var malla: ArrayMesh = m._guardada("arma:" + b, m.datos.armas[b])
	var caja_m := malla.get_aabb()
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.55
	mat.metallic = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	# el lado largo, de pie y luego inclinado
	var t := caja_m.size
	var de_pie := Basis.IDENTITY
	if t.z >= t.y and t.z >= t.x:
		de_pie = Basis(Vector3.RIGHT, -PI / 2)
	elif t.x >= t.y:
		de_pie = Basis(Vector3.BACK, PI / 2)
	var base := Basis(Vector3.BACK, -0.75) * Basis(Vector3.UP, 0.7) * de_pie
	mi.transform = Transform3D(base, -(base * caja_m.get_center()))
	v.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var caja_g: AABB = mi.transform * caja_m
	cam.size = maxf(caja_g.size.x, caja_g.size.y) * 1.08
	cam.position = Vector3(0, 0, 10)
	v.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	cam.environment = env
	for luz in [[Vector3(-0.7, 0.6, 0), Color("fff0dd"), 1.6], [Vector3(0.2, -2.3, 0), Color("88aaff"), 0.9]]:
		var l := DirectionalLight3D.new()
		l.rotation = luz[0]
		l.light_color = luz[1]
		l.light_energy = luz[2]
		v.add_child(l)
	return v

# ---------- cartas (dones, botín, mercader, menús)
func _cartas(j):
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.012, 0.008, 0.62))
	var X: Dictionary = j.cartas_extra
	var tipo: String = X.get("tipo", "")
	if tipo == "armeria":
		MENUS.armeria(self, j)
		return
	var info: Dictionary = X.get("info", {})
	match tipo:
		"opciones":
			MENUS.opciones(self, j)
			return
		"teclas":
			MENUS.teclas(self, j)
			return
		"reliquias":
			MENUS.reliquias(self, j)
			return
		"logros":
			MENUS.logros(self, j)
			return
	var n: int = j.cartas.size()
	var cols = clampi(n, 1, 3) if n <= 6 else (3 if n <= 12 else 4)
	var filas = ceili(n / float(cols))
	var bw = minf(W * 0.94, 940.0 if n <= 12 else 1180.0)
	var sub_alto = 0.0 if j.cartas_sub == "" else 22.0 * (j.cartas_sub.count("\n") + 1 + int(ancho_de(j.cartas_sub, 16) / (bw - 80)))
	var info_alto = 0.0
	if not info.is_empty():
		info_alto = 50.0 + 20.0 * ceili(ancho_de(info.d, 15) / (bw - 190))
	var botones := []  # [tecla, texto, acción, activo]
	if tipo == "boon":
		var q = j.botin.cambios_quedan()
		botones.append(["T", "Cambiar las cartas (te quedan %d en esta planta)" % q if q > 0 else "Sin más cambios en esta planta", j.botin.recambiar, q > 0])
	if tipo == "tienda":
		botones.append([nombre_tecla("use"), "Cerrar la tienda", j.salir_cartas, true])
	elif j.cartas_cerrable:
		botones.append(["Esc" if tipo == "" else nombre_tecla("use"), "Volver" if tipo == "" else "Cerrar", j.salir_cartas, true])
	elif tipo != "fin":
		botones.append(["V", "Ocultar para mirar tu equipo; vuelve con V", j.ocultar_cartas, true])
	var extra = info_alto + 46.0 * botones.size()
	var alto = clampf((H - 130 - sub_alto - extra) / maxi(1, filas), 40.0, 190.0)
	var bh = minf(H - 12, 96 + sub_alto + extra + filas * alto)
	var r = Rect2(W / 2 - bw / 2, H / 2 - bh / 2, bw, bh)
	degradado(_r(r), Color("2b221c"), Color("161211"))
	draw_rect(r, Color(0.56, 0.46, 0.3, 0.6), false, 2.0)
	draw_rect(r.grow(-5), Color(0.56, 0.46, 0.3, 0.25), false, 1.0)
	txt(j.cartas_titulo, W / 2, r.position.y + 48, 36, Color("c8b47f"), titulo, 1)
	draw_line(Vector2(r.position.x + 30, r.position.y + 62), Vector2(r.end.x - 30, r.position.y + 62), Color(0.67, 0.55, 0.32, 0.28), 1.0)
	if j.cartas_sub != "":
		parrafo(j.cartas_sub, r.position.x + 40, r.position.y + 86, bw - 80, 16, Color("b1a182"), 1.35, null, 1)
	var y0 = r.position.y + 76 + sub_alto
	if not info.is_empty():
		var q = Rect2(r.position.x + 40, y0, bw - 80, info_alto - 10)
		caja(q, Color(0, 0, 0, 0.3), Color(info.c, 0.45))
		if not _foto_arma(info.i, Vector2(q.position.x + 36, q.get_center().y), 66, 1.0):
			ico(info.i, Vector2(q.position.x + 36, q.get_center().y), 60, info.c)
		txt(info.t, q.position.x + 74, q.position.y + 22, 19, info.c, titulo)
		parrafo(info.d, q.position.x + 74, q.position.y + 42, q.size.x - 90, 15, Color("c2b393"), 1.3)
		y0 += info_alto
	var cw = (bw - 40 - 12 * (cols - 1)) / cols
	for i in n:
		var o = j.cartas[i]
		var c = Rect2(r.position.x + 20 + (i % cols) * (cw + 12), y0 + (i / cols) * alto, cw, alto - 10)
		zonas_cartas.append(Rect2(c.position * s, c.size * s))
		var sobre = (c.has_point(raton()) and not o.x) or (j.opciones.mando and i == j.opciones.sel)
		if sobre:
			c.position.y -= 3
		var borde = Color(o.c)
		# cada carta, teñida de su color
		var tinte := 0.05 if o.x else (0.42 if sobre else 0.27)
		degradado(_r(c), Color("322a25").lerp(borde, tinte), Color("1d1816"))
		draw_rect(c, Color(borde, 0.25 if o.x else 0.75), false, 2.0)
		draw_rect(Rect2(c.position, Vector2(c.size.x, 6)), Color(borde, 0.3 if o.x else 1.0))
		if sobre:
			draw_rect(c.grow(3), borde.lightened(0.25), false, 3.0)
		var a = 0.4 if o.x else 1.0
		if i < 9:
			tecla_chica(c.position.x + 6, c.position.y + 8, str(i + 1), a)
		var icono: String = o.get("i", "")
		if icono == "":
			icono = _nombres.get(o.n, "")
		var chip: String = o.get("v", "")
		var fondo = c.end.y - (28 if chip != "" else 4)
		var ty = c.position.y + 24
		icono = {"filo": "tajo", "desangrar": "w_hoz"}.get(icono, icono)
		if icono != "" and alto >= 150:
			# imagen grande en su medallón
			var centro := Vector2(c.get_center().x, c.position.y + 46)
			draw_circle(centro, 37, Color(0.05, 0.04, 0.035).lerp(borde, 0.22 * a))
			draw_arc(centro, 37, 0, TAU, 48, Color(borde, a), 3.0, true)
			if not _foto_arma(icono, centro, 70, a):
				ico(icono, centro, 54, Color(borde.lightened(0.35), a))
			ty = c.position.y + 102
		elif icono != "":
			if not _foto_arma(icono, Vector2(c.end.x - 24, c.position.y + 26), 42, a):
				ico(icono, Vector2(c.end.x - 20, c.position.y + 20), 28, Color(borde.lightened(0.25), a))
		var tam = 19 if cw > 250 else 16
		var th = parrafo(o.n, c.position.x + 24, ty, c.size.x - 48, tam, Color(borde, a), 1.1, titulo, 1)
		var resto = fondo - (ty + th)
		if resto > 10:
			var tp = 14
			while tp > 10 and ceili(ancho_de(o.d, tp) / (c.size.x - 24)) * tp * 1.25 > resto:
				tp -= 1
			parrafo(o.d, c.position.x + 12, ty + th + 2, c.size.x - 24, tp, Color(0.69, 0.63, 0.52, a), 1.25, null, 1)
		if chip != "":
			var ew = ancho_de(chip, 14, negrita) + 20
			caja(Rect2(c.get_center().x - ew / 2, c.end.y - 25, ew, 20), Color(Color.BLACK.lerp(borde, 0.25), 0.8), Color(borde, 0.8 * a))
			txt(chip, c.get_center().x, c.end.y - 10, 14, Color(0.93, 0.82, 0.55, a), negrita, 1)
	var by = y0 + filas * alto
	for b in botones:
		var tw = ancho_de(b[1], 17) + ancho_de(b[0], 14, negrita) + 62
		var q = Rect2(W / 2 - tw / 2, by, tw, 36)
		var sobre = b[3] and zona(q, b[2])
		degradado(_r(q), Color("5c4625") if sobre else Color("493922"), Color("3d2f1c") if sobre else Color("30261b"))
		draw_rect(q, Color("80683f"), false, 1.0)
		var kx = tecla_chica(q.position.x + 10, q.position.y + 8, b[0], 1.0 if b[3] else 0.4)
		txt(b[1], q.position.x + kx + 22, q.position.y + 24, 17, Color("d0bf96") if b[3] else Color("7d735c"))
		by += 46

# habilidad del Cazador: la pantalla se oscurece mientras está en las sombras
var sombra_k := 0.0
func _sombras(j, dt: float):
	var P = j.P
	sombra_k = move_toward(sombra_k, 1.0 if P.sombra > 0 and not P.down else 0.0, dt * 3.5)
	if sombra_k <= 0:
		return
	var negro := Color(0.0, 0.015, 0.012)
	draw_rect(Rect2(0, 0, W, H), Color(negro, 0.42 * sombra_k))
	# bordes casi negros que laten
	var late := 1.0 + 0.06 * sin(j.tiempo * 4.0)
	var fuerte := Color(negro, 0.88 * sombra_k)
	var nada := Color(negro, 0.0)
	var bx: float = W * 0.32 * late
	var by: float = H * 0.36 * late
	_banda([Vector2(0, 0), Vector2(bx, 0), Vector2(bx, H), Vector2(0, H)], [fuerte, nada, nada, fuerte])
	_banda([Vector2(W - bx, 0), Vector2(W, 0), Vector2(W, H), Vector2(W - bx, H)], [nada, fuerte, fuerte, nada])
	_banda([Vector2(0, 0), Vector2(W, 0), Vector2(W, by), Vector2(0, by)], [fuerte, fuerte, nada, nada])
	_banda([Vector2(0, H - by), Vector2(W, H - by), Vector2(W, H), Vector2(0, H)], [nada, nada, fuerte, fuerte])
	# al activarla, la capa se cierra sobre los ojos y se vuelve a abrir
	if P.sombraA > 0:
		var c: float = sin(PI * (1.0 - P.sombraA / j.SOMBRA_ANIM))
		var alto: float = H * 0.5 * pow(maxf(c, 0.0), 2.0)
		if alto > 1:
			draw_rect(Rect2(0, 0, W, alto), Color(negro, 0.96))
			draw_rect(Rect2(0, H - alto, W, alto), Color(negro, 0.96))

func _banda(p: Array, c: Array):
	draw_polygon(PackedVector2Array(p), PackedColorArray(c))

# tecla pequeña dibujada; devuelve su ancho
func tecla_chica(x: float, y: float, t: String, a := 1.0) -> float:
	var w = maxf(20.0, ancho_de(t, 14, negrita) + 10)
	caja(Rect2(x, y, w, 20), Color(0.05, 0.04, 0.03, 0.8 * a), Color(0.85, 0.71, 0.37, 0.55 * a))
	txt(t, x + w / 2, y + 15, 14, Color(0.93, 0.84, 0.6, a), negrita, 1)
	return w

# ---------- durante la partida
func _juego(j):
	var P = j.P
	var S = j.S
	var dt = get_process_delta_time()
	_sombras(j, dt)
	_llamas_encima(j)
	_cuenta_ladron(j)
	_enemigos(j)
	if j.modo == "play" and not P.down:
		_mira(P)
	_retrato(j, P, S, dt)
	_habilidades(j, P, S)
	_planta(j)
	_minimapa(j)
	grupo.juego()
	if j.modo == "play":
		var u = j.botin.usable()
		var t: String = u.t if not u.is_empty() else ""
		if t != "":
			var x = W / 2 - (ancho_de(t, 24, negrita) + 40) / 2
			tecla(x, H * 0.66 - 19, nombre_tecla("use"))
			txt(t, x + 40, H * 0.66, 24, LIT, negrita)
	for q in [[P.guard, "Protegida", "ffe08a"], [P.coraza, "Armadura pétrea", "c9b894"], [P.sombra, "Sombra", "7fe8a8"], [P.furia, "Furia", "ff9a50"]]:
		if q[0] > 0:
			txt("%s %d s" % [q[1], ceili(q[0])], W / 2, H * 0.72, 26, Color(q[2]), titulo, 1)
			break
	var fila := 0
	for e in j.enemigos.values():
		if e.T.has("boss"):
			_barra_jefe(j, e, 34.0 + fila * 92.0)
			fila += 1
	if j.modo == "play" and not j.cartas_ocultas.is_empty():
		var av = "Ver las cartas"
		var x = W / 2 - (ancho_de(av, 18) + 30) / 2
		tecla_chica(x, H - 132, "V")
		txt(av, x + 30, H - 116, 18, LIT)
	if j.aviso_t > 0:
		txt(j.aviso, W / 2, H * 0.22, 28, Color(0.95, 0.8, 0.5, minf(1.0, j.aviso_t)), titulo, 1)
	if j.modo == "play" and (j.ver_mapa or j.ver_panel):
		draw_set_transform(Vector2.ZERO)
		if j.ver_mapa:
			Paneles.mapa(self, j)
		else:
			_virtual()
			PANEL_C.dibujar(self, j)
		_virtual()

# barra del jefe: un tramo por fase, con las marcas donde cambia (las de ia.gd: 67 % y 34 %)
const FASES := [[0.0, 0.34, Color("e8244a"), "III"], [0.34, 0.67, Color("ee7a1c"), "II"], [0.67, 1.0, Color("c22a20"), "I"]]
var _estela := {}

func _barra_jefe(j, e, arriba: float):
	var v: float = clampf(e.hp / e.vida, 0, 1)
	var ahora := Time.get_ticks_msec() / 1000.0
	var est: Dictionary = _estela.get(e.id, {"v": v, "t": ahora, "golpe": 0.0, "antes": v})
	if v < est.antes - 0.0005:
		est.golpe = ahora
	est.antes = v
	if ahora - est.golpe > 0.45:
		est.v = move_toward(est.v, v, (ahora - est.t) * 0.3)
	est.v = maxf(est.v, v)
	est.t = ahora
	_estela[e.id] = est
	var fase: int = j.ia.datos[e.id].fase if j.ia.datos.has(e.id) else 1
	var w := minf(W * 0.56, 760.0)
	var x := (W - w) / 2
	var y := arriba + 14.0
	var h := 22.0
	txt(e.T.n, W / 2, arriba + 2, 30, Color("f0d090"), titulo, 1)
	draw_rect(Rect2(x - 5, y - 5, w + 10, h + 10), Color(0.03, 0.02, 0.015, 0.92))
	draw_rect(Rect2(x - 5, y - 5, w + 10, h + 10), Color("8a6c3a"), false, 1.5)
	# fondo de cada tramo, teñido con su color
	for f in FASES:
		draw_rect(Rect2(x + w * f[0], y, w * (f[1] - f[0]), h), Color(f[2], 0.16))
	if est.v > v:
		draw_rect(Rect2(x + w * v, y, w * (est.v - v), h), Color(1.0, 0.92, 0.75, 0.75))
	for f in FASES:
		var hasta: float = minf(v, f[1])
		if hasta > f[0]:
			var col: Color = f[2]
			degradado(_r(Rect2(x + w * f[0], y, w * (hasta - f[0]), h)), col.lightened(0.18), col.darkened(0.55))
			draw_rect(Rect2(x + w * f[0], y + 2, w * (hasta - f[0]), 3), Color(1, 1, 1, 0.18))
	# marcas de cambio de fase
	for corte in [0.34, 0.67]:
		var px: float = x + w * corte
		var pasado: bool = v < corte
		var oro := Color("6a5a40") if pasado else Color("ffd890")
		draw_rect(Rect2(px - 3, y - 5, 6, h + 10), Color("0a0705"))
		draw_line(Vector2(px, y - 5), Vector2(px, y + h + 5), oro, 2.0)
		for punta in [[y - 7, 1.0], [y + h + 7, -1.0]]:
			var q := Vector2(px, punta[0])
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -6), q + Vector2(6, 0), q + Vector2(0, 6), q + Vector2(-6, 0)]), oro)
	# número de cada tramo, encendido el de ahora
	var vivo: String = ["I", "II", "III"][fase - 1]
	for f in FASES:
		var actual: bool = f[3] == vivo
		txt(f[3], x + w * (f[0] + f[1]) / 2, y + h + 22, 17 if actual else 14, Color("ffe8b0") if actual else Color("7a6a50"), titulo, 1)
	if j.ia.invulnerable(e):
		var p := 0.5 + 0.5 * sin(ahora * 16.0)
		draw_rect(Rect2(x - 5, y - 5, w + 10, h + 10), Color(1.0, 0.85, 0.45, 0.35 + 0.55 * p), false, 3.0)
		txt("Invulnerable: cambia de fase", W / 2, y + h + 44, 15, Color(1.0, 0.85, 0.5, 0.6 + 0.4 * p), negrita, 1)

# vida de los enemigos y cifras de daño
func _enemigos(j):
	for e in j.enemigos.values():
		if e.T.has("boss"):
			continue
		var dist = Vector2(e.x - j.P.x, e.z - j.P.z).length()
		if not (e.hp < e.vida or e.elite or dist < 9) or dist > 30:
			continue
		var p = Gen.sube(Vector3(e.x, e.m.alto * e.sc + 0.25, e.z))
		if j.cam.is_position_behind(p):
			continue
		var q = j.cam.unproject_position(p) / s
		var w = clampf(112 / maxf(0.5, dist), 18.0, 78.0)
		var h = 6.0 if e.elite else 4.0
		var elite = e.elite > 0
		draw_rect(Rect2(q.x - w / 2 - 2, q.y - 2, w + 4, h + 4), Color("120c09"))
		degradado(_r(Rect2(q.x - w / 2, q.y, maxf(0.5, w * clampf(e.hp / e.vida, 0, 1)), h)), Color("d79aec") if elite else Color("d23a2a"), Color("8a4aa8") if elite else Color("7a1510"))
		draw_rect(Rect2(q.x - w / 2 - 1.5, q.y - 1.5, w + 3, h + 3), Color("e8b64a") if elite else Color("6b5330"), false, 1.0)
		if elite:
			txt(e.T.n, q.x, q.y - 6, 14, Color("ecc8f8"), null, 1)
	for fl in j.flotantes:
		var p = Gen.sube(fl.pos) + Vector3.UP * fl.t * 1.2
		if not j.cam.is_position_behind(p):
			var q = j.cam.unproject_position(p) / s
			txt(fl.s, q.x, q.y, int(21 * (1 + maxf(0.0, 0.12 - fl.t) * 4)), Color(Color(fl.c), clampf((1.0 - fl.t) * 2, 0, 1)), negrita, 1)

func _mira(P):
	var c = Vector2(W / 2, H / 2)
	var g = 9.0 if P.atk != null else 6.0
	for k in 4:
		var d = Vector2.RIGHT.rotated(k * PI / 2)
		var l = d.orthogonal()
		draw_colored_polygon(PackedVector2Array([c + d * g, c + d * (g + 6) + l * 2, c + d * (g + 6) - l * 2]), Color(0.96, 0.91, 0.78, 0.9))
	draw_rect(Rect2(c - Vector2.ONE, Vector2.ONE * 2), Color(0.96, 0.91, 0.78, 0.9))
	var k = _fraccion("cd", P.cd)
	if P.cd > 0.05 and _maximos.get("cd", 0.0) > 0.3:
		draw_arc(c, 22, -PI / 2, -PI / 2 + TAU * (1 - k), 32, Color(0.94, 0.75, 0.38, 0.9), 2.5, true)

# parte que queda de una recarga, recordando su máximo
func _fraccion(clave: String, v: float) -> float:
	if v <= 0.001:
		_maximos[clave] = 0.0
		return 0.0
	_maximos[clave] = maxf(_maximos.get(clave, 0.0), v)
	return clampf(v / _maximos[clave], 0, 1)

# barra forjada con remate en punta
func _barra(x: float, y: float, w: float, h: float, v: float, lag: float, cols: Array):
	var pt = h * 0.62
	var marco = PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w + pt, y + h / 2), Vector2(x + w, y + h), Vector2(x, y + h)])
	draw_colored_polygon(marco, Color("0b0807"))
	var largo = w + pt
	var tramo = func(k: float) -> PackedVector2Array:
		var fin = x + largo * clampf(k, 0, 1)
		if fin <= x + w + 0.5:
			return _r(Rect2(x, y, minf(fin, x + w) - x, h))
		var corte = minf((fin - x - w) / pt, 0.98) * h / 2
		return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(fin, y + corte), Vector2(fin, y + h - corte), Vector2(x + w, y + h), Vector2(x, y + h)])
	if lag > v and largo * lag > 1:
		draw_colored_polygon(tramo.call(lag), Color("e8c9a0"))
	if largo * v > 1:
		degradado(tramo.call(v), Color(cols[0]), Color(cols[2]))
		draw_rect(Rect2(x, y + h * 0.16, minf(largo * v, w), maxf(1.0, h * 0.13)), Color(1, 1, 1, 0.16))
	marco.append(Vector2(x, y))
	draw_polyline(marco, Color("17110b"), 3.0 if h > 14 else 2.0, true)
	draw_polyline(marco, Color("8a6a34"), 1.4, true)

func _retrato(j, P, S, dt: float):
	var hp = clampf(P.hp / S.hp, 0, 1)
	_hp_lag = hp if hp > _hp_lag else maxf(hp, _hp_lag - dt * 0.35)
	var R = 40.0
	var c = Vector2(22 + R, H - 28 - R)
	draw_polygon(_r(Rect2(0, H - 170, W, 170)), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55)]))
	var x0 = c.x + R * 0.9
	var lw = 270.0
	var rojo_vida = "ff6a40" if hp < 0.3 and sin(j.tiempo_ui * 7) > 0 else "d4352a"
	_barra(x0, c.y - 25, lw, 24, hp, _hp_lag, [rojo_vida, "a11a14", "5a0c0a"])
	txt("%d / %d" % [ceili(P.hp), roundi(S.hp)], x0 + lw / 2 + 8, c.y - 7, 18, Color("fff0dc"), negrita, 1)
	_barra(x0, c.y + 5, lw * 0.78, 13, clampf(P.st / S.st, 0, 1), 0, ["b8cc6a", "7f9440", "4a5a22"])
	txt("%d / %d" % [floori(P.st), roundi(S.st)], x0 + lw * 0.39 + 8, c.y + 16, 13, Color("f4f8e4"), negrita, 1)
	txt("Aguante", x0 + lw * 0.78 + 16, c.y + 16, 14, Color("c9d49a"))
	if not D.CLS[P.cls].has("nomp"):
		_barra(x0, c.y + 24, lw * 0.66, 13, clampf(P.mp / S.mp, 0, 1), 0, ["8fb4ec", "4c73b8", "27406e"])
		txt("%d / %d" % [floori(P.mp), roundi(S.mp)], x0 + lw * 0.33 + 8, c.y + 35, 13, Color("eef4ff"), negrita, 1)
		txt("Maná", x0 + lw * 0.66 + 16, c.y + 35, 14, Color("b0c8f0"))
	# medallón con la experiencia alrededor
	draw_circle(c, R, Color("1c140f"))
	ico("cl%d" % P.cls, c, R * 1.22, Color(D.CLS[P.cls].col))
	draw_arc(c, R, 0, TAU, 48, Color("4e3a1c"), R * 0.13, true)
	var xp = clampf(P.xp / (75.0 + 48 * P.lv + 4 * P.lv * P.lv), 0, 1)
	if xp > 0.01:
		draw_arc(c, R, -PI / 2, -PI / 2 + TAU * xp, 48, Color("e8b64a"), R * 0.11, true)
	draw_arc(c, R * 1.09, 0, TAU, 48, Color("a98542"), 1.2, true)
	var cl = c + Vector2(0, R * 1.02)
	draw_circle(cl, R * 0.34, Color("5a130e"))
	draw_arc(cl, R * 0.34, 0, TAU, 24, Color("d8b468"), 1.5, true)
	txt(P.lv, cl.x, cl.y + 6, 18, Color("ffe9b8"), negrita, 1)
	# cirios: las vidas arden sobre la barra
	for i in maxi(3, j.vidas):
		var x = x0 + 24 + i * 22
		var on: bool = i < j.vidas
		var alto = 17.0 if on else 7.0
		var y = c.y - 27
		draw_rect(Rect2(x - 4, y - alto, 8, alto), Color("d8c89c") if on else Color("57503f"))
		if on:
			draw_rect(Rect2(x + 1.5, y - alto, 2.5, alto * 0.55), Color("f0e2b8"))
			_llama(Vector2(x, y - alto - 1), 15)

func _hueco(x: float, y: float, z: float, o: Dictionary):
	var c = z * 0.16
	var p = PackedVector2Array([Vector2(x + c, y), Vector2(x + z - c, y), Vector2(x + z, y + c), Vector2(x + z, y + z - c),
		Vector2(x + z - c, y + z), Vector2(x + c, y + z), Vector2(x, y + z - c), Vector2(x, y + c)])
	degradado(p, Color(0.18, 0.14, 0.11, 0.94), Color(0.055, 0.04, 0.03, 0.94))
	var m = Vector2(x + z / 2, y + z / 2)
	ico(o.i, m, z * 0.68, Color(o.c, 0.35 if o.get("off", false) else 1.0))
	var k: float = o.get("k", 0.0)
	if k > 0.99:
		draw_rect(Rect2(x + 1, y + 1, z - 2, z - 2), Color(0, 0, 0, 0.66))
	elif k > 0.02:
		# sombra de recarga en abanico, recortada al cuadrado
		var q = PackedVector2Array([m])
		for i in 25:
			var a = -PI / 2 + TAU * (1 - k) + TAU * k * i / 24.0
			var d = Vector2(cos(a), sin(a))
			q.append(m + d * (z / 2 - 1) / maxf(absf(d.x), absf(d.y)))
		draw_colored_polygon(q, Color(0, 0, 0, 0.66))
	p.append(p[0])
	var on: bool = o.get("on", false)
	draw_polyline(p, Color("17110b"), 3.0, true)
	draw_polyline(p, LIT if on else Color("8a6a34"), 2.0 if on else 1.3, true)
	if o.has("n"):
		txt(o.n, x + z - 5, y + z - 5, 17, Color("fff0cc"), negrita, 2)
	if o.has("pips"):
		for i in int(o.pips[1]):
			var q = Vector2(x + z / 2 + (i - (o.pips[1] - 1) / 2.0) * 9, y - 8)
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -3.5), q + Vector2(3.5, 0), q + Vector2(0, 3.5), q + Vector2(-3.5, 0)]), LIT if i < o.pips[0] else Color(0.94, 0.88, 0.75, 0.25))
	txt(o.key, x + z / 2, y + z + 16, 14, Color("c9bb98"), null, 1)

func _color_arma(w) -> Color:
	var W0 = D.WP[w.b]
	if int(w.r) > 0 or not W0.has("hand"):
		return Color(D.J.RAR[w.r].c)
	return D.col(int(W0.hand)).lerp(Color.WHITE, 0.25)

func _habilidades(j, P, S):
	var w = P.w[P.cur]
	var W0 = D.WP[w.b]
	var W2 = P.w[P.cur ^ 1]
	var fuego = {"i": "w_" + w.b, "c": _color_arma(w), "k": _fraccion("fuego", P.cd), "key": "Clic izq.", "on": true, "off": P.mp < W0.mana if W0.has("mana") else P.st < W0.get("st", 0)}
	var der: Dictionary
	var altk = _fraccion("alt", P.altCd)
	if W0.has("alt"):
		var a := str(W0.alt)
		der = {"i": {"giro": "b_giro", "salto": "salto", "cargado": "c_ojo", "abanico": "c_salva"}.get(a, alt.get(a, "carga")), "c": Color("ffd9a0"), "k": altk, "off": P.st < 12}
	elif W0.t == "melee":
		der = {"i": "t_muro", "c": Color("d8cba8"), "on": P.block > 0}
	elif W0.has("heal"):
		der = {"i": "vigor", "c": Color("6dff8a"), "off": P.mp < 30}
	elif salt.has(w.b):
		der = {"i": salt[w.b].i, "c": Color(salt[w.b].c), "k": altk, "off": P.mp < salt[w.b].mp}
	else:
		der = {"i": "h_nova", "c": Color("c89aff" if P.cls == 4 else "9fdcf0")}
	der.key = "Clic der."
	var hab = {"i": "a%d" % P.cls, "c": Color(D.CLS[P.cls].col), "k": clampf(P.ab / maxf(0.01, S.abCd), 0, 1), "key": nombre_tecla("ab"), "on": P.furia > 0 or P.sombra > 0 or P.guard > 0}
	if P.ab > 0:
		hab.n = ceili(P.ab)
	var ulti := {}
	if j.ultis.equipada() >= 0:
		var u: Array = j.ultis.info()
		ulti = {"i": u[2], "c": Color(u[3]), "k": clampf(P.ucd / maxf(0.01, P.ucdT), 0, 1), "key": nombre_tecla("ulti")}
		if P.ucd > 0:
			ulti.n = ceili(P.ucd)
		if not j.ultis.acto.is_empty():
			ulti.n = 4 - j.ultis.acto.n
			ulti.k = 0.0
			ulti.on = true
	var esq = {"i": "dash", "c": Color("bfe0ee"), "k": clampf(P.dashCd / maxf(0.01, S.dashCd), 0, 1) if P.dashU >= S.dashN else 0.0, "key": nombre_tecla("dash"), "off": P.st < 12}
	if S.dashN > 1:
		esq.pips = [S.dashN - P.dashU, S.dashN]
	var lista = [fuego, der, hab, {"i": "w_" + W2.b, "c": _color_arma(W2), "key": nombre_tecla("swap"), "off": true}, esq,
		{"i": "frasco", "c": Color("e0574a"), "key": nombre_tecla("flask"), "n": P.flasks, "off": P.flasks <= 0}]
	if not ulti.is_empty():
		lista.insert(3, ulti)
	var z = 52.0
	var x = maxf(460.0, minf(W / 2 - (z * lista.size() + 9 * (lista.size() - 1)) / 2, W - 620))
	for i in lista.size():
		_hueco(x + i * (z + 9), H - z - 30, z, lista[i])
	var rx = W - 24
	txt("Arma " + ("principal" if P.cur == 0 else "secundaria"), rx, H - 92, 15, Color("b8ad93"), null, 2)
	txt(j.botin.nombre_arma(w), rx, H - 64, 25, Color(D.J.RAR[w.r].c), titulo, 2)
	var ceniza = "%d de ceniza" % P.ash
	txt(ceniza, rx, H - 30, 18, Color("e8dcc0"), negrita, 2)
	var tw = ancho_de(ceniza, 18, negrita)
	ico("ceniza", Vector2(rx - tw - 16, H - 36), 20, Color("b8ad93"))
	txt("C  Estadísticas", rx - tw - 46, H - 30, 15, Color("a89c80"), null, 2)

func _planta(j):
	if j.horda.h != null:
		txt(j.horda.linea(), 22, 40, 22, Color("f0e6cc"), titulo)
	else:
		txt("Planta %d" % j.planta, 22, 40, 31, Color("f0e6cc"), titulo)
		txt(j.F.nombre, 22, 62, 16, Color("b8ad93"))

func _minimapa(j):
	var F = j.F
	var P = j.P
	var mr = 80.0
	var m = Vector2(W - mr - 24, mr + 24)
	var z = 5.0
	draw_circle(m, mr, Color(0.055, 0.04, 0.03, 0.8))
	var yo = Vector2(P.x, P.z) / Gen.T
	var casilla = func(i: float, k: float, c: Color):
		var p = m + (Vector2(i, k) - yo) * z
		if (p + Vector2.ONE * z / 2).distance_to(m) < mr - 4:
			draw_rect(Rect2(p, Vector2.ONE * (z + 0.5)), c)
	for c in F.corr:
		if j.vistas.has(c.a) or j.vistas.has(c.b):
			for q in c.cells:
				casilla.call(q[0], q[1], Color("5a4c34"))
	var marcas := []
	for r in F.rooms:
		var vista: bool = j.vistas.has(r.id)
		if not vista and not r.links.any(func(l): return j.vistas.has(l)):
			continue
		var col = Color("2e261d")
		if j.activas.has(r.id):
			col = Color("9a2218")
		elif vista:
			col = Color("a08c5c") if j.limpias.has(r.id) or not (r.kind in ["combat", "elite", "exit", "boss"]) else Color("6b5a3c")
		for k in range(r.y0, r.y1 + 1):
			for i in range(r.x0, r.x1 + 1):
				if F.at(i, k) == r.id:
					casilla.call(i, k, col)
		var ic = {"altar": ["cirio", "ffe9a8"], "estatua": ["cirio", "ffd27a"], "shop": ["tienda", "7fe8d8"], "elite": ["s_kill", "e0a0f4"], "exit": ["puerta", "ffb070"], "boss": ["corona", "ff5a3a"]}.get(r.kind)
		if ic:
			marcas.append([ic, m + (Vector2(r.x, r.z) / Gen.T - yo) * z])
	for q in marcas:
		if q[1].distance_to(m) < mr - 10:
			draw_circle(q[1], 10, Color("140e0a"))
			draw_arc(q[1], 10, 0, TAU, 20, Color(Color(q[0][1]), 0.7), 1.0, true)
			ico(q[0][0], q[1], 14, Color(q[0][1]))
	# enemigos en rojo; en la horda los lejanos se quedan marcados en el borde
	var horda: bool = j.horda.h != null
	for e in j.enemigos.values():
		if e.hp <= 0:
			continue
		var rel: Vector2 = (Vector2(e.x, e.z) / Gen.T - yo) * z
		if rel.length() > mr - 6:
			if not horda:
				continue
			rel = rel.limit_length(mr - 6)
		draw_circle(m + rel, 4.2 if e.elite or e.T.has("boss") else 3.0, Color("140604"))
		draw_circle(m + rel, 3.2 if e.elite or e.T.has("boss") else 2.2, Color("ff2a1a"))
	var d = Vector2(-sin(P.yaw), -cos(P.yaw))
	var l = Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([m + d * 9, m - d * 6 + l * 5.5, m - d * 2.5, m - d * 6 - l * 5.5]), Color("f0ffe8"))
	draw_arc(m, mr, 0, TAU, 72, Color("17110b"), 6, true)
	draw_arc(m, mr, 0, TAU, 72, Color("8a6a34"), 2, true)
	for k in 4:
		var u = Vector2.UP.rotated(k * PI / 2)
		var v = u.orthogonal()
		draw_colored_polygon(PackedVector2Array([m + u * (mr + 8), m + u * (mr - 1) + v * 4, m + u * (mr - 1) - v * 4]), BRASS)

# envuelto en llamas: lenguas de fuego por los bordes de la pantalla
func _llamas_encima(j):
	var a := clampf(float(j.P.get("ardiendo", 0.0)) / 1.2, 0.0, 1.0)
	if a <= 0.0 or j.P.down:
		return
	draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.35, 0.02, 0.08 * a))
	var t: float = j.tiempo_ui
	for i in 36:
		var x := W * (i + 0.5) / 36.0
		var lados: float = 1.0 + pow(absf(x / W - 0.5) * 2.0, 2.0) * 1.8    # más altas en las esquinas
		var alto := (60.0 + 45.0 * sin(t * 9.0 + i * 1.7) + 30.0 * sin(t * 15.0 + i * 0.9)) * lados * a
		for capa_ in [[1.0, Color(0.95, 0.22, 0.02, 0.42 * a)], [0.6, Color(1.0, 0.55, 0.05, 0.45 * a)], [0.3, Color(1.0, 0.86, 0.3, 0.5 * a)]]:
			var h: float = maxf(8.0, alto * capa_[0])
			var ancho: float = W / 36.0 * (0.4 + capa_[0] * 0.6)
			draw_colored_polygon(PackedVector2Array([Vector2(x - ancho, H), Vector2(x + sin(t * 7.0 + i) * ancho * 0.6, H - h), Vector2(x + ancho, H)]), capa_[1])

# cuenta atrás del ladrón y una flecha hacia donde está
func _cuenta_ladron(j):
	if j.horda.h == null:
		return
	var e = j.horda.ladron()
	if e == null:
		return
	var queda: float = maxf(0.0, j.horda.h.lad)
	var rojo := queda < 8.0 and sin(j.tiempo_ui * 10) > 0
	var c := Color("ff6a40") if rojo else Color("ffd24a")
	var r := Rect2(W / 2 - 170, 96, 340, 46)
	draw_rect(r, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(r.position.x, r.end.y - 6, r.size.x * clampf(queda / 30.0, 0, 1), 6), c)
	txt("Ladrón de ceniza · %d s" % ceili(queda), W / 2 - 108, r.position.y + 26, 18, c, titulo)
	var P = j.P
	var a := angle_difference(P.yaw + PI, atan2(e.x - P.x, e.z - P.z))   # 0 = delante; positivo = a la izquierda
	var centro := Vector2(W / 2 - 140, r.position.y + 21)
	var dir := Vector2(-sin(a), -cos(a))
	draw_colored_polygon(PackedVector2Array([centro + dir * 14, centro + dir.rotated(2.4) * 11, centro + dir.rotated(-2.4) * 11]), c)
