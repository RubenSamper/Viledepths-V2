extends RefCounted
# pantallas de Opciones, Teclas, Reliquias, Logros y manual de ayuda
const ORO := Color("c8b47f")
const TEXTO := Color("d8ccae")
const APAGADO := Color("9c8f74")

static func _caja(h, ancho: float, alto: float, titulo: String, sub := "") -> Rect2:
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(0.02, 0.012, 0.008, 0.72))
	var r = Rect2(h.W / 2 - ancho / 2, h.H / 2 - alto / 2, ancho, alto)
	h.degradado(h._r(r), Color("2b221c"), Color("161211"))
	h.draw_rect(r, Color(0.56, 0.46, 0.3, 0.6), false, 2.0)
	h.draw_rect(r.grow(-5), Color(0.56, 0.46, 0.3, 0.25), false, 1.0)
	h.txt(titulo, h.W / 2, r.position.y + 50, 36, ORO, h.titulo, 1)
	h.draw_line(Vector2(r.position.x + 30, r.position.y + 64), Vector2(r.end.x - 30, r.position.y + 64), Color(0.67, 0.55, 0.32, 0.28), 1.0)
	if sub != "":
		h.txt(sub, h.W / 2, r.position.y + 88, 16, Color("b1a182"), null, 1)
	return r

# zona que además cuenta como carta (para clics y números)
static func _fila(h, r: Rect2, apagada := false) -> bool:
	h.zonas_cartas.append(Rect2(r.position * h.s, r.size * h.s))
	var sobre = r.has_point(h.raton()) and not apagada
	h.draw_rect(r, Color(0.22, 0.17, 0.12, 0.75) if sobre else Color(0, 0, 0, 0.3))
	h.draw_rect(r, Color(0.85, 0.71, 0.37, 0.5 if sobre else 0.16), false, 1.0)
	return sobre

static func _deslizador(h, x: float, y: float, w: float, nombre: String, v: float, minimo: float, maximo: float, texto: String, poner: Callable):
	h.txt(nombre, x, y + 6, 18, TEXTO)
	var pista = Rect2(x + 180, y - 4, w - 270, 8)
	var area = pista.grow_individual(8, 12, 8, 12)
	h.draw_rect(pista, Color(0, 0, 0, 0.55))
	var k = clampf((v - minimo) / (maximo - minimo), 0, 1)
	h.draw_rect(Rect2(pista.position, Vector2(pista.size.x * k, 8)), Color("9a7a3e"))
	h.draw_circle(Vector2(pista.position.x + pista.size.x * k, y), 10, Color("e6cf8f"))
	h.txt(texto, x + w, y + 6, 16, ORO, h.negrita, 2)
	var mover = func():
		var q = clampf((h.raton().x - pista.position.x) / pista.size.x, 0, 1)
		poner.call(snappedf(lerpf(minimo, maximo, q), 0.05 if maximo < 5 else 5.0))
	h.zona(area, mover)
	# arrastrar con el botón pulsado
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and area.has_point(h.raton()):
		mover.call()

static func opciones(h, j):
	var O = j.opciones
	var r = _caja(h, 660, 420, "Opciones")
	var x = r.position.x + 50
	var w = r.size.x - 100
	var y = r.position.y + 120
	_deslizador(h, x, y, w, "Sensibilidad", O.sens, 0.3, 2.5, "%d %%" % roundi(O.sens * 100), func(v):
		if not is_equal_approx(v, O.sens):
			O.sens = v
			O.guardar())
	_deslizador(h, x, y + 56, w, "Volumen", O.volumen, 0, 100, "%d %%" % O.volumen, func(v):
		if int(v) != O.volumen:
			O.volumen = int(v)
			O.aplicar()
			O.guardar())
	_deslizador(h, x, y + 112, w, "Música", O.musica, 0, 100, "%d %%" % O.musica, func(v):
		if int(v) != O.musica:
			O.musica = int(v)
			O.aplicar()
			O.guardar())
	h.boton(Rect2(x, y + 160, w, 40), "Cambiar las teclas", O.controles)
	h.boton(Rect2(h.W / 2 - 110, r.end.y - 62, 220, 42), "Volver", j.cerrar_cartas, 1)

