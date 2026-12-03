class_name CombatantVisual
extends Node3D
## Box-limb body for any Combatant, posed in code from the parent's state and
## MoveData phase. No skeleton, no AnimationTree: six boxes are the PS1 look
## and keep the brawl readable until real art exists (ROADMAP M1 placeholder).
##
## Lives on the `Visual` child of a Combatant scene. Poses step on the physics
## tick so they freeze with hitstop and get physics interpolation for free.
# ponytail: poses are hardcoded constants, move to an AnimationTree + .glb in
# the art pass if the game passes the FIND-THE-FUN gate.

enum { LEAN, TWIST, ARM_L, ARM_R, SPREAD, LEG_L, LEG_R, CROUCH, TIP, CHANNELS }

const GUARD_ARM := -1.1
const HIT_FLASH := Color(1.0, 1.0, 1.0)
const TELEGRAPH_FLASH := Color(1.0, 0.85, 0.3)

@export var material: ShaderMaterial
## Uniform size multiplier (bruiser and boss are bigger).
@export var build_scale: float = 1.0
## Enemies glow during attack startup so the swing reads before it lands.
@export var telegraph: bool = false

var _pose := PackedFloat32Array()
var _target := PackedFloat32Array()
var _run_phase: float = 0.0
var _swing: int = 0
var _was_attacking: bool = false
var _last_attack_tick: int = 0
var _base_color := Color.WHITE
var _tint := Color.WHITE
var _own_material: ShaderMaterial

var _torso: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _weapon: MeshInstance3D

@onready var _combatant: Combatant = get_parent()


func _ready() -> void:
	assert(material != null, "%s needs a material" % get_path())
	_pose.resize(CHANNELS)
	_target.resize(CHANNELS)
	# Own copy so the flash tint is per-combatant; PS1 toggles are re-copied
	# from the shared material whenever a setting changes.
	_own_material = material.duplicate()
	# reason: shader parameters are untyped Variants.
	var base: Variant = material.get_shader_parameter(&"albedo_color")
	if base is Color:
		_base_color = base
	_tint = _base_color
	EventBus.setting_changed.connect(_on_setting_changed)
	_build()
	_combatant.weapon_changed.connect(_on_weapon_changed)


func _physics_process(delta: float) -> void:
	_update_tint()
	# Hitstop is the impact freeze: hold the pose.
	if _combatant.hitstop_remaining > 0:
		return
	var rate := _compute_target(delta)
	for i: int in CHANNELS:
		_pose[i] = lerpf(_pose[i], _target[i], rate)
	_apply_pose()


## Fills `_target` for the combatant's current state; returns the blend rate.
func _compute_target(delta: float) -> float:
	_target.fill(0.0)
	_target[ARM_L] = GUARD_ARM
	_target[ARM_R] = GUARD_ARM
	var attacking := _combatant.state == Combatant.State.ATTACK
	if attacking and (not _was_attacking or _combatant.attack_tick < _last_attack_tick):
		_swing += 1
	_was_attacking = attacking
	_last_attack_tick = _combatant.attack_tick

	match _combatant.state:
		Combatant.State.MOVE:
			var speed := Vector2(_combatant.velocity.x, _combatant.velocity.z).length()
			_run_phase += speed * delta * 2.6 / build_scale
			var stride := sin(_run_phase)
			_target[LEG_L] = stride * 0.8
			_target[LEG_R] = -stride * 0.8
			_target[ARM_L] = GUARD_ARM - stride * 0.4
			_target[ARM_R] = GUARD_ARM + stride * 0.4
			_target[LEAN] = 0.15
		Combatant.State.ATTACK:
			return _attack_target()
		Combatant.State.BLOCK:
			_target[ARM_L] = -2.1
			_target[ARM_R] = -2.1
			_target[SPREAD] = -0.35
			_target[CROUCH] = 0.08
		Combatant.State.DODGE:
			_target[LEAN] = 0.9
			_target[CROUCH] = 0.3
			_target[LEG_L] = -0.6
			_target[LEG_R] = 0.6
			return 0.5
		Combatant.State.HITSTUN:
			_target[LEAN] = -0.45
			_target[ARM_L] = -0.3
			_target[ARM_R] = -0.3
			_target[SPREAD] = 0.9
			return 0.6
		Combatant.State.DOWN:
			_target[TIP] = -PI * 0.5
			_target[ARM_L] = 0.0
			_target[ARM_R] = 0.0
			_target[SPREAD] = 1.2
			return 0.15
	return 0.3


