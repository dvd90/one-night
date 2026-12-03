class_name CombatantVisual
extends Node3D
## Animated human body for any Combatant: the shared CC0 mannequin
## (assets/characters/mannequin.glb, Quaternius Universal Animation Library),
## dressed by shaders/character.gdshader and driven from the parent's state.
##
## Lives on the `Visual` child of a Combatant scene. Clips advance on the
## physics tick so they freeze with hitstop.
# ponytail: clips are picked straight from state, no AnimationTree or blend
# spaces. Add one when moves need to blend (strafe, upper-body attacks).

const MODEL := preload("res://assets/characters/mannequin.glb")
const SHADER := preload("res://shaders/character.gdshader")
const HIT_FLASH := Color(1.0, 1.0, 1.0)
const TELEGRAPH_FLASH := Color(1.0, 0.25, 0.15)
const DARK := Color(0.08, 0.08, 0.1)
const BLEND := 0.12
## Ground speed the jog clip was animated for, metres per second.
const JOG_SPEED := 4.0
## Seconds into each attack clip where the blow lands; clips are sped up or
## slowed so that moment meets the end of the move's startup.
const IMPACT_AT: Dictionary[StringName, float] = {
	&"Punch_Jab": 0.27, &"Punch_Cross": 0.37, &"Sword_Attack": 0.6,
}

@export_group("Outfit")
## Vest or jacket: the gang's colours.
@export var vest_color := Color(0.45, 0.12, 0.1)
@export var skin_color := Color(0.78, 0.56, 0.42)
@export var pants_color := Color(0.2, 0.27, 0.45)
## Headband (and the beanie, when worn).
@export var accent_color := Color(0.95, 0.55, 0.1)
## Vest over bare arms (true) or a sleeved jacket (false).
@export var bare_arms: bool = true
@export var hat: bool = false
@export_group("")
## Uniform size multiplier (bruiser and boss are bigger).
@export var build_scale: float = 1.0
## Enemies glow during attack startup so the swing reads before it lands.
@export var telegraph: bool = false

var _material := ShaderMaterial.new()
var _flash := Color.WHITE
var _flash_amount: float = 0.0
var _swing: int = 0
var _was_attacking: bool = false
var _last_attack_tick: int = 0
var _last_hitstun: int = 0
var _clip: StringName = &""

var _animation: AnimationPlayer
var _weapon: MeshInstance3D

@onready var _combatant: Combatant = get_parent()


func _ready() -> void:
	var model: Node3D = MODEL.instantiate()
	model.scale = Vector3.ONE * build_scale
	add_child(model)
	_animation = model.find_children("*", "AnimationPlayer", true, false)[0]
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]

	_material.shader = SHADER
	_material.set_shader_parameter(&"vest_color", vest_color)
	_material.set_shader_parameter(&"sleeve_color", skin_color if bare_arms else vest_color)
	_material.set_shader_parameter(&"skin_color", skin_color)
	_material.set_shader_parameter(&"pants_color", pants_color)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _material

	# Hair or beanie, plus the gang headband, riding on the head bone.
	var head := _attach(skeleton, "DEF-head")
	var hair := SphereMesh.new()
	hair.radius = 0.118
	hair.height = 0.125
	hair.radial_segments = 10
	hair.rings = 5
	hair.is_hemisphere = true
	_add(head, hair, Vector3(0.0, 0.1, -0.012), accent_color if hat else DARK)
	var band := CylinderMesh.new()
	band.top_radius = 0.119
	band.bottom_radius = 0.119
	band.height = 0.035
	band.radial_segments = 10
	_add(head, band, Vector3(0.0, 0.09, -0.012), accent_color)
	# Held weapon: a stick in the right hand, shown while a weapon is equipped.
	_weapon = _box(
		_attach(skeleton, "DEF-hand.R"), Vector3(0.05, 0.8, 0.05), Vector3(0.0, 0.08, 0.3), DARK
	)
	_weapon.rotation.x = PI * 0.5
	_weapon.visible = false
	_combatant.weapon_changed.connect(_on_weapon_changed)
	_play(&"Idle")