static func teclas(h, j):
	var r = _caja(h, 760, 470, "Teclas", j.cartas_sub if j.cartas_sub != "" else "Haz clic en una tecla y pulsa la que quieras usar. Esc cancela.")
	var claves = j.opciones.ACCIONES.keys()
	var mitad = ceili(claves.size() / 2.0)
	var w = (r.size.x - 70) / 2.0
	for i in claves.size():
		var a = claves[i]
		var q = Rect2(r.position.x + 30 + (i / mitad) * (w + 10), r.position.y + 112 + (i % mitad) * 50, w, 42)
		_fila(h, q)
		h.txt(j.opciones.ACCIONES[a], q.position.x + 14, q.position.y + 27, 17, TEXTO)
		var t: String = "…" if j.opciones.esperando == a else h.nombre_tecla(a)
		var tw = maxf(36.0, h.ancho_de(t, 14, h.negrita) + 16)
		h.tecla_chica(q.end.x - tw - 10, q.position.y + 11, t)
	h.boton(Rect2(h.W / 2 - 230, r.end.y - 62, 220, 42), "Restablecer", j.opciones.restablecer)
	h.boton(Rect2(h.W / 2 + 10, r.end.y - 62, 220, 42), "Volver", j.opciones.menu, 1)

# ---------- reliquias y logros: solo iconos; el detalle del que señalas va abajo
const ICONO_RELIQUIA := {"vida": "vigor", "filo": "r_filo", "frasco": "frasco", "cirio": "cirio", "urna": "hueso", "aguante": "s_st", "tinta": "s_mp",
	"ojo": "c_ojo", "botas": "e_botas", "diezmo": "ceniza", "caliz": "b_sed", "libro": "don", "pozo": "cura", "rosario": "ritmo", "pluma": "dash",
	"espinas": "t_puas", "liebre": "dado", "vela": "alma"}
const ICONO_LOGRO := {"sangre": "tajo", "carnicero": "s_kill", "segador": "alma", "p3": "puerta", "p6": "romper", "p9": "tumba", "p15": "colapso",
	"nivel10": "s_crit", "j_sepulturero": "n_estalla", "j_novia": "n_plaga", "j_rey": "corona", "j_arbol": "n_tumba", "legendaria": "t_filo",
	"templada": "encantar", "rico": "ceniza", "dones": "don", "cofres": "baul", "intacto": "egida", "clases": "cl2", "cliente": "tienda",
	"salvador": "cura", "angel": "h_luz", "curandero": "w_luz", "cuatro": "cl0", "h10": "b_grito", "horda": "frenesi"}

static func _fondo(h, ancho: float, alto: float, titulo: String, dato: String) -> Rect2:
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(0.02, 0.012, 0.008, 0.82))
	var r := Rect2(h.W / 2 - ancho / 2, h.H / 2 - alto / 2, ancho, alto)
	h.txt(titulo, r.position.x, r.position.y + 34, 34, h.WAX, h.titulo)
	h.txt(dato, r.end.x, r.position.y + 34, 17, ORO, h.negrita, 2)
	h.draw_line(Vector2(r.position.x, r.position.y + 50), Vector2(r.end.x, r.position.y + 50), Color(0.79, 0.64, 0.35, 0.3), 1.0)
	return r

static func _ficha(h, q: Rect2, activa: bool, sobre: bool):
	var e := StyleBoxFlat.new()
	e.set_corner_radius_all(12)
	e.bg_color = Color(0.2, 0.15, 0.1, 0.85) if sobre else Color(0.07, 0.05, 0.035, 0.85)
	e.set_border_width_all(1)
	e.border_color = h.LIT if sobre else Color(0.79, 0.64, 0.35, 0.45 if activa else 0.12)
	h.draw_style_box(e, q)

