extends RefCounted
# panel de estadísticas y equipo (tecla C), como panel.js: Personaje, Equipo, Estadísticas, Dones y Grupo
const PESTANAS := ["Personaje", "Equipo", "Estadísticas", "Dones", "Grupo"]
const ALTD := {"giro": "Giro: vuelta entera que golpea todo a tu alrededor", "carga": "Carga: embistes hacia delante atropellando", "salto": "Salto: saltas y clavas el arma en el suelo", "cargado": "Disparo cargado: mantén y suelta, atraviesa a varios", "abanico": "Doble: lanzas dos a la vez"}
const VENENO := {0: "Puede quemar al golpear.", 1: "Puede envenenar al golpear.", 2: "Puede quemar al golpear.", 3: "Puede hacer sangrar al golpear.", 4: "Puede pudrir al golpear."}
const ORO := Color("c8b47f")
const TEXTO := Color("d8ccae")
const APAGADO := Color("9c8f74")

static func dibujar(h, j):
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(0.02, 0.012, 0.008, 0.55))
	var r = Rect2(h.W / 2 - 430, h.H / 2 - 320, 860, 640)
	h.caja_panel = r
	h.degradado(h._r(r), Color("2b221c"), Color("161211"))
	h.draw_rect(r, Color(0.56, 0.46, 0.3, 0.6), false, 2.0)
	h.draw_rect(r.grow(-5), Color(0.56, 0.46, 0.3, 0.25), false, 1.0)
	var C = D.CLS[j.P.cls]
	h.txt(C.n, r.position.x + 28, r.position.y + 42, 32, Color(C.col), h.titulo)
	h.txt("Clase · nivel %d" % j.P.lv, r.position.x + 28, r.position.y + 64, 15, APAGADO)
	h.boton(Rect2(r.end.x - 144, r.position.y + 18, 120, 36), "Cerrar · C", func(): j.cerrar_panel(), 0, 16)
	var x = r.position.x + 24
	var ancho = (r.size.x - 48 - 6 * (PESTANAS.size() - 1)) / PESTANAS.size()
	for i in PESTANAS.size():
		h.boton(Rect2(x + i * (ancho + 6), r.position.y + 78, ancho, 34), PESTANAS[i], func(): h.pestana = i, 3 if h.pestana == i else 0, 16)
	var c = Rect2(r.position.x + 24, r.position.y + 126, r.size.x - 48, r.size.y - 142)
	match h.pestana:
		0: _personaje(h, j, c)
		1: _equipo(h, j, c)
		2: _estadisticas(h, j, c)
		3: _dones(h, j, c)
		4: _grupo(h, j, c)

