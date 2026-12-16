class_name Num
extends RefCounted
## Formatiert grosse Zahlen: 950, 1.20K, 34.5M, 1.00B ... danach aa, ab, ...

const SUFFIXES: Array[String] = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


static func fmt(v: float) -> String:
	if is_nan(v) or is_inf(v):
		return "∞" if v > 0 else "0"
	var neg := v < 0.0
	v = absf(v)
	var s: String
	if v < 1000.0:
		if v < 10.0 and absf(v - roundf(v)) > 0.05:
			s = "%.1f" % v
		else:
			s = str(int(roundf(v)))
	else:
		var e := int(floorf(log(v) / log(1000.0)))
		var mant := v / pow(1000.0, e)
		if mant >= 999.95:
			mant /= 1000.0
			e += 1
		var suffix: String
		if e < SUFFIXES.size():
			suffix = SUFFIXES[e]
		else:
			var idx := e - SUFFIXES.size()
			suffix = char(97 + int(idx / 26.0) % 26) + char(97 + idx % 26)
		var pattern := "%.2f" if mant < 10.0 else ("%.1f" if mant < 100.0 else "%.0f")
		s = (pattern % mant) + suffix
	return ("-" if neg else "") + s


static func fmt_time(sec: float) -> String:
	var t := int(maxf(sec, 0.0))
	var h := int(t / 3600.0)
	var m := int((t % 3600) / 60.0)
	var s := t % 60
	if h > 0:
		return "%dh %02dm" % [h, m]
	if m > 0:
		return "%dm %02ds" % [m, s]
	return "%ds" % s


static func pct(v: float) -> String:
	return "%d%%" % int(roundf(v * 100.0))
