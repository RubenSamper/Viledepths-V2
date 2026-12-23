extends RefCounted
# Color de piel y de traje de cada personaje. La posición 0 de cada lista es el original.
const PIELES := [null, Color("f3d3bd"), Color("e3b08c"), Color("c68a64"), Color("9c6a48"), Color("6e4832"), Color("47301f")]
const TRAJES := [null, Color("8c1c1c"), Color("22468c"), Color("24682f"), Color("52267e"), Color("23232b"), Color("bdb49c"), Color("a87c1e")]
# claridad media de la tela original de cada clase, para conservar sus sombras al teñir
const CLARIDAD := [0.22, 0.14, 0.11, 0.26, 0.1]

static func de(meta, cls: int) -> Array:
	var v: Array = meta.d.get("aspecto", {}).get(str(cls), [0, 0])
	return [clampi(int(v[0]), 0, PIELES.size() - 1), clampi(int(v[1]), 0, TRAJES.size() - 1)]

static func poner(meta, cls: int, cual: int, i: int):
	var v := de(meta, cls)
	v[cual] = i
	var todos: Dictionary = meta.d.get("aspecto", {})
	todos[str(cls)] = v
	meta.d.aspecto = todos
	meta.guardar()

static func es_prenda(c: Color, cls: int) -> bool:
	var r := c.r8
	var g := c.g8
	var b := c.b8
	match cls:
		0:
			return r > 64 and g < r * 0.45 and b < r * 0.45
		1:
			return g > r * 1.3 and g > b * 1.2
		2:
			return r > 32 and r > g * 2.5
		3:
			return (b > r * 1.15 and g > r) or (r >= 48 and r <= 120 and g >= r * 0.76 and g <= r * 0.9 and b >= r * 0.62 and b <= r * 0.82)
		4:
			return b > r * 1.3 and b > g * 1.3
	return false

static func _cara(c: Color, cls: int) -> bool:
	var r := c.r8
	var g := c.g8
	var b := c.b8
	if cls == 4:   # el nigromante ya la lleva pálida
		return absi(r - 128) < 30 and absi(g - 122) < 30 and absi(b - 102) < 30
	# solo el tono exacto de la cara; ojos (verdosos o negros), cejas y pelo quedan como están
	if r >= 8 and r <= 12 and g >= 5 and r > g and g >= b and r - b >= 2:
		return true
	return cls == 3 and r > 128 and g > r * 0.73 and g < r * 0.81 and b > r * 0.55 and b < r * 0.66

static func tenir(c: Color, cls: int, traje: int) -> Color:
	if traje == 0 or not es_prenda(c, cls):
		return c
	var f := clampf(c.get_luminance() / CLARIDAD[cls], 0.45, 1.7)
	var t: Color = TRAJES[traje]
	return Color(t.r * f, t.g * f, t.b * f).clamp()

# color de un vértice del cuerpo
static func vertice(c: Color, en_cabeza: bool, cls: int, piel: int, traje: int) -> Color:
	if piel > 0 and en_cabeza and _cara(c, cls):
		return PIELES[piel]
	return tenir(c, cls, traje)
