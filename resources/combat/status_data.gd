class_name StatusData
extends Resource

## Định nghĩa một hiệu ứng trên mục tiêu: khống chế (Trói, Chậm) hoặc trạng thái mồi (Gai, Ký Sinh).
## StatusComponent đọc resource này để áp modifier, DoT, khóa di chuyển và hiện VFX.

## Điểm neo của VFX trên mục tiêu.
enum VfxAnchor { FEET, CENTER, HEAD }

@export var id: StringName = &""
@export var display_name := ""
@export var element: Constants.Element = Constants.Element.NONE
@export var duration := 1.5
@export var max_stacks := 1
@export var stack_rule: Constants.StackRule = Constants.StackRule.REFRESH
## Thẻ để phản ứng đọc, vd. &"root", &"thorn", &"leech"
@export var tags: Array[StringName] = []
## true: thời gian bị nhân hệ số khống chế của ElementChart (+25% khi khắc…)
@export var is_control := false

@export_group("Tác dụng")
## Modifier áp lên StatsComponent của mục tiêu trong lúc hiệu ứng còn.
@export var modifiers: Array[StatModifier] = []
## true: giá trị modifier nhân với số tầng (Gai: +5% sát thương nhận mỗi tầng).
@export var modifiers_scale_with_stacks := false
## Mục tiêu không di chuyển được (Trói). Vẫn tấn công tại chỗ.
@export var blocks_movement := false
## Mục tiêu không di chuyển và không ra đòn (Choáng, Ngủ). Tự tính là khóa di chuyển.
@export var blocks_actions := false
## Sát thương mỗi giây, mỗi tầng (Ký Sinh 8, Thiêu đốt 6).
@export var damage_per_second := 0.0
@export var tick_interval := 1.0
## Tỉ lệ sát thương DoT hồi lại cho người gây hiệu ứng (Ký Sinh 0.5).
@export var heal_source_ratio := 0.0
## Sau khi hết, mục tiêu miễn hiệu ứng này trong N giây (Trói: 3 s).
@export var immunity_after := 0.0
## Trúng sát thương trực tiếp (không phải DoT Độc / Cháy) thì mất hiệu ứng ngay (Ngủ: tỉnh dậy).
@export var break_on_direct_hit := false

@export_group("Boss")
@export var boss_rule: Constants.BossRule = Constants.BossRule.NORMAL
## Dùng khi boss_rule = CONVERT_TO_SLOW (Trói → Chậm 30%).
@export var boss_replacement: StatusData
## Nhân thời gian hiệu ứng trên boss / mini-boss (Ngủ 3 s: boss × 0,333 = 1 s, mini-boss × 0,5 = 1,5 s).
@export var boss_duration_mult := 1.0
@export var miniboss_duration_mult := 1.0

@export_group("VFX")
## Scene VFX gắn lên mục tiêu suốt thời gian hiệu ứng (ưu tiên hơn vfx_frames).
@export var vfx_scene: PackedScene
@export var vfx_frames: SpriteFrames
@export var vfx_animation: StringName = &""
@export var vfx_pixel_size := 0.035
## Offset pixel của sprite (đặt chân sprite trùng gốc node).
@export var vfx_offset := Vector2.ZERO
## Độ cao (m) so với chân mục tiêu.
## Điểm neo trên mục tiêu: chân (rễ, vòng Chậm), giữa thân (Gai, Ký Sinh), đầu (Choáng).
@export var vfx_anchor: VfxAnchor = VfxAnchor.HEAD
@export var vfx_height := 0.0
## Hạt bay từ mục tiêu về người gây hiệu ứng mỗi nhịp hồi máu.
@export var tick_particle: Texture2D