static func reliquias(h, j):
	var r := _fondo(h, 760, 540, "Reliquias", "%d huesos" % j.meta.d.bones)
	var claves = D.META.keys()
	var lado := 110.0
	var hueco := (r.size.x - 6 * lado) / 5.0
	var sel := -1
	for i in claves.size():
		var k: String = claves[i]
		var tope := int(D.META[k][2])
		var n: int = j.meta.up(k)
		var q := Rect2(r.position.x + (i % 6) * (lado + hueco), r.position.y + 70 + (i / 6) * (lado + 14), lado, lado)
		h.zonas_cartas.append(Rect2(q.position * h.s, q.size * h.s))   # clic = comprar (mismo orden que las cartas)
		var sobre: bool = q.has_point(h.raton()) or (j.opciones.mando and j.opciones.sel == i)
		if sobre:
			sel = i
		var puede: bool = n < tope and not j.cartas[i].x
		_ficha(h, q, n > 0 or puede, sobre)
		h.ico(ICONO_RELIQUIA.get(k, "don"), Vector2(q.get_center().x, q.position.y + 42), 46, Color("d8b8ff") if n > 0 else (h.WAX if puede else Color("6b6150")))
		for p in tope:
			h.draw_circle(Vector2(q.get_center().x + (p - (tope - 1) / 2.0) * 12, q.position.y + 79), 3.5, Color("c9a0ff") if p < n else Color(1, 1, 1, 0.14), true, -1.0, true)
		h.txt("✔" if n >= tope else str(j.meta.precio(k)), q.get_center().x, q.end.y - 9, 14, ORO if puede or n >= tope else Color("6b6150"), h.negrita, 1)
	var y := r.position.y + 70 + 3 * (lado + 14) + 14
	if sel >= 0:
		var k: String = claves[sel]
		var M = D.META[k]
		var lleno: bool = j.meta.up(k) >= int(M[2])
		h.txt("%s  ·  %d/%d" % [M[0], j.meta.up(k), int(M[2])], h.W / 2, y, 20, h.WAX, h.titulo, 1)
		h.txt(M[1] + ("" if lleno else "  ·  %d huesos" % j.meta.precio(k)), h.W / 2, y + 24, 15, TEXTO, null, 1)
	else:
		h.txt("Se ganan huesos al terminar cada partida", h.W / 2, y + 12, 14, APAGADO, null, 1)
	h.boton(Rect2(h.W / 2 - 170, r.end.y - 38, 160, 38), "Logros", j.menu_logros, 0, 16)
	h.boton(Rect2(h.W / 2 + 10, r.end.y - 38, 160, 38), "Volver", j.cerrar_cartas, 1, 16)

static func logros(h, j):
	var L = j.meta.LOGROS
	var r := _fondo(h, 760, 540, "Logros", "%d / %d" % [j.meta.d.logros.size(), L.size()])
	var lado := 110.0
	var filas := 3
	var vistas := 6
	var hueco := (r.size.x - vistas * lado) / (vistas - 1.0)
	var columnas := ceili(L.size() / float(filas))
	var tope := maxi(0, columnas - vistas)
	h.desliz = clampi(h.desliz, 0, tope)
	var sel := -1
	for i in L.size():
		var col: int = i / filas - h.desliz
		if col < 0 or col >= vistas:
			continue
		var q := Rect2(r.position.x + col * (lado + hueco), r.position.y + 70 + (i % filas) * (lado + 14), lado, lado)
		var si: bool = j.meta.d.logros.has(L[i][0])
		var sobre: bool = q.has_point(h.raton())
		if sobre:
			sel = i
		_ficha(h, q, si, sobre)
		h.ico(ICONO_LOGRO.get(L[i][0], "corona"), q.get_center(), 52, Color("ffd27a") if si else Color("5d5444"))
	var y := r.position.y + 70 + 3 * (lado + 14) + 6
	if tope > 0:   # deslizador
		var pista := Rect2(r.position.x, y, r.size.x, 4)
		var ancho := pista.size.x * vistas / columnas
		var area := pista.grow_individual(0, 10, 0, 10)
		h.draw_rect(pista, Color(1, 1, 1, 0.1))
		h.draw_rect(Rect2(pista.position.x + (pista.size.x - ancho) * h.desliz / tope, y - 2, ancho, 8), Color("c9a458"))
		var mover := func():
			h.desliz = clampi(roundi((h.raton().x - pista.position.x - ancho / 2) / (pista.size.x - ancho) * tope), 0, tope)
		h.zona(area, mover)
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and area.has_point(h.raton()):
			mover.call()
	if sel >= 0:
		var l = L[sel]
		h.txt(l[2], h.W / 2, y + 30, 20, h.WAX, h.titulo, 1)
		h.txt(l[3] + ("  ·  conseguido" if j.meta.d.logros.has(l[0]) else "  ·  +%d huesos" % l[4]), h.W / 2, y + 52, 15, TEXTO, null, 1)
	h.boton(Rect2(h.W / 2 - 170, r.end.y - 30, 160, 38), "Reliquias", j.menu_reliquias, 0, 16)
	h.boton(Rect2(h.W / 2 + 10, r.end.y - 30, 160, 38), "Volver", j.cerrar_cartas, 1, 16)

