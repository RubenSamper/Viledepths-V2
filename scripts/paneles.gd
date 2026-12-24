extends RefCounted
# Mapa grande (M, como mapa.js) y panel de personaje (C, como panel.js)
const ICONOS = {"altar": ["A", "ffe9a8"], "estatua": ["E", "ffd27a"], "shop": ["M", "7fe8d8"], "elite": ["É", "e0a0f4"], "exit": ["S", "ffb070"], "boss": ["J", "ff5a3a"]}

static func _t(h, p: Vector2, s: String, tam := 16, c := Color("e8dcc0"), ancho := -1.0, f: Font = null):
	h.draw_string(f if f else h.fuente, p, D.t(s), HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, c)

static func _parrafo(h, p: Vector2, s: String, ancho: float, tam := 14, c := Color("b8ad93")) -> float:
	s = D.t(s)
	var alto = h.fuente.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam).y
	h.draw_multiline_string(h.fuente, p, s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, -1, c)
	return alto

static func mapa(h, j):
	var F = j.F
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(0.02, 0.015, 0.01, 0.8))
	var cerca = func(r): return r.links.any(func(l): return j.vistas.has(l))
	var a := Vector2(1e9, 1e9)
	var b := Vector2(-1e9, -1e9)
	for r in F.rooms:
		if j.vistas.has(r.id) or cerca.call(r):
			a = a.min(Vector2(r.x0, r.y0))
			b = b.max(Vector2(r.x1 + 1, r.y1 + 1))
	if a.x > b.x:
		return
	var z: float = minf(minf(h.size.x * 0.7 / (b.x - a.x + 4), h.size.y * 0.7 / (b.y - a.y + 4)), 22.0)
	var o: Vector2 = h.size / 2 - (a + b) / 2 * z
	var casilla = func(i, k, c): h.draw_rect(Rect2(o + Vector2(i, k) * z, Vector2(z + 0.5, z + 0.5)), c)
	for c in F.corr:
		if j.vistas.has(c.a) or j.vistas.has(c.b):
			for p in c.cells:
				casilla.call(p[0], p[1], Color("5a4c34"))
	for r in F.rooms:
		var vista = j.vistas.has(r.id)
		if not vista and not cerca.call(r):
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
		if ICONOS.has(r.kind):
			var ic = ICONOS[r.kind]
			var p: Vector2 = o + Vector2(r.x, r.z) / Gen.T * z
			h.draw_circle(p, 11, Color("140e0a"))
			_t(h, p + Vector2(-5, 6), ic[0], 16, Color(ic[1]))
	for c in j.botin.cofres:
		if j.vistas.has(c.id) and not c.open:
			h.draw_rect(Rect2(o + Vector2(c.x, c.z) / Gen.T * z - Vector2(4, 3), Vector2(8, 6)), Color("f0c860"))
	var yo: Vector2 = o + Vector2(j.P.x, j.P.z) / Gen.T * z
	var d := Vector2(-sin(j.P.yaw), -cos(j.P.yaw))
	var l := Vector2(-d.y, d.x)
	h.draw_colored_polygon(PackedVector2Array([yo + d * 10, yo - d * 6 + l * 6, yo - d * 6 - l * 6]), Color("7fe8a8"))
	h.texto("Planta %d · %s" % [j.planta, F.nombre], 48, 28, Color("f0c860"))
	h.texto("A altar · E estatua · M mercader · É élite · S salida · J jefe · M para cerrar", h.size.y - 28, 15, Color("b8ad93"))
