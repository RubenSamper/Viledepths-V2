class_name Azar
extends RefCounted
# mulberry32 y hash2 de gen.js: la misma semilla da la misma mazmorra que en el juego web
const M = 0xffffffff
var a := 0

func _init(seed_: int):
	a = seed_ & M

func f() -> float:
	a = (a + 0x6d2b79f5) & M
	var t: int = ((a ^ (a >> 15)) * (1 | a)) & M
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & M)) & M) ^ t
	return float((t ^ (t >> 14)) & M) / 4294967296.0

func i(lo: int, hi: int) -> int:
	return lo + int(floor(f() * (hi - lo + 1)))

func r(lo: float, hi: float) -> float:
	return lo + f() * (hi - lo)

func pick(arr: Array):
	return arr[int(floor(f() * arr.size()))]

static func hash2(x: int, y: int) -> int:
	var h: int = ((((x ^ 0x9e3779b9) & M) * 0x85ebca6b) & M) ^ ((((y + 0x7f4a7c15) & M) * 0xc2b2ae35) & M)
	h ^= h >> 15
	h = (h * 0x27d4eb2f) & M
	return (h ^ (h >> 13)) & M
