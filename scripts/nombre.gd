extends RefCounted
# Primer arranque: se pide el nombre una sola vez. No se puede cambiar después.
var h              # Hud
var campo: LineEdit
var confirmar := false
var aviso := ""

func _init(hud):
	h = hud
	campo = LineEdit.new()
	campo.max_length = 16
	campo.placeholder_text = "Tu nombre"
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.visible = false
	campo.add_theme_font_override("font", h.fuente)
	campo.text_submitted.connect(func(_t): pedir())
	h.add_child(campo)

func pendiente() -> bool:
	return (h.juego.meta.nombre == "" or D.lengua.idioma == "") and h.juego.en_menu()

func pedir():
	var n: String = campo.text.strip_edges()
	if n.length() < 2:
		aviso = "Escribe al menos 2 letras"
		return
	aviso = ""
	confirmar = true

func aceptar():
	var n: String = campo.text.strip_edges()
	h.juego.meta.poner_nombre(n)
	h.juego.coop.nombre = n
	confirmar = false

func campo_visible():
	var ver: bool = pendiente() and D.lengua.idioma != "" and not confirmar
	campo.placeholder_text = D.t("Tu nombre")
	if ver and not campo.visible:
		campo.visible = true
		campo.grab_focus()
	campo.visible = ver

func dibujar():
	h.zonas.clear()
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(0.03, 0.02, 0.015, 0.97))
	var cx: float = h.W / 2
	var y: float = h.H / 2 - 120
	if D.lengua.idioma == "":
		_banderas(cx, y)
		return
	if not confirmar:
		h.txt("¿Cómo te llamas, vigilante?", cx, y, 44, h.WAX, h.titulo, 1)
		h.txt("Elige bien: este nombre es para siempre y no se podrá cambiar.", cx, y + 42, 18, Color("ffb08a"), null, 1)
		h.txt("Con él se guarda tu progreso y te ven tus amigos.", cx, y + 68, 16, Color("8f8369"), null, 1)
		campo.position = Vector2(cx - 160, y + 98) * h.s
		campo.size = Vector2(320, 44) * h.s
		campo.add_theme_font_size_override("font_size", int(22 * h.s))
		if aviso != "":
			h.txt(aviso, cx, y + 168, 16, Color("ff8a6a"), null, 1)
		h.boton(Rect2(cx - 110, y + 182, 220, 52), "Continuar", pedir, 1, 22)
	else:
		h.txt("Te llamarás «%s»" % campo.text.strip_edges(), cx, y + 30, 44, h.WAX, h.titulo, 1)
		h.txt("Para siempre. No podrás cambiarlo.", cx, y + 74, 20, Color("ffb08a"), h.negrita, 1)
		h.boton(Rect2(cx - 110, y + 110, 220, 52), "Sí, es mi nombre", aceptar, 1, 21)
		h.boton(Rect2(cx - 110, y + 176, 220, 44), "Volver atrás", func(): confirmar = false, 0, 17)

# primer arranque: se elige el idioma con su bandera (se puede cambiar en Opciones)
func _banderas(cx: float, y: float):
	h._pintar("Elige idioma · Choose your language", cx, y, 34, h.WAX, h.titulo, 1)
	_bandera(Rect2(cx - 280, y + 50, 240, 160), "es", "Español")
	_bandera(Rect2(cx + 40, y + 50, 240, 160), "en", "English")

func _bandera(r: Rect2, codigo: String, nombre: String):
	var encima: bool = h.zona(r.grow(12), func(): h.juego.opciones.poner_idioma(codigo))
	h.draw_rect(r.grow(12), Color(0.88, 0.72, 0.38, 0.22 if encima else 0.07))
	if codigo == "es":
		h.draw_rect(r, Color("aa151b"))
		h.draw_rect(Rect2(r.position.x, r.position.y + r.size.y / 4, r.size.x, r.size.y / 2), Color("f1bf00"))
	else:
		h.draw_rect(r, Color("012169"))
		var esquinas := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for par in [[30.0, Color.WHITE], [12.0, Color("c8102e")]]:
			for d in [[0, 2], [1, 3]]:
				var a: Vector2 = esquinas[d[0]]
				var b: Vector2 = esquinas[d[1]]
				var v: Vector2 = (b - a).normalized() * par[0]   # que las aspas no se salgan de la bandera
				h.draw_line(a + v, b - v, par[1], par[0])
		var c := r.get_center()
		for par in [[52.0, Color.WHITE], [30.0, Color("c8102e")]]:
			h.draw_rect(Rect2(c.x - par[0] / 2, r.position.y, par[0], r.size.y), par[1])
			h.draw_rect(Rect2(r.position.x, c.y - par[0] / 2, r.size.x, par[0]), par[1])
	h._pintar(nombre, r.get_center().x, r.end.y + 46, 26, h.WAX if encima else h.DIM, h.negrita, 1)
