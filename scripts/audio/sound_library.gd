## Bảng tên → SoundCue. Bản dùng chung: res://resources/audio/sound_library.tres
class_name SoundLibrary
extends Resource

## Tên gợi ý:
## UI: ui_click, ui_hover, ui_open, ui_close, quest_start, quest_complete, item_pickup
## Đánh trúng: hit, hit_kim, hit_moc, hit_thuy, hit_hoa, hit_tho, hit_dot, hit_reaction
## Player: player_hurt, player_death   ·   Quái: enemy_death, enemy_death_<id> (vd. enemy_death_bee)
## Skill: đặt đúng id skill (vd. "MOC-00", "HOA-09") → tự kêu khi ra skill
@export var cues: Dictionary[StringName, SoundCue] = {}

func get_cue(id: StringName) -> SoundCue:
	return cues.get(id)
