## Icon vẽ tay cho từng skill (theo id trong SkillData). Dùng khi SkillData.icon còn trống.
## Muốn đổi icon: gán SkillData.icon trong file .tres – icon trong .tres luôn được ưu tiên.
class_name TWFSkillIcons

const DIR := "res://assets/ui/Man_04_KyNang/05_Icon/"
const BY_ID := {
	&"MOC-00": "Icon_MOC-00_LaPhiDao.png",
	&"MOC-01": "Icon_MOC-01_RoiDayLeo.png",
	&"MOC-02": "Icon_MOC-02_ReTroi.png",
	&"MOC-04": "Icon_MOC-04_BaiGai.png",
	&"MOC-09": "Icon_MOC-09_RungGai.png",
	&"HOA-00": "Icon_HOA-00_TanLua.png",
	&"HOA-01": "Icon_HOA-01_PhongHoa.png",
	&"HOA-02": "Icon_HOA-02_HoaToc.png",
	&"HOA-03": "Icon_HOA-03_LocLua.png",
	&"HOA-07": "Icon_HOA-07_HoaNguc.png",
}

static func get_icon(data: SkillData) -> Texture2D:
	if data == null:
		return null
	if data.icon:
		return data.icon
	return by_id(data.id)

static func by_id(id: StringName) -> Texture2D:
	if BY_ID.has(id):
		return load(DIR + BY_ID[id]) as Texture2D
	return null

## Icon nút Sức mạnh theo bậc 1..3
static func power_icon(tier: int) -> Texture2D:
	return load(DIR + "Icon_Power_%d.png" % clampi(tier, 1, 3)) as Texture2D

static func essence_icon() -> Texture2D:
	return load(DIR + "Icon_Essence_Moc.png") as Texture2D
