extends RefCounted
# modelos de los hechizos que no traían arma: flotan sobre la mano que lanza
const Geo = preload("res://scripts/geo.gd")

static func malla(b: String) -> ArrayMesh:
	var g = Geo.new()
	var C = func(h: String) -> Color: return Color(h)
	match b:
		"fuego":
			# pebetero de hierro con llamas
			g.cyl(0.042, 0.022, 0.03, 7, C.call("3a302a"), 0, -0.02, 0)
			g.tor(0.043, 0.006, TAU, C.call("8a6a3a"), 0, -0.004, 0, PI / 2)
			g.sph(0.026, C.call("ff8a20"), 0, 0.008, 0)
			g.cone(0.022, 0.085, 5, C.call("ff5a14"), 0, 0.052, 0)
			for i in 5:
				var a = TAU * i / 5
				g.cone(0.012, 0.05, 4, C.call("ffc040"), cos(a) * 0.024, 0.026, sin(a) * 0.024, sin(a) * 0.35, 0, -cos(a) * 0.35)
		"hielo":
			# racimo de cristales
			for q in [[0.0, 0.0, 0.0, 0.12, 0.022], [0.028, 0.35, -0.5, 0.075, 0.015], [-0.026, -0.3, 0.55, 0.08, 0.016], [0.006, 0.6, 0.2, 0.06, 0.012], [-0.008, -0.6, -0.25, 0.065, 0.013]]:
				var t = Basis.from_euler(Vector3(q[1], 0, q[2])) * Vector3(0, q[3] / 4, 0)
				g.cone(q[4], q[3] * 0.55, 6, C.call("cdf2ff"), q[0] + t.x, t.y + q[3] * 0.1, t.z, q[1], 0, q[2])
				g.cone(q[4], q[3] * 0.4, 6, C.call("6ab8e8"), q[0] - t.x * 0.6, -t.y * 0.6, -t.z * 0.6, q[1] + PI, 0, -q[2])
		"rayo":
			# vara de cobre con horquilla
			g.cyl(0.008, 0.011, 0.12, 6, C.call("4a3a2a"), 0, -0.04, 0)
			g.tor(0.016, 0.005, TAU, C.call("c88a48"), 0, 0.022, 0, PI / 2)
			for s in [-1.0, 1.0]:
				g.box(0.009, 0.055, 0.009, C.call("c88a48"), s * 0.018, 0.047, 0, 0, 0, -s * 0.55)
				g.box(0.009, 0.05, 0.009, C.call("e0b060"), s * 0.026, 0.092, 0, 0, 0, s * 0.3)
			g.sph(0.014, C.call("8ad0ff"), 0, 0.09, 0)
		"luz":
			# relicario: aro dorado con rayos
			g.tor(0.05, 0.007, TAU, C.call("e8c060"))
			g.sph(0.022, C.call("fff6c8"))
			for i in 8:
				var a = TAU * i / 8
				var l = 0.034 if i % 2 == 0 else 0.022
				g.cone(0.008, l, 4, C.call("ffdc80"), cos(a) * (0.056 + l / 2), sin(a) * (0.056 + l / 2), 0, 0, 0, a - PI / 2)
			g.box(0.008, 0.06, 0.008, C.call("a8843a"), 0, -0.085, 0)
		"vacio":
			# esfera negra con dos aros
			g.sph(0.038, C.call("14081e"))
			g.tor(0.06, 0.005, TAU, C.call("9a40e0"), 0, 0, 0, 1.2, 0.3)
			g.tor(0.074, 0.004, TAU, C.call("5a209a"), 0, 0, 0, 0.3, 1.3)
			for i in 4:
				var a = TAU * i / 4 + 0.4
				g.sph(0.008, C.call("d890ff"), cos(a) * 0.072, sin(a * 2) * 0.02, sin(a) * 0.072)
		"drenar":
			# corazón de sangre sujeto por garras de hueso
			g.sph(0.032, C.call("a8101e"), -0.012, 0.012, 0)
			g.sph(0.028, C.call("8a0a16"), 0.018, 0.006, 0)
			g.cone(0.032, 0.05, 6, C.call("7a0812"), 0, -0.028, 0, PI)
			for i in 4:
				var a = TAU * i / 4 + 0.6
				g.box(0.008, 0.055, 0.008, C.call("cfc4a8"), cos(a) * 0.043, -0.022, sin(a) * 0.043, sin(a) * 0.5, 0, -cos(a) * 0.5)
				g.cone(0.007, 0.045, 4, C.call("e8dcc0"), cos(a) * 0.045, 0.022, sin(a) * 0.045, -sin(a) * 0.55, 0, cos(a) * 0.55)
		_:
			return null
	return g.malla()
