class_name Enemigo
extends RefCounted
var T: Dictionary
var id := 0
var lv := 1
var x := 0.0
var z := 0.0
var yaw := 0.0
var sc := 1.0
var elite := 0
var m: Modelo
var st := 0
var st_t := 0.0
var done := false
var hp := 1.0
var vida := 1.0
var kx := 0.0
var kz := 0.0
var cd := 0.0
var slow := 0.0
var burn := 0.0
var flash := 0.0
var room := 0
var raised := 0
var rush := false
var invocado := 0
var ph := 0.0
var vuln := 0.0
var jav := 0
var visto := false

func r() -> float:
	return T.r * sc
var sangra := 0.0
var sangre := 0.0
var gota := 0.0
