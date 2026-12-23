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
	return h.juego.meta.nombre == "" and h.juego.en_menu()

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
	var ver: bool = pendiente() and not confirmar
	if ver and not campo.visible:
		campo.visible = true
		campo.grab_focus()
	campo.visible = ver

func dibujar():
	h.zonas.clear()
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(0.03, 0.02, 0.015, 0.97))
	var cx: float = h.W / 2
	var y: float = h.H / 2 - 120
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
