class_name CombatantVisual
extends Node3D
## Low-poly body for any Combatant, built from tapered tubes and posed in code
## from the parent's state and MoveData phase. No skeleton, no AnimationTree:
## a placeholder until real rigged models exist (ROADMAP M1).
##
## Lives on the `Visual` child of a Combatant scene. Poses step on the physics
## tick so they freeze with hitstop and get physics interpolation for free.
# ponytail: poses are hardcoded constants, move to an AnimationTree + .glb in
# the art pass if the game passes the FIND-THE-FUN gate.

enum { LEAN, TWIST, ARM_L, ARM_R, SPREAD, LEG_L, LEG_R, CROUCH, TIP, CHANNELS }

const GUARD_ARM := -1.1
const HIT_FLASH := Color(1.0, 1.0, 1.0)
const TELEGRAPH_FLASH := Color(1.0, 0.25, 0.15)
const DARK := Color(0.08, 0.08, 0.1)

## Shared PS1 material; each outfit colour gets its own tinted copy.
@export var material: ShaderMaterial
@export_group("Outfit")
## Vest or jacket: the gang's colours.
@export var vest_color := Color(0.45, 0.12, 0.1)
@export var skin_color := Color(0.78, 0.56, 0.42)
@export var pants_color := Color(0.2, 0.27, 0.45)
## Headband and back patch (and the hat, when worn).
@export var accent_color := Color(0.95, 0.55, 0.1)
## Open vest over bare arms (true) or a sleeved jacket (false).
@export var bare_arms: bool = true
@export var hat: bool = false
@export_group("")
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
var _flash := Color.WHITE
var _flash_amount: float = 0.0
## One tinted material per outfit colour, with the colour it rests at.
var _materials: Array[ShaderMaterial] = []
var _colors: Array[Color] = []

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
			amount = float(_combatant.attack_tick) / float(maxi(move.startup_ticks, 1))
	if amount == _flash_amount and flash == _flash:
		return
	_flash = flash
	_flash_amount = amount
	for i: int in _materials.size():
		_materials[i].set_shader_parameter(&"albedo_color", _colors[i].lerp(flash, amount))


## The tinted copy of the shared material for one outfit colour. PS1 toggles
## are re-copied from the shared material whenever a setting changes.
func _mat(color: Color) -> ShaderMaterial:
	var index := _colors.find(color)
	if index >= 0:
		return _materials[index]
	var copy: ShaderMaterial = material.duplicate()
	copy.set_shader_parameter(&"albedo_color", color)
	_materials.append(copy)
	_colors.append(color)
	return copy


func _build() -> void:
	var s := build_scale
	var sleeve := skin_color if bare_arms else vest_color
	_torso = Node3D.new()
	_torso.position.y = 0.85 * s
	add_child(_torso)
	# Chest: wide at the shoulders, narrow at the waist, flattened front to back.
	var chest := _tube(_torso, 0.3 * s, 0.2 * s, 0.6 * s, Vector3(0.0, 0.3, 0.0) * s, vest_color)
	chest.scale.z = 0.62
	_tube(_torso, 0.21 * s, 0.21 * s, 0.08 * s, Vector3(0.0, 0.03, 0.0) * s, DARK).scale.z = 0.62
	if bare_arms:
		# Open vest: a strip of bare chest down the front.
		_box(_torso, Vector3(0.14, 0.3, 0.02) * s, Vector3(0.0, 0.42, 0.165) * s, skin_color)
	_box(_torso, Vector3(0.28, 0.2, 0.02) * s, Vector3(0.0, 0.42, -0.165) * s, accent_color)
	_tube(_torso, 0.07 * s, 0.08 * s, 0.1 * s, Vector3(0.0, 0.63, 0.0) * s, skin_color)
	_ball(_torso, 0.17 * s, Vector3(0.0, 0.8, 0.0) * s, skin_color).scale.y = 1.15
	_tube(_torso, 0.172 * s, 0.176 * s, 0.06 * s, Vector3(0.0, 0.86, 0.0) * s, accent_color)
	# Hair, or a beanie in the gang's accent colour.
	_tube(
		_torso, 0.11 * s, 0.172 * s, 0.1 * s, Vector3(0.0, 0.94, 0.0) * s,
		accent_color if hat else DARK
	)
	_arm_l = _arm(Vector3(0.33, 0.52, 0.0) * s, sleeve)
	_arm_r = _arm(Vector3(-0.33, 0.52, 0.0) * s, sleeve)
	_leg_l = _leg(Vector3(0.13, 0.85, 0.0) * s)
	_leg_r = _leg(Vector3(-0.13, 0.85, 0.0) * s)
	# Held weapon: a stick in the left hand, shown while a weapon is equipped.
	_weapon = _box(_arm_l, Vector3(0.08, 0.08, 0.9) * s, Vector3(0.0, -0.58, 0.4) * s, DARK)
	_weapon.visible = false
	_pose[ARM_L] = GUARD_ARM
	_pose[ARM_R] = GUARD_ARM
	_apply_pose()


## Shoulder, upper arm, forearm, fist, hanging from a pivot at the shoulder.
func _arm(pivot_pos: Vector3, sleeve: Color) -> Node3D:
	var s := build_scale
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_torso.add_child(pivot)
	_ball(pivot, 0.1 * s, Vector3.ZERO, sleeve)
	_tube(pivot, 0.085 * s, 0.07 * s, 0.3 * s, Vector3(0.0, -0.15, 0.0) * s, sleeve)
	_tube(pivot, 0.07 * s, 0.055 * s, 0.27 * s, Vector3(0.0, -0.43, 0.0) * s, sleeve)
	_ball(pivot, 0.07 * s, Vector3(0.0, -0.6, 0.0) * s, skin_color)
	return pivot


## Thigh, shin, shoe, hanging from a pivot at the hip.
func _leg(pivot_pos: Vector3) -> Node3D:
	var s := build_scale
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	add_child(pivot)
	_tube(pivot, 0.115 * s, 0.085 * s, 0.45 * s, Vector3(0.0, -0.225, 0.0) * s, pants_color)
	_tube(pivot, 0.085 * s, 0.065 * s, 0.36 * s, Vector3(0.0, -0.62, 0.0) * s, pants_color)
	_box(pivot, Vector3(0.16, 0.1, 0.3) * s, Vector3(0.0, -0.8, 0.05) * s, DARK)
	return pivot


## Tapered six-sided tube: the low-poly limb.
func _tube(
	parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 1
	return _add(parent, mesh, at, color)


func _ball(parent: Node3D, radius: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return _add(parent, mesh, at, color)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, color)


func _add(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	mesh.material = _mat(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


func _on_weapon_changed(weapon: WeaponData, _hits_left: int) -> void:
	_weapon.visible = weapon != null


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	for copy: ShaderMaterial in _materials:
		for param: StringName in [&"snap_enabled", &"snap_resolution", &"affine_enabled"]:
			copy.set_shader_parameter(param, material.get_shader_parameter(param))