static func manual(h, _j):
	var E: Array = D.cargar("iconos").ayuda
	var r = _caja(h, 1000, 660, "Ayuda")
	var por_pagina := 6
	var paginas = ceili(E.size() / float(por_pagina))
	h.pagina = posmod(h.pagina, paginas)
	var y = r.position.y + 96
	for i in range(h.pagina * por_pagina, mini(E.size(), (h.pagina + 1) * por_pagina)):
		h.txt(E[i][0], r.position.x + 34, y, 18, ORO, h.titulo)
		y += maxf(34.0, h.parrafo(E[i][1], r.position.x + 190, y, r.size.x - 224, 14, TEXTO, 1.3) + 16)
	var by = r.end.y - 58
	h.boton(Rect2(h.W / 2 - 350, by, 220, 42), "‹ Anterior", func(): h.pagina -= 1)
	h.boton(Rect2(h.W / 2 - 110, by, 220, 42), "Siguiente ›  %d/%d" % [h.pagina + 1, paginas], func(): h.pagina += 1)
	h.boton(Rect2(h.W / 2 + 130, by, 220, 42), "Volver", h.avanzar, 1)

# armería del modo «Probar armas»: pestañas por clase y sus armas en fichas
static func _armeria_ultis(h, j, r: Rect2):
	var O = j.opciones
	var cw = (r.size.x - 40 - 2 * 12) / 3.0
	for i in j.cartas.size():
		var elemento: bool = i >= 3
		var u: Array = O.Ultis.ELEM[i - 2] if elemento else O.Ultis.LISTA[O.clase_armeria][i]
		var col := Color(u[1] if elemento else u[3])
		var q = Rect2(r.position.x + 20 + (i % 3) * (cw + 12), r.position.y + 176 + (i / 3) * 172, cw, 160)
		var sobre = _fila(h, q) or (O.mando and i == O.sel)
		h.draw_rect(Rect2(q.position, Vector2(q.size.x, 4)), col)
		if sobre:
			h.draw_rect(q, h.LIT, false, 2.0)
		h.draw_circle(q.position + Vector2(44, 48), 31, Color(0, 0, 0, 0.45))
		h.draw_arc(q.position + Vector2(44, 48), 31, 0, TAU, 32, col, 2.0)
		h.ico(["c_letal", "h_frio", "h_nova"][i - 3] if elemento else u[2], q.position + Vector2(44, 48), 46, col)
		h.parrafo(j.cartas[i].n, q.position.x + 86, q.position.y + 38, q.size.x - 94, 19, h.WAX, 1.05, h.titulo)
		h.parrafo(j.cartas[i].d, q.position.x + 12, q.position.y + 102, q.size.x - 24, 13, TEXTO, 1.25)
		h.tecla_chica(q.end.x - 26, q.end.y - 26, str(i + 1))
	h.boton(Rect2(r.end.x - 200, r.end.y - 56, 180, 40), "Cerrar", j.cerrar_cartas, 1)

