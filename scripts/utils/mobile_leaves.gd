## Gói điện thoại: bỏ các thẻ lá bị che khuất trong tán cây, thân và vật liệu giữ nguyên. Bản máy tính không dùng.
## Lá cắt hình chồng 20–30 lớp nên GPU điện thoại phải tô mọi lớp; giữ lớp nhìn thấy thì tán vẫn kín mà nhẹ hơn nhiều.
class_name MobileLeaves
extends RefCounted

## Model → [số thẻ lá của model gốc, các thẻ được giữ (mỗi thẻ 1 bit, base64)].
## Do tools/mesh_bake/pick_visible_leaves.gd ghi, đừng sửa tay.
const KEEP := {
	"CommonTree_1": [960, "QAIAjQAKAAAMAAAAAAgAAAAPAAAACCAAyEACgIEFCYAkgMAoBACgIACAEMAAGBIgJCCAKASAgqI6AAwQIEAAAcEIAABpGwBQAgBIAAAIYR0AEUCBVRwIwBNBADkQgJAAAggJiEASCEJwgAKAGAdAIEAgEAIAiIAq"],
	"CommonTree_2": [669, "IARBIQkAFAAAACABMAEADPAAIAIWBMAAgABIIGUMgsoQIaUBACAwIIGRAgVagEhhIQAzQsCEEEIBZBASEAACsEIEgkwE6AEANiwCQFwAhhwAAB0S"],
	"CommonTree_3": [900, "wCGMCPQBCGABAMMAABgAHyAAAIOBgBCAygGCGYQAkJWQAGjcBABAqCUgAAdgSEDhAEACogiDiFEASNALWAiDrJUAgARCAHC0RKAMgkAA7QgBANYnAEEswANESRUARm2ECIw+AwCIPaABZ78EAKB9bQE="],
	"CommonTree_4": [393, "SAYIShCksFDTAwwICA4RTAGokAOAxkBBi0h5GYT4DoFeB10pYgDyo2r6wOA3kQBFmgA="],
	"CommonTree_5": [650, "JAAAJBAYcAQCRgEEDoAABoEDQLhMARDgSgAxcgAAoHAA1dobCBQiHQDscJBQIBUCATAIBAhlAGCFLIEgCgAA5g0gACECQhIBQRAiCgEI4JY0AA=="],
	"TwistedTree_1": [1176, "aDO84CFA4iCUgFskFZAIfaAGpX3PoGmAijIhGMKZLzClEQINFCUWnRQKmtQGFABy9QZqAagU0A2oSohdSBxSjCMIJIEwiQgADAoFBXgA2RMVjwiYABBPeKhJE8cBQQEx/EGaoAIkaSEYZhUAACgG0QEYhAaAseIgEFMkDQEK4oiRxCEAJBoIQ8MJIdVMFTDJYYq4"],
	"TwistedTree_2": [1172, "gXNQ82zFM4KhqAKMklSJQQcAGAc5TQ1covZqqCBU2BkYkqTPySJkFik0JBLmzyIFOwsyVAQL7FJKQCsyADFBuGAl5VZGA41oAwXAIAMGgJCBKAMPEOFboAaTTgEVIQIIUM4mIAgQoS3LFhEwQgwbE6kVDoGkNidEYkBNKBFKKIiDUAIFaR8QsxIMh1IBEmUTlKAA"],
	"TwistedTree_3": [1350, "BsojSRgVEUgIMJTFEEnCxEjRRCqgqtikpCS4RIEb8xYcAYAA9VsgkCAGDFpAExhQFy9gEYCCISEhCFVLwm2ShkTzKXoV6FTwEGyjogi+QHwBAI2E0A+ggEEYNhphjJQDiQJAYAykAKbwyBAki6Io6BLBAXnyaIIDCIRMbQBoYgY1GdIGQQSUAiygijEQiyfUoZGBUBCQQBBpQwrgIBOUALCYYkh0AuEKCQ=="],
	"TwistedTree_4": [1350, "cQWEIIXCAWLAHAQANCCoFAnVRhHWoWKC8TCBjilCIA+IABDwIyAQMjiEgnpgtCR4DoQ+gRmEIhgOshwKkEIBAQwIBRiSgcIhYiRFgaEWMIFIKFSExflgRwRwJCADyJDmHNgVUwIiEISWSA9BUaRYArmkBpAVKFDT/MVchN2F0SxqCggVQArgZGgIFIQEDMOgVOhAWIK5tIkCMoFoM5MIBNhgnUIrGACCDg=="],
	"TwistedTree_5": [1511, "EQAeIEABA8ASlAWaLAAIAEwEZgCiEgAGCAgASAWsUAAINQQrCiAUVASAZQ8AClEDgkoYQAQ4sEOAAI1BJEAgDSAECAHQBBABgCEJgQEEwJcAQIFAAAAcSwIEgACiJHQKBRAkKQFwkKAUZAEQEgEEJoAAkaEywoEEbIBkQYABDAoQQQAAQJCABUSgBEBAEDShACAAJgAAARw0BwQGIhBEGQEgCpgQJZBgUEIBAQACA0wAJCAgAAoABOEAAIFA"],
}
## Mỗi thẻ lá là 2 tam giác liền nhau trong danh sách đỉnh.
const CARD := 6


## Bản ít lá của cây, hoặc chính mesh đó nếu không phải cây lá dày (hay model đã đổi mà chưa chạy lại công cụ).
static func thin(item: String, mesh: Mesh) -> Mesh:
	var name_parts := item.split("_")
	if mesh == null or name_parts.size() < 2 or not KEEP.has(name_parts[0] + "_" + name_parts[1]):
		return mesh
	var keep: Array = KEEP[name_parts[0] + "_" + name_parts[1]]
	var last := mesh.get_surface_count() - 1
	if last < 1 or (mesh as ArrayMesh).surface_get_array_index_len(last) != int(keep[0]) * CARD:
		return mesh
	var bits := Marshalls.base64_to_raw(keep[1])
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		if i == last:
			var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for card in int(keep[0]):
				if bits[card / 8] >> (card % 8) & 1:
					kept.append_array(all.slice(card * CARD, (card + 1) * CARD))
			arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out