static func _num(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")

static func _pct(v: float) -> String:
	return "%d %%" % roundi(v * 100)

static func _personaje(h, j, c: Rect2):
	var P = j.P
	var C = D.CLS[P.cls]
	var col = Color(C.col)
	var q = Rect2(c.position, Vector2(c.size.x, 70))
	h.caja(q, Color(0, 0, 0, 0.3), Color(col, 0.45))
	h.ico("a%d" % int(P.cls), Vector2(q.position.x + 34, q.get_center().y), 42, col)
	h.txt("Tu habilidad · " + C.ab.n, q.position.x + 68, q.position.y + 24, 19, col, h.titulo)
	h.parrafo(C.ab.d, q.position.x + 68, q.position.y + 44, q.size.x - 240, 14, TEXTO, 1.2)
	h.txt("Recarga %s s" % _num(j.S.abCd), q.end.x - 14, q.position.y + 24, 14, APAGADO, null, 2)
	h.txt("Tecla " + h.nombre_tecla("ab"), q.end.x - 14, q.position.y + 46, 14, ORO, h.negrita, 2)
	h.txt("Tus armas", c.position.x, c.position.y + 96, 20, ORO, h.titulo)
	var aw = (c.size.x - 12) / 2.0
	for i in P.w.size():
		var w = P.w[i]
		var d = D.WP[w.b]
		var R = D.J.RAR[w.r]
		var a = Rect2(c.position.x + i * (aw + 12), c.position.y + 106, aw, c.size.y - 130)
		h.caja(a, Color(0, 0, 0, 0.28), Color(Color(R.c), 0.6 if i == P.cur else 0.25))
		var x = a.position.x + 12
		var an = a.size.x - 24
		h.ico("w_" + w.b, Vector2(x + 18, a.position.y + 28), 34, Color(R.c))
		h.parrafo(j.botin.nombre_arma(w), x + 44, a.position.y + 24, an - 48, 17, Color(R.c), 1.05, h.titulo)
		h.txt("En la mano" if i == P.cur else "A la espalda · " + h.nombre_tecla("swap"), x + 44, a.position.y + 58, 13, ORO)
		var y = a.position.y + 82
		var coste = ("%s de maná" % _num(d.mana)) if d.has("mana") else "%d de aguante" % int(d.get("st", 0))
		y += h.parrafo("%s · %s · %s" % [str(R.n).capitalize(), "Cura, sin daño" if d.has("heal") else "%d de daño" % roundi(j._dano_arma(w)), coste], x, y, an, 13, APAGADO, 1.25) + 8
		y = _pasivas(h, j, w, x, y, an)
		y = _golpe(h, x, y, an, "Clic izquierdo", _izquierdo(d))
		y = _golpe(h, x, y, an, "Clic derecho", _derecho(j, w.b, d))
		var extra = _poderes(j, w, d)
		if extra != "":
			h.parrafo("Rasgos · " + extra, x, y + 8, an, 13, APAGADO, 1.25)
	h.txt("%s moverte · %s cambiar de arma · %s frasco · %s usar · M mapa · %s cerrar" % ["WASD", h.nombre_tecla("swap"), h.nombre_tecla("flask"), h.nombre_tecla("use"), "C"], c.get_center().x, c.end.y - 4, 13, APAGADO, null, 1)

static func _golpe(h, x: float, y: float, an: float, t: String, desc: String) -> float:
	h.txt(t, x, y + 6, 14, ORO, h.negrita)
	return y + 24 + h.parrafo(desc, x, y + 24, an, 13, TEXTO, 1.25) + 4

static func _izquierdo(d: Dictionary) -> String:
	var e: String = d.get("e", "")
	for corte in ["Clic derecho:", "Con el botón secundario"]:
		var i = e.findn(corte)
		if i >= 0:
			e = e.substr(0, i)
	e = e.strip_edges()
	if e != "":
		return e
	if d.has("heal"):
		return "Lanza orbes que curan a un compañero al apuntar."
	match d.get("t", ""):
		"melee": return "Ataque cuerpo a cuerpo."
		"summon": return "Invoca criaturas que atacan al enemigo."
	return "Dispara un proyectil hacia donde apuntas."

static func _derecho(h_j, b: String, d: Dictionary) -> String:
	var e: String = d.get("e", "")
	var i = e.findn("Clic derecho:")
	if i >= 0:
		return e.substr(i + 13).strip_edges()
	var salt = D.cargar("iconos").salt
	if salt.has(b):
		var s = salt[b]
		return "%s (%d de maná)" % [s.get("n", "Magia"), int(s.mp)]
	if d.has("heal"):
		return "Curarte: un cuarto de tu vida (30 de maná)"
	if d.has("alt"):
		return ALTD.get(d.alt, str(d.alt))
	if d.get("t", "") == "melee":
		return "Bloquear: paras los golpes de frente; justo a tiempo, los devuelves"
	return "Onda: daña y empuja a tu alrededor"

static func _poderes(j, w: Dictionary, d: Dictionary) -> String:
	var p := []
	if d.get("leech", 0):
		p.append("Robo de vida base: %s %% del daño causado." % _num(d.leech * 100))
	if d.get("drain", 0):
		p.append("Drenaje: devuelve hasta %s %% del daño como vida." % _num(d.drain * 100))
	if d.get("crit", 0):
		p.append("Crítico propio: +" + _pct(d.crit))
	if d.get("bleed", 0):
		p.append(VENENO.get(int(d.get("c", 0)), ""))
	if d.get("ice", 0):
		p.append("Ralentiza a los enemigos al golpear.")
	if d.get("chain", 0):
		p.append("El rayo salta a %d objetivos adicionales." % int(d.chain))
	if d.get("hom", 0):
		p.append("Los proyectiles persiguen a los enemigos cercanos.")
	if d.get("pierce", 0):
		p.append("Sus proyectiles atraviesan enemigos.")
	if d.get("splash", 0):
		p.append("Explota en área al impactar.")
	return " ".join(p)

# pasivas que ha ganado el arma (cofre, mercader, altar): destacadas, una por línea
static func _pasivas(h, j, w: Dictionary, x: float, y: float, an: float) -> float:
	var lista: Array = w.get("a", [])
	if lista.is_empty():
		return y
	var alto := 26.0 + lista.size() * 18.0
	var r := Rect2(x - 4, y - 8, an + 8, alto)
	h.draw_rect(r, Color(0.55, 0.35, 0.85, 0.14))
	h.draw_rect(Rect2(r.position, Vector2(3, alto)), Color("b98cff"))
	h.txt("Pasiva extra" if lista.size() == 1 else "Pasivas extra", x + 6, y + 8, 14, Color("d8b8ff"), h.negrita)
	for i in lista.size():
		var a: Array = j.botin.AFX[lista[i]]
		var nombre: String = a[0]
		h.txt(nombre.left(1).to_upper() + nombre.substr(1) + ": " + a[1], x + 6, y + 26 + i * 18, 13, TEXTO)
	return y + alto + 8

static func _equipo(h, j, c: Rect2):
	var w = (c.size.x - 16) / 3.0
	var alto = (c.size.y - 16) / 3.0
	for i in j.botin.RANURAS.size():
		var tipo: String = j.botin.RANURAS[i][0]
		var nombre: String = j.botin.RANURAS[i][1]
		var it = j.P.eq[i]
		var q = Rect2(c.position.x + (i % 3) * (w + 8), c.position.y + (i / 3) * (alto + 8), w, alto)
		var col = Color(D.J.RAR[it.r].c) if it != null else Color("4e3a1c")
		h.caja(q, Color(0, 0, 0, 0.3 if it != null else 0.18), Color(col, 0.55))
		h.ico("e_" + tipo, Vector2(q.get_center().x, q.position.y + 28), 34, col)
		var y = q.position.y + 60
		if it == null:
			h.txt(nombre, q.get_center().x, y, 17, Color("7d715a"), h.titulo, 1)
			h.parrafo("Vacío: sale en los cofres", q.position.x + 10, y + 22, q.size.x - 20, 13, Color("6f6450"), 1.2, null, 1)
		else:
			y += h.parrafo(j.botin.EQB[it.b][0], q.position.x + 8, y, q.size.x - 16, 16, col, 1.05, h.titulo, 1)
			h.txt(nombre + " · " + D.J.RAR[it.r].n, q.get_center().x, y + 2, 12, APAGADO, null, 1)
			h.parrafo(j.botin.desc_equipo(it), q.position.x + 8, y + 20, q.size.x - 16, 12, TEXTO, 1.2, null, 1)

static func _filas(j) -> Array:
	var P = j.P
	var S = j.S
	var W = P.w[P.cur]
	var d = D.WP[W.b]
	var varios = d.get("n5", d.get("fan", 0))
	var uno = j._dano_arma(W) * S.dmg * (varios + S.salva if varios else 1)
	var rapido = S.fast * (1.15 if "prisa" in W.get("a", []) else 1.0)
	var crit = S.crit + d.get("crit", 0.0) + (0.12 if "filo" in W.get("a", []) else 0.0)
	var lento = d.has("slow")
	var ciclo = d.rate / rapido if lento else d.rate * S.tanda / rapido + S.pausa
	var golpes = 1.0 if lento else S.tanda - 1 + S.last
	var robo = S.leech + (0.04 if "sangre" in W.get("a", []) else 0.0) + (d.get("leech", 0.0) + d.get("drain", 0.0)) * S.hambre
	var tipo = {"melee": "golpe", "summon": "mordisco"}.get(d.get("t", ""), "disparo")
	var F = [["s_dmg", "Daño por " + tipo, str(roundi(uno))],
		["s_dmg", "Daño por segundo", str(roundi(uno * golpes / ciclo * (1 + crit * (S.critD - 1))))]]
	if not lento:
		F.append(["t_remate", "Golpes por tanda", "%d (el último × %s)" % [S.tanda, _num(S.last)]])
	F.append_array([["s_crit", "Probabilidad de crítico", _pct(crit)], ["c_letal", "Daño crítico", "× " + _num(S.critD)],
		["s_vida", "Vida", "%d / %d" % [ceili(P.hp), S.hp]], ["s_arm", "Daño que evitas", _pct(1 - S.red)],
		["s_st", "Aguante", "%d (+%s por segundo)" % [roundi(S.st), _num(S.stR)]], ["s_mp", "Maná", "%d (+%s por segundo)" % [roundi(S.mp), _num(S.mpR)]],
		["s_vel", "Velocidad", _num(S.sp) + " m/s"]])
	if S.cdr < 1:
		F.append(["ritmo", "Reducción de recarga", _pct(1 - S.cdr)])
	F.append_array([["ritmo", "Ataques por segundo", _num(rapido / d.rate)], ["s_dash", "Esquivas", "%d (%s s cada una)" % [S.dashN, _num(S.dashCd)]]])
	if robo:
		F.append(["t_sed", "Robo de vida", _pct(robo)])
	F.append(["a%d" % int(P.cls), D.CLS[P.cls].ab.n, "%s s de recarga" % _num(S.abCd)])
	if S.thorns:
		F.append(["t_puas", "Daño devuelto", str(roundi(S.thorns))])
	var t = int(P.get("t", 0.0))
	F.append_array([["s_kill", "Enemigos muertos", str(P.kills)], ["cirio", "Tiempo", "%d min %d s" % [t / 60, t % 60]]])
	return F

static func _estadisticas(h, j, c: Rect2):
	h.txt("Con %s en la mano" % j.botin.nombre_arma(j.P.w[j.P.cur]), c.position.x, c.position.y + 14, 17, ORO, h.titulo)
	var F = _filas(j)
	var mitad = ceili(F.size() / 2.0)
	var w = (c.size.x - 20) / 2.0
	var alto = minf(36.0, (c.size.y - 34) / mitad)
	for i in F.size():
		var q = Rect2(c.position.x + (i / mitad) * (w + 20), c.position.y + 28 + (i % mitad) * alto, w, alto - 4)
		h.draw_rect(q, Color(0, 0, 0, 0.28))
		h.ico(F[i][0], Vector2(q.position.x + 18, q.get_center().y), 20, ORO)
		h.txt(F[i][1], q.position.x + 36, q.get_center().y + 5, 15, TEXTO)
		h.txt(F[i][2], q.end.x - 10, q.get_center().y + 5, 15, Color("f0d9a0"), h.negrita, 2)

static func _dones(h, j, c: Rect2):
	var P = j.P
	if P.boons.is_empty():
		h.parrafo("Todavía no tiene dones. Se consiguen al subir de nivel, en cofres y en el altar.", c.position.x + 40, c.position.y + 60, c.size.x - 80, 17, APAGADO, 1.4, null, 1)
		return
	var claves = P.boons.keys()
	var cols = 2 if claves.size() <= 14 else 3
	var filas = ceili(claves.size() / float(cols))
	var w = (c.size.x - 8 * (cols - 1)) / cols
	var alto = minf(70.0, c.size.y / filas)
	var valores = D.cargar("iconos").dones
	for i in claves.size():
		var k = claves[i]
		var B = D.BOONS[k]
		var n = int(P.boons[k])
		var q = Rect2(c.position.x + (i % cols) * (w + 8), c.position.y + (i / cols) * alto, w, alto - 6)
		h.draw_rect(q, Color(0, 0, 0, 0.28))
		h.ico(k, Vector2(q.position.x + 22, q.get_center().y), 30, Color("ffd27a"))
		var v: String = valores[k][clampi(n, 1, valores[k].size()) - 1] if valores.has(k) and not valores[k].is_empty() else ""
		h.txt("%s ×%d" % [B.n, n], q.position.x + 44, q.position.y + 17, 15, Color("ffd27a"), h.titulo)
		h.txt(v, q.position.x + 44, q.position.y + 34, 12, Color("f0d9a0"), h.negrita)
		if alto >= 62:
			h.parrafo(B.d, q.position.x + 44, q.position.y + 50, q.size.x - 52, 11, APAGADO, 1.15)

# resumen de las armas y el equipo de los demás jugadores
static func _grupo(h, j, c: Rect2):
	if j.companeros.is_empty():
		h.parrafo("No hay más jugadores en la partida. Aquí verás las armas y el equipo de tus compañeros.", c.position.x + 60, c.position.y + 80, c.size.x - 120, 17, APAGADO, 1.4, null, 1)
		return
	var n = mini(j.companeros.size(), 3)
	var w = (c.size.x - 10 * (n - 1)) / n
	for i in n:
		var o = j.companeros[i]
		var C = D.CLS[o.cls]
		var q = Rect2(c.position.x + i * (w + 10), c.position.y, w, c.size.y)
		h.caja(q, Color(0, 0, 0, 0.28), Color(Color(C.col), 0.5))
		var x = q.position.x + 12
		var an = q.size.x - 24
		h.txt(o.nombre, x, q.position.y + 26, 21, Color(C.col), h.titulo)
		h.txt("%s · nivel %d" % [C.n, o.lv], x, q.position.y + 46, 13, APAGADO)
		var y = q.position.y + 76
		h.txt("Armas", x, y, 15, ORO, h.negrita)
		y += 12
		for k in o.w.size():
			var arma = o.w[k]
			var col = Color(D.J.RAR[arma.r].c)
			h.ico("w_" + arma.b, Vector2(x + 13, y + 18), 26, col)
			var alto = h.parrafo(j.botin.nombre_arma(arma), x + 34, y + 14, an - 34, 14, col, 1.05, h.titulo)
			var dano = "cura" if D.WP[arma.b].has("heal") else "%d de daño" % roundi(j._dano_arma(arma))
			h.txt(dano + (" · en la mano" if k == o.cur else ""), x + 34, y + 16 + alto, 12, APAGADO)
			y += maxf(40.0, alto + 26)
		y += 20
		h.txt("Equipo", x, y, 15, ORO, h.negrita)
		y += 10
		var puesto := false
		for k in o.eq.size():
			var it = o.eq[k]
			if it == null or y > q.end.y - 50:
				continue
			puesto = true
			var col = Color(D.J.RAR[it.r].c)
			h.ico("e_" + j.botin.RANURAS[k][0], Vector2(x + 11, y + 13), 20, col)
			y += maxf(26.0, h.parrafo(j.botin.EQB[it.b][0], x + 28, y + 18, an - 28, 13, col, 1.1) + 10)
		if not puesto:
			h.txt("Sin equipo", x, y + 18, 13, APAGADO)
		var dones := 0
		for v in o.boons.values():
			dones += int(v)
		h.txt("Dones: %d" % dones, x, q.end.y - 14, 13, Color("ffd27a"))
