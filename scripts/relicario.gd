extends RefCounted
# Las ultis del mercader oscuro: se compran, equipan y mejoran pagando con vida.
const Ultis = preload("res://scripts/ultis.gd")

var j
var _volver := Callable()

# lo que cuesta, en parte de la vida máxima
const COMPRA := 0.35
const MEJORA := 0.3
const ELEMENTO := 0.25

func _init(juego):
	j = juego

func abrir(volver := Callable()):
	if volver.is_valid():
		_volver = volver
	var P = j.P
	var U = j.ultis
	var cls := int(P.cls)
	var B = j.botin
	var ops := []
	for i in 3:
		var q: Array = Ultis.LISTA[cls][i]
		var c := Color(q[3])
		var lv: int = int(P.ulv[i])
		if not P.uown[i]:
			ops.append(B._op(q[0], q[1], _comprar.bind(i), c, not B._puede(COMPRA), q[2], "Comprar: %d de vida" % B._coste(COMPRA)))
		elif int(P.ulti) != i:
			ops.append(B._op(q[0], q[1], _equipar.bind(i), c, false, q[2], "Equipar · nivel %d" % lv))
		elif lv < 3:
			ops.append(B._op(q[0] + " ✓", "Equipada. Mejora: +25 % daño, +15 % duración, −12 % recarga", _mejorar.bind(i), c, not B._puede(MEJORA), q[2], "Nivel %d → %d: %d de vida" % [lv, lv + 1, B._coste(MEJORA)]))
		else:
			ops.append(B._op(q[0] + " ✓", "Equipada y al máximo", func(): pass, c, true, q[2], "Nivel 3"))
	if cls == 2:
		for i in range(1 if not P.elems[0] else 0, Ultis.ELEM.size()):
			var e: Array = Ultis.ELEM[i]
			var tiene: bool = P.elems[i]
			var puesto: bool = int(P.elem) == i
			var texto := "Elemento puesto en la Ventisca" if puesto else "Cambia el elemento de la Ventisca"
			var chip := "Puesto" if puesto else ("Equipar" if tiene else "%d de vida" % B._coste(ELEMENTO))
			ops.append(B._op(e[0], texto, _elemento.bind(i), Color(e[1]), puesto or not (tiene or B._puede(ELEMENTO)), ["dash", "c_letal", "h_frio", "h_nova"][i], chip))
	if int(P.ulti) >= 0:
		ops.append(B._op("Habilidad de clase", "Quita la ulti y vuelve a la habilidad de siempre", _equipar.bind(-1), Color("e8dcc0"), false, "a%d" % cls, "Quitar"))
	ops.append(B._op("Volver", "Al resto del género", _volver, Color("e8dcc0"), false, "puerta"))
	j.mostrar_cartas("Ultis del velo", "Tecla %s. Se pagan con sangre: tienes %d de %d de vida" % [j.hud.nombre_tecla("ab"), ceili(P.hp), j.S.hp], ops, true, {"tipo": "evento"})

func _comprar(i: int):
	j.botin._herirse(COMPRA)
	j.P.uown[i] = true
	Snd.sfx("pick")
	_equipar(i)

func _equipar(i: int):
	j.ultis.limpiar()
	j.P.ulti = i
	j.P.ab = 0.0
	Snd.sfx("unlock")
	abrir()
	j.meta.guardar()

func _mejorar(i: int):
	j.botin._herirse(MEJORA)
	j.P.ulv[i] = int(j.P.ulv[i]) + 1
	Snd.sfx("unlock")
	abrir()
	j.meta.guardar()

func _elemento(i: int):
	if not j.P.elems[i]:
		j.botin._herirse(ELEMENTO)
		j.P.elems[i] = true
	j.P.elem = i
	Snd.sfx("pick")
	abrir()
	j.meta.guardar()