func _attack_target() -> float:
	var move := _combatant.current_move
	if move == null:
		return 0.3
	var phase := CombatMath.phase_for_tick(move, maxi(_combatant.attack_tick - 1, 0))
	if move.guard_break:
		# Two-handed overhead slam.
		match phase:
			CombatMath.Phase.STARTUP:
				_target[ARM_L] = -2.9
				_target[ARM_R] = -2.9
				_target[LEAN] = -0.3
				return 0.25
			CombatMath.Phase.ACTIVE:
				_target[ARM_L] = -1.0
				_target[ARM_R] = -1.0
				_target[LEAN] = 0.55
				_target[CROUCH] = 0.12
				return 0.8
		return 0.2
	# One-handed strike, alternating arms each swing.
	var left := _swing % 2 == 0
	var arm := ARM_L if left else ARM_R
	var side := 1.0 if left else -1.0
	match phase:
		CombatMath.Phase.STARTUP:
			_target[arm] = 0.9
			_target[TWIST] = 0.5 * side
			_target[LEAN] = -0.1
			return 0.35
		CombatMath.Phase.ACTIVE:
			_target[arm] = -PI * 0.5 - 0.1
			_target[TWIST] = -0.6 * side
			_target[LEAN] = 0.25
			_target[LEG_L if left else LEG_R] = -0.5
			return 0.8
	return 0.2


func _apply_pose() -> void:
	rotation.x = _pose[TIP]
	# Lying flat: lift so the body rests on the ground instead of in it.
	position.y = 0.15 * build_scale * absf(_pose[TIP]) / (PI * 0.5)
	_torso.position.y = (0.85 - _pose[CROUCH]) * build_scale
	_torso.rotation = Vector3(_pose[LEAN], _pose[TWIST], 0.0)
	_arm_l.rotation = Vector3(_pose[ARM_L], 0.0, _pose[SPREAD])
	_arm_r.rotation = Vector3(_pose[ARM_R], 0.0, -_pose[SPREAD])
	_leg_l.rotation.x = _pose[LEG_L]
	_leg_r.rotation.x = _pose[LEG_R]


func _update_tint() -> void:
	var tint := _base_color
	var hurt := _combatant.state in [Combatant.State.HITSTUN, Combatant.State.DOWN]
	if hurt and _combatant.hitstop_remaining > 0:
		tint = HIT_FLASH
	elif telegraph and _combatant.state == Combatant.State.ATTACK \
			and _combatant.current_move != null:
		var move := _combatant.current_move
		if CombatMath.phase_for_tick(move, _combatant.attack_tick) == CombatMath.Phase.STARTUP:
			var progress := float(_combatant.attack_tick) / float(maxi(move.startup_ticks, 1))
			tint = _base_color.lerp(TELEGRAPH_FLASH, progress)
	if tint != _tint:
		_tint = tint
		_own_material.set_shader_parameter(&"albedo_color", tint)


func _build() -> void:
	var s := build_scale
	_torso = Node3D.new()
	_torso.position.y = 0.85 * s
	add_child(_torso)
	_box(_torso, Vector3(0.5, 0.6, 0.28) * s, Vector3(0.0, 0.3, 0.0) * s)
	_box(_torso, Vector3(0.3, 0.3, 0.3) * s, Vector3(0.0, 0.78, 0.0) * s)
	_arm_l = _limb(_torso, Vector3(0.33, 0.52, 0.0) * s, Vector3(0.16, 0.55, 0.16) * s)
	_arm_r = _limb(_torso, Vector3(-0.33, 0.52, 0.0) * s, Vector3(0.16, 0.55, 0.16) * s)
	_leg_l = _limb(self, Vector3(0.14, 0.85, 0.0) * s, Vector3(0.2, 0.85, 0.2) * s)
	_leg_r = _limb(self, Vector3(-0.14, 0.85, 0.0) * s, Vector3(0.2, 0.85, 0.2) * s)
	# Held weapon: a stick in the left hand, shown while a weapon is equipped.
	_weapon = _box(_arm_l, Vector3(0.08, 0.08, 0.9) * s, Vector3(0.0, -0.55, 0.4) * s)
	_weapon.visible = false
	_pose[ARM_L] = GUARD_ARM
	_pose[ARM_R] = GUARD_ARM
	_apply_pose()


## A box hanging from a pivot, so rotating the pivot swings it like a limb.
func _limb(parent: Node3D, pivot_pos: Vector3, size: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_box(pivot, size, Vector3(0.0, -size.y * 0.5, 0.0))
	return pivot


func _box(parent: Node3D, size: Vector3, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _own_material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


func _on_weapon_changed(weapon: WeaponData, _hits_left: int) -> void:
	_weapon.visible = weapon != null


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	for param: StringName in [&"snap_enabled", &"snap_resolution", &"affine_enabled"]:
		_own_material.set_shader_parameter(param, material.get_shader_parameter(param))
