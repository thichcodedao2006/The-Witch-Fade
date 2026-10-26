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
}

## Cách một modifier tác động lên chỉ số.
enum ModifierOp {
	FLAT,          # cộng thẳng: +20
	PERCENT_ADD,   # cộng phần trăm, các modifier loại này cộng với nhau: +0.15 = +15%
	MULTIPLY,      # nhân độc lập: ×0.6
}