static func armeria(h, j):
	var O = j.opciones
	var r = _caja(h, 1060, 660, "Armería de pruebas", j.cartas_sub)
	var P = j.P
	var tw = (r.size.x - 40 - 4 * 10) / 5.0
	for i in D.CLS.size():
		var q = Rect2(r.position.x + 20 + i * (tw + 10), r.position.y + 100, tw, 62)
		var sobre = h.zona(q, O.armeria.bind(i))
		var col = Color(D.CLS[i].col)
		var sel = i == O.clase_armeria
		h.degradado(h._r(q), Color("5c1d14") if sel else (Color("40301f") if sobre else Color("2c2219")), Color("17110c"))
		h.draw_rect(q, h.LIT if sel else Color("6b5330"), false, 2.0 if sel else 1.0)
		h.ico("cl%d" % i, Vector2(q.position.x + 34, q.get_center().y), 40, Color(col, 1.0 if sel else 0.7))
		h.txt(D.CLS[i].n, q.position.x + 64, q.get_center().y + (0 if i == P.cls else 7), 20, h.WAX, h.titulo)
		if i == P.cls:
			h.txt("estás jugando", q.position.x + 64, q.get_center().y + 18, 12, Color("c4a870"))
	for p in 2:
		h.boton(Rect2(r.end.x - 290 + p * 140, r.position.y + 24, 130, 38), ["Armas", "Ultis"][p], O.pestana.bind(p == 1), 3 if O.ver_ultis == (p == 1) else 0)
	h.ficha_pendiente = ""
	if O.ver_ultis:
		_armeria_ultis(h, j, r)
		return
	var lista = O.armas_de(O.clase_armeria)
	var cw = (r.size.x - 40 - 2 * 12) / 3.0
	var ch := 186.0
	for i in lista.size():
		var k: String = lista[i]
		var d: Dictionary = D.WP[k]
		var q = Rect2(r.position.x + 20 + (i % 3) * (cw + 12), r.position.y + 176 + (i / 3) * (ch + 12), cw, ch)
		var sobre = _fila(h, q) or (O.mando and i == O.sel)
		var puesta = O.clase_armeria == P.cls and P.w.any(func(w): return w.b == k)
		var col = Color(D.CLS[O.clase_armeria].col)
		h.draw_rect(Rect2(q.position, Vector2(q.size.x, 3)), col)
		if sobre or puesta:
			h.draw_rect(q, h.LIT if sobre else Color("8fd07a"), false, 2.0)
		h.draw_circle(q.position + Vector2(44, 46), 31, Color(0, 0, 0, 0.45))
		h.draw_arc(q.position + Vector2(44, 46), 31, 0, TAU, 32, Color(col, 0.8), 1.5)
		h.ico("w_" + k, q.position + Vector2(44, 46), 46, h.LIT if sobre else col)
		h.parrafo(d.n, q.position.x + 86, q.position.y + 34, q.size.x - 94, 19, h.WAX, 1.05, h.titulo)
		var coste = "%d maná" % int(d.mana) if d.get("mana", 0) else ("%d aguante" % int(d.st) if d.get("st", 0) else "sin coste")
		h.txt("Daño %d · %s" % [int(d.dmg), coste], q.position.x + 86, q.position.y + 74, 13, Color("c4a870"))
		var e: String = d.get("e", "")
		var c = e.findn("Clic derecho:")
		var basico = (e.substr(0, c) if c >= 0 else e).strip_edges()
		var y = q.position.y + 100
		y += h.parrafo(basico, q.position.x + 12, y, q.size.x - 24, 12, TEXTO, 1.2) + 4
		var derecho: String = h.PANEL_C._derecho(null, k, d)
		if derecho.length() > 105:
			derecho = derecho.substr(0, 102).strip_edges() + "…"
		h.parrafo("Clic der.: " + derecho, q.position.x + 12, y, q.size.x - 24, 12, APAGADO, 1.2)
		h.tecla_chica(q.end.x - 26, q.end.y - 26, str(i + 1))
		if sobre and h.PANEL_C._derecho(null, k, d).length() > 105:
			h.ficha_pendiente = k
	var y = r.end.y - 56
	for m in 2:
		var q = Rect2(r.position.x + 20 + m * 250, y, 240, 40)
		var actual: String = D.WP[P.w[m].b].n
		h.boton(q, "", func(): O.mano = m, 3 if O.mano == m else 0)
		h.ico("w_" + P.w[m].b, Vector2(q.position.x + 22, q.get_center().y), 28, h.LIT)
		h.txt("Mano %d: %s" % [m + 1, actual], q.position.x + 44, q.get_center().y + 5, 14, h.WAX)
	h.txt("Elige mano y después el arma", r.position.x + 530, y + 26, 14, APAGADO)
	h.boton(Rect2(r.end.x - 200, y, 180, 40), "Cerrar", j.cerrar_cartas, 1)
	if h.ficha_pendiente != "":
		h.ficha_arma(h.ficha_pendiente, h.raton() + Vector2(20, 10))
