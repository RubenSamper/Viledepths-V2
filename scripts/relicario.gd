extends RefCounted
# El Relicario: el pedestal morado donde se compran, equipan y mejoran las ultis. En «Probar armas» es gratis.
const Ultis = preload("res://scripts/ultis.gd")

var j

func _init(juego):
	j = juego

func _libre() -> bool:
	return j.opciones.activa

# el pedestal, junto al altar (o junto a la entrada en la horda)
func colocar(nivel: Node3D):
	var F = j.F
	var centro := Vector2(F.start.x, F.start.z)
	for c in F.rooms[0].cols:
		if c.get("t", "") == "altar":
			centro = Vector2(c.x, c.z)
	var sitio = null
	var sala := 0
	for r in [3.6, 4.4, 5.2, 3.0, 6.0]:
		for i in 12:
			var a := i * TAU / 12 + 0.3
			var p: Vector2 = centro + Vector2(sin(a), cos(a)) * r
			var id: int = j._sala_de(p.x, p.y)
			if id < 0 or Vector2(p.x - F.start.x, p.y - F.start.z).length() < 2.2:
				continue
			var bien := true
			for q in [Vector2.ZERO, Vector2(1.1, 0), Vector2(-1.1, 0), Vector2(0, 1.1), Vector2(0, -1.1)]:
				var k: Vector2 = p + q
				bien = bien and F.cell_at(k.x, k.y) != -1 and not F.pit_at(k.x, k.y)
			bien = bien and not F.rooms[id].cols.any(func(c): return Vector2(c.x - p.x, c.z - p.y).length() < c.r + 1.0)
			if bien:
				sitio = p
				sala = id
				break
		if sitio != null:
			break
	if sitio == null:
		return
	F.rooms[sala].cols.append({"x": sitio.x, "z": sitio.y, "r": 0.6, "t": "relicario"})
	var n := Node3D.new()
	n.name = "Relicario"
	n.position = Gen.sube(Vector3(sitio.x, 0, sitio.y))
	nivel.add_child(n)
	var piedra := Ultis._solido(Color("3a3048"), 0.1, 0.9)
	var brillo := Ultis._solido(Color("c090ff"), 0.0, 0.4, Color("8a40ff"))
	var cil := func(r1: float, r2: float, h: float, y: float, mat: Material, lados := 8):
		var m := CylinderMesh.new()
		m.top_radius = r1
		m.bottom_radius = r2
		m.height = h
		m.radial_segments = lados
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position.y = y
		n.add_child(mi)
		return mi
	cil.call(0.55, 0.7, 0.2, 0.1, piedra)
	cil.call(0.28, 0.4, 0.8, 0.6, piedra)
	cil.call(0.5, 0.34, 0.18, 1.09, piedra)
	var cristal = cil.call(0.0, 0.2, 0.32, 1.78, brillo, 5)
	var abajo = cil.call(0.2, 0.0, 0.32, 1.46, brillo, 5)
	var gira: Tween = cristal.create_tween().set_loops()
	gira.tween_property(cristal, "rotation:y", TAU, 4.0).from(0.0)
	var gira2: Tween = abajo.create_tween().set_loops()
	gira2.tween_property(abajo, "rotation:y", TAU, 4.0).from(0.0)
	var luz := OmniLight3D.new()
	luz.light_color = Color("a060ff")
	luz.light_energy = 2.2
	luz.omni_range = 6
	luz.position.y = 1.9
	n.add_child(luz)
	var cartel := Label3D.new()
	cartel.text = D.t("El Relicario")
	cartel.font_size = 56
	cartel.pixel_size = 0.0045
	cartel.outline_size = 14
	cartel.modulate = Color("d8b8ff")
	cartel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cartel.position.y = 2.35
	n.add_child(cartel)

func abrir():
	var P = j.P
	var gratis := _libre()
	var U = j.ultis
	var cls := int(P.cls)
	var B = j.botin
	var ops := []
	if not (j.cartas_extra.get("relicario", false)):
		Snd.sfx("shop")
	for i in 3:
		var q: Array = Ultis.LISTA[cls][i]
		var c := Color(q[3])
		var lv: int = int(P.ulv[i])
		if not P.uown[i]:
			var precio := 0 if gratis else Ultis.COMPRA
			ops.append(B._op(q[0], q[1], _comprar.bind(i, precio), c, P.ash < precio, q[2], "Comprar: %d de ceniza" % precio if precio else "Gratis en pruebas"))
		elif int(P.ulti) != i:
			ops.append(B._op(q[0], q[1], _equipar.bind(i), c, false, q[2], "Equipar · nivel %d" % lv))
		elif lv < 3:
			var precio := 0 if gratis else int(Ultis.MEJORA[lv])
			ops.append(B._op(q[0] + " ✓", "Equipada. Mejora: +25 % daño, +15 % duración, −12 % recarga", _mejorar.bind(i, precio), c, P.ash < precio, q[2], "Nivel %d → %d: %d de ceniza" % [lv, lv + 1, precio]))
		else:
			ops.append(B._op(q[0] + " ✓", "Equipada y al máximo", func(): pass, c, true, q[2], "Nivel 3"))
	if cls == 2:
		for i in Ultis.ELEM.size():
			var e: Array = Ultis.ELEM[i]
			var tiene: bool = P.elems[i]
			var precio: int = 0 if (gratis or tiene) else int(e[3])
			var puesto: bool = int(P.elem) == i
			var texto := "Elemento puesto en la Ventisca" if puesto else "Cambia el elemento de la Ventisca"
			var chip := "Puesto" if puesto else ("Equipar" if tiene else ("%d de ceniza" % precio if precio else "Gratis en pruebas"))
			ops.append(B._op(e[0], texto, _elemento.bind(i, precio), Color(e[1]), puesto or P.ash < precio, ["dash", "c_letal", "h_frio", "h_nova"][i], chip))
	if int(P.ulti) >= 0:
		ops.append(B._op("Habilidad de clase", "Quita la ulti y vuelve a la habilidad de siempre", _equipar.bind(-1), Color("e8dcc0"), false, "a%d" % cls, "Volver"))
	j.mostrar_cartas("El Relicario", "Ultis (tecla %s). Tienes %d de ceniza" % [j.hud.nombre_tecla("ab"), P.ash], ops, true, {"tipo": "tienda", "relicario": true})

func _pagar(precio: int):
	j.P.ash -= precio
	Snd.sfx("coins" if precio else "pick")

func _comprar(i: int, precio: int):
	_pagar(precio)
	j.P.uown[i] = true
	_equipar(i)

func _equipar(i: int):
	j.ultis.limpiar()
	j.P.ulti = i
	j.P.ab = 0.0
	Snd.sfx("unlock")
	abrir()
	j.meta.guardar()

func _mejorar(i: int, precio: int):
	_pagar(precio)
	j.P.ulv[i] = int(j.P.ulv[i]) + 1
	abrir()
	j.meta.guardar()

func _elemento(i: int, precio: int):
	_pagar(precio)
	j.P.elems[i] = true
	j.P.elem = i
	abrir()
	j.meta.guardar()
