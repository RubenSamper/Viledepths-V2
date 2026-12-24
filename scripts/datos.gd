extends Node
# Datos del juego original (generados por herramientas/exportar.js)
var J = {}
var ET = []
var WP = {}
var CLS = []
var BOONS = {}
var DIFS = []
var BIOMES = []
var META = {}

func _enter_tree():
	J = cargar("juego")
	ET = J.ET
	# modo Horda: el ladrón que huye con el botín (no sale en las plantas normales)
	for t in ET:
		if t.k == "guerrero":
			var l: Dictionary = t.duplicate(true)
			l.merge({"k": "ladron", "n": "Ladrón de ceniza", "hp": 420, "sp": 7.3, "ai": "huye", "huye": 1, "md": t.get("md", t.k), "min": 9999, "cost": 9.0, "xp": 60}, true)
			ET.append(l)
			break
	WP = J.WP
	# Escarcha: en vez de carámbanos, un aliento de hielo continuo que ralentiza (pedido del usuario;
	# mismo daño y maná por segundo que el original)
	WP.hielo.merge({"t": "aliento", "rate": 0.1, "dmg": 4.2, "mana": 2.2, "rng": 8.0, "kn": 0.0, "cont": 1, "slow": 1,
		"e": "Mantén pulsado: llamarada de escarcha que daña y ralentiza todo lo que tiene delante. Clic derecho: Ventisca, congela y aturde a tu alrededor (28 de maná)"}, true)
	# Electricidad: chorro continuo sin combo, como la escarcha (mismo daño y maná por segundo que el original)
	WP.rayo.merge({"rate": 0.1, "dmg": 3.86, "mana": 2.77, "cont": 1, "slow": 1,
		"e": "Mantén pulsado: descarga eléctrica continua que salta a 2 enemigos cercanos. Clic derecho: Tormenta, un rayo que salta entre 5 enemigos (30 de maná)"}, true)
	CLS = J.CLS
	BOONS = J.BOONS
	DIFS = J.DIFS
	BIOMES = J.BIOMES
	META = J.META

func cargar(n):
	return JSON.parse_string(FileAccess.get_file_as_string("res://datos/%s.json" % n))

# color 0xRRGGBB
static func col(v, a := 1.0) -> Color:
	var i = int(v)
	return Color(((i >> 16) & 255) / 255.0, ((i >> 8) & 255) / 255.0, (i & 255) / 255.0, a)

# ---------- idioma
var lengua = load("res://scripts/idioma.gd").new()

func t(s: String) -> String:
	return lengua.t(s)
