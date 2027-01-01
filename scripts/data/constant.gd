class_name Constants
extends RefCounted

enum Element { NONE, KIM, MOC, THUY, HOA, THO }

enum SkillCategory { BASIC, ATTACK, CONTROL, TRAP_ZONE, SUPPORT_MOBILITY, ULTIMATE }

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

enum StackRule { ADD_STACK, REFRESH, KEEP_HIGHEST }

enum BossRule { NORMAL, IMMUNE, CONVERT_TO_SLOW, HALF_EFFECT }

enum GameState { PLAYING, PAUSED, DIALOGUE, MENU, LOADING }

## Các chỉ số mà modifier có thể tác động.
enum Stat {
	MAX_HEALTH,
	MAX_MANA,
	MANA_REGEN,
	SPELL_DAMAGE,      # "Sát thương phép" trong công thức, mốc 100
	DEFENSE,
	MOVE_SPEED,
	DAMAGE_DEALT,      # hệ số sát thương gây ra (mặc định 1.0)
	DAMAGE_TAKEN,      # hệ số sát thương nhận vào (mặc định 1.0)
	DAMAGE_KIM,        # hệ số sát thương theo từng hệ (mặc định 1.0)
	DAMAGE_MOC,
	DAMAGE_THUY,
	DAMAGE_HOA,
	DAMAGE_THO,
	# Thêm chỉ số mới ở CUỐI: file .tres lưu theo số thứ tự.
	ATTACK_SPEED,      # tốc độ đánh thường (mặc định 1.0)
	COOLDOWN,          # hệ số hồi chiêu kỹ năng (mặc định 1.0; 0.8 = hồi nhanh hơn 20%)
	POISON_DAMAGE,     # sát thương hiệu ứng Độc mình gây ra (mặc định 1.0)
	POISON_DURATION,   # thời gian hiệu ứng Độc mình gây ra (mặc định 1.0)
	ENTANGLE_DURATION, # thời gian Quấn quanh mình gây ra (mặc định 1.0)
}

## Cách một modifier tác động lên chỉ số.
enum ModifierOp {
	FLAT,          # cộng thẳng: +20
	PERCENT_ADD,   # cộng phần trăm, các modifier loại này cộng với nhau: +0.15 = +15%
	MULTIPLY,      # nhân độc lập: ×0.6
}

## Số thứ tự lớp va chạm 3D (1–32), khớp Project Settings > Layer Names > 3D Physics.
class Layers:
	const WORLD := 1
	const ENEMY := 4
	const SKILL_WALL := 9        # khối cản do skill tạo (Rễ Trói): quái đất va, người chơi / quái bay đi xuyên

## Tên group dùng chung trong dự án. Luôn dùng hằng số này thay vì gõ chuỗi,
## để gõ sai tên thì Godot báo lỗi ngay thay vì lặng lẽ không chạy.
class Groups:
	const PLAYER := &"player"               # Player: AreaExit, quái tìm mục tiêu
	const ENEMY := &"enemy"                 # Quái, hình nộm: skill tìm mục tiêu gần nhất
	const NPC := &"npc"                     # NPC: hội thoại, Karma
	const SAVEABLE := &"saveable"           # Node có get_save_key/get_save_data/load_save_data
	const INTERACTABLE := &"interactable"   # Rương, cửa, điểm nghỉ: phím tương tác
	const BURNABLE := &"burnable"           # Dây leo khô, cỏ khô, tổ côn trùng
	const CAMERA_RIG := &"camera_rig"       # Camera nhận lệnh rung (SkillInstance.shake_camera)
	const QUEST_TARGET := &"quest_target"   # Dấu nhiệm vụ, dấu cửa hàng: HudBinder vẽ lên minimap
	const DISCOVERY_ZONE := &"discovery_zone" # Vùng khám phá: HudBinder ghi tên lên minimap khi đã đến
	const WORLD_HOLD := &"world_hold"       # Đứng hình khi cutscene giữ thế giới (quái, đạn…)

## Tên chuẩn của animation (không gồm hướng). BaseCharacter tự ghép thêm
## hậu tố hướng: "run" → "run_down", "run_left"…
class Anim:
	const IDLE := "idle"
	const RUN := "run"
	const ATTACK := "attack"
	const HURT := "hurt"
	const DEAD := "dead"
	const DASH := "dash"
	const JUMP := "jump"
	const FALL := "fall"
	const WALK := "walk"
	const SPRINT := "sprint"
	const SCARED := "scared"
