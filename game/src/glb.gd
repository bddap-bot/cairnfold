class_name Glb


static func json(bytes: PackedByteArray) -> Dictionary:
	return JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())


static func bin(bytes: PackedByteArray) -> PackedByteArray:
	var length := bytes.decode_u32(12)
	return bytes.slice(28 + length, 28 + length + bytes.decode_u32(20 + length))


## The core reads a count or an index only as an integer, and Godot's JSON parses every number as a float.
static func _integral(v: Variant) -> Variant:
	if v is float and is_finite(v) and v == floorf(v) and absf(v) < 9007199254740992.0:
		return int(v)
	if v is Array:
		return (v as Array).map(_integral)
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _integral(v[k])
		return out
	return v


static func pack(doc: Dictionary, binary: PackedByteArray) -> PackedByteArray:
	var text := JSON.stringify(_integral(doc), "", false, true).to_utf8_buffer()
	while text.size() % 4:
		text.append(0x20)
	var body := binary.duplicate()
	while body.size() % 4:
		body.append(0)
	var out := PackedByteArray()
	out.resize(12)
	out.encode_u32(0, 0x46546C67)
	out.encode_u32(4, 2)
	out.encode_u32(8, 28 + text.size() + body.size())
	for chunk: Array in [[text, 0x4E4F534A], [body, 0x004E4942]]:
		var head := PackedByteArray()
		head.resize(8)
		head.encode_u32(0, (chunk[0] as PackedByteArray).size())
		head.encode_u32(4, chunk[1])
		out.append_array(head + chunk[0])
	return out