func _physics_process(_delta: float) -> void:
	_update_tint()
	# Hitstop is the impact freeze: hold the pose.
	_animation.speed_scale = 0.0 if _combatant.hitstop_remaining > 0 else 1.0
	var attacking := _combatant.state == Combatant.State.ATTACK
	var new_swing := attacking \
			and (not _was_attacking or _combatant.attack_tick < _last_attack_tick)
	_was_attacking = attacking
	_last_attack_tick = _combatant.attack_tick
	var new_hit := _combatant.hitstun_remaining > _last_hitstun
	_last_hitstun = _combatant.hitstun_remaining

	match _combatant.state:
		Combatant.State.IDLE:
			_play(&"Idle")
		Combatant.State.MOVE:
			var speed := Vector2(_combatant.velocity.x, _combatant.velocity.z).length()
			_play(&"Jog_Fwd", clampf(speed / (JOG_SPEED * build_scale), 0.5, 2.0))
		Combatant.State.ATTACK:
			if new_swing and _combatant.current_move != null:
				_swing += 1
				_play_attack(_combatant.current_move)
		Combatant.State.BLOCK:
			_play(&"Punch_Enter", 2.5)
		Combatant.State.DODGE:
			var seconds := float(_combatant.data.dodge_duration_ticks) / 60.0
			_play(&"Roll", _animation.get_animation(&"Roll").length / seconds)
		Combatant.State.HITSTUN:
			if new_hit or _clip not in [&"Hit_Chest", &"Hit_Head"]:
				_play(&"Hit_Head" if _swing % 2 == 0 else &"Hit_Chest", 1.0, true)
				_swing += 1
		Combatant.State.DOWN:
			_play(&"Death01", 1.8)


func _play_attack(move: MoveData) -> void:
	var clip: StringName = &"Sword_Attack"
	if not move.guard_break:
		clip = &"Punch_Jab" if _swing % 2 == 0 else &"Punch_Cross"
	var startup := maxf(float(move.startup_ticks) / 60.0, 0.05)
	_play(clip, clampf(IMPACT_AT[clip] / startup, 0.8, 4.0), true)


## Cross-fades to `clip`. A clip already playing is left alone unless `restart`.
func _play(clip: StringName, speed: float = 1.0, restart: bool = false) -> void:
	if clip == _clip and not restart:
		# Keep the jog in step with ground speed without restarting it.
		if _animation.is_playing():
			_animation.play(clip, BLEND, speed)
		return
	_clip = clip
	_animation.play(clip, BLEND, speed)
	if restart:
		_animation.seek(0.0)


func _update_tint() -> void:
	var flash := HIT_FLASH
	var amount := 0.0
	var hurt := _combatant.state in [Combatant.State.HITSTUN, Combatant.State.DOWN]
	if hurt and _combatant.hitstop_remaining > 0:
		amount = 1.0
	elif telegraph and _combatant.state == Combatant.State.ATTACK \
			and _combatant.current_move != null:
		var move := _combatant.current_move
		if CombatMath.phase_for_tick(move, _combatant.attack_tick) == CombatMath.Phase.STARTUP:
			flash = TELEGRAPH_FLASH
			amount = 0.7 * float(_combatant.attack_tick) / float(maxi(move.startup_ticks, 1))
	if amount == _flash_amount and flash == _flash:
		return
	_flash = flash
	_flash_amount = amount
	_material.set_shader_parameter(&"flash_color", flash)
	_material.set_shader_parameter(&"flash_amount", amount)


func _attach(skeleton: Skeleton3D, bone: String) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	skeleton.add_child(attachment)
	return attachment


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, color)


func _add(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


func _on_weapon_changed(weapon: WeaponData, _hits_left: int) -> void:
	_weapon.visible = weapon != null
