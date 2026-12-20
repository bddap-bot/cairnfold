class_name Speech
extends RefCounted

## Short-lag autocorrelation describes the spectral envelope independently of volume.
## Mean normalized correlations of eSpeak NG en-us at 125 wpm, 20 ms windows
## every 10 ms sampled at 12 kHz, in descriptor order (silence uses the noise floor).
const TEMPLATES := [
	[0.9341, 0.8728, 0.8190, 0.7740, 0.7389, 0.7091, 0.6676, 0.6328, 0.5973, 0.5739, 0.5658, 0.5769], # p
	[0.0196, -0.1563, -0.1861, -0.0962, -0.0200, -0.0661, -0.0015, 0.0687, 0.0495, 0.0731, -0.0750, -0.0549], # f
	[-0.3391, 0.0265, -0.0907, -0.0631, 0.0511, -0.0436, 0.1758, -0.1458, 0.1007, -0.0994, -0.0277, 0.0639], # T
	[0.2193, 0.4939, 0.3450, 0.3400, 0.3604, 0.3112, 0.3822, 0.1854, 0.2957, 0.2348, 0.2457, 0.2959], # t
	[0.7245, 0.6284, 0.6252, 0.5829, 0.6797, 0.6836, 0.5407, 0.5103, 0.4678, 0.4777, 0.5522, 0.4793], # k
	[0.0061, -0.0141, 0.1506, 0.3419, 0.2912, 0.1646, 0.1225, 0.1497, 0.1173, 0.2564, 0.2353, 0.1154], # tS
	[-0.5705, 0.1464, 0.0872, -0.2005, 0.1890, -0.1388, 0.0813, -0.0180, -0.0501, 0.0925, -0.0845, 0.0577], # s
	[0.9729, 0.9276, 0.8695, 0.8005, 0.7258, 0.6421, 0.5474, 0.4456, 0.3405, 0.2362, 0.1372, 0.0473], # n
	[0.7871, 0.4329, 0.1996, 0.0781, 0.0376, 0.0996, 0.1530, 0.0835, -0.0271, -0.1549, -0.3607, -0.5968], # 3:
	[0.8455, 0.5299, 0.1923, -0.1455, -0.4328, -0.5657, -0.5226, -0.3740, -0.1897, -0.0502, 0.0083, 0.0211], # A:
	[0.8207, 0.5275, 0.3433, 0.2379, 0.1395, 0.0300, -0.1242, -0.3003, -0.4503, -0.5798, -0.6496, -0.5515], # E
	[0.6935, 0.3862, 0.5367, 0.7190, 0.5813, 0.3829, 0.3121, 0.2509, 0.2075, 0.1687, 0.0493, -0.0935], # i:
	[0.8830, 0.6235, 0.3198, -0.0050, -0.3355, -0.5916, -0.6816, -0.6260, -0.4906, -0.3148, -0.1178, 0.0657], # O:
	[0.8784, 0.6953, 0.5862, 0.5067, 0.4261, 0.3789, 0.3152, 0.2107, 0.1337, 0.0592, -0.0889, -0.2985], # u:
]
const RATE := 12000.0
const WINDOW := 240
var viseme := 0
var voice := 0.0
var _samples := PackedFloat32Array()
var _next := 0.0


func reset() -> void:
	_samples.clear()
	_next = 0.0
	voice = 0.0
	viseme = 0


func listen(frames: PackedVector2Array, rate: float) -> void:
	while _next < frames.size():
		var frame := frames[int(_next)]
		_samples.append((frame.x + frame.y) * 0.5)
		_next += rate / RATE
		if _samples.size() == WINDOW:
			_classify()
			_samples.clear()
	_next -= frames.size()


func _classify() -> void:
	var energy := 0.0
	for x in _samples:
		energy += x * x
	var rms := sqrt(energy / WINDOW)
	if rms < 0.003:
		voice = 0.0
		viseme = 0
		return
	voice = minf(1.0, rms * 10.0)
	var distances := PackedFloat32Array()
	distances.resize(TEMPLATES.size())
	for lag in range(1, 13):
		var correlation := 0.0
		for i in range(lag, WINDOW):
			correlation += _samples[i] * _samples[i - lag]
		correlation /= energy
		for j in TEMPLATES.size():
			var d: float = correlation - TEMPLATES[j][lag - 1]
			distances[j] += d * d
	viseme = 1
	for j in range(1, distances.size()):
		if distances[j] < distances[viseme - 1]:
			viseme = j + 1
