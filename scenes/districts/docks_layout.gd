class_name DocksLayout
extends Node3D
## The Docks north of the starting yard, built in code: a gate in the yard's
## north wall, a container alley, a second gate, and the pier where the King
## waits. North is -Z. The yard itself is authored in docks_arena.tscn.
# ponytail: greybox built from one container size so nothing needs UV work.
# Move to an authored scene (and a navmesh) in the art pass; until then keep
# fight spaces open so straight-line enemy steering does not snag.

const RUST := preload("res://assets/materials/ps1_container_rust_material.tres")
const TEAL := preload("res://assets/materials/ps1_container_teal_material.tres")
const CRATE := preload("res://assets/materials/ps1_crate_material.tres")
const ASPHALT := preload("res://assets/materials/ps1_asphalt_material.tres")

const CONTAINER := Vector3(6.0, 2.6, 2.4)
const LAMP_COLOR := Color(1.0, 0.62, 0.3)
const TAG_FONT := preload("res://assets/fonts/tag_font.tres")
const NEON_CYAN := Color(0.3, 0.95, 1.0)
const NEON_PINK := Color(1.0, 0.25, 0.6)
const SPRAY_WHITE := Color(0.9, 0.9, 0.85)
const SPRAY_YELLOW := Color(0.95, 0.8, 0.2)
const SPRAY_RED := Color(0.85, 0.15, 0.15)

## Fight zones, south to north. `enter_z`: the player crossing north of this
## line starts the zone. `spawns`: where its waves appear.
const ZONES: Array[Dictionary] = [
	{
		"name": "THE YARD", "center": Vector3(0, 0, 0), "enter_z": INF,
		"spawns": [Vector3(-9, 0.1, -9), Vector3(9, 0.1, -9), Vector3(-9, 0.1, 9), Vector3(9, 0.1, 9)],
	},
	{
		"name": "CONTAINER ALLEY", "center": Vector3(0, 0, -42), "enter_z": -25.0,
		"spawns": [Vector3(-5, 0.1, -56), Vector3(5, 0.1, -56), Vector3(-5, 0.1, -47), Vector3(5, 0.1, -47)],
	},
	{
		"name": "THE PIER", "center": Vector3(0, 0, -82), "enter_z": -67.0,
		"spawns": [Vector3(-12, 0.1, -90), Vector3(12, 0.1, -90), Vector3(-6, 0.1, -94), Vector3(6, 0.1, -94)],
	},
]
const BOSS_SPAWN := Vector3(0, 0.1, -90)

## Gate i blocks the way from zone i to zone i + 1.
var _gates: Array[StaticBody3D] = []


func _ready() -> void:
	# Yard north wall with a gate-sized gap in the middle.
	_cross_row(-20.5)
	# Alley: two walls of stacked containers, long axis along the alley.
	_slab(Vector3(0, -0.25, -42), Vector3(20, 0.5, 42))
	for i: int in 7:
		var z := -25.0 - 6.0 * float(i)
		for side: float in [-1.0, 1.0]:
			_container(Vector3(9.2 * side, 1.3, z), true, RUST if i % 2 == 0 else TEAL)
			_container(Vector3(9.2 * side, 3.9, z), true, TEAL if i % 2 == 0 else RUST)
	_lamp(Vector3(-7, 0, -34))
	_lamp(Vector3(7, 0, -50))
	# Pier: open boss ground, walled east and west, harbor edge to the north.
	_cross_row(-63.2)
	_slab(Vector3(0, -0.25, -82.5), Vector3(40, 0.5, 39))
	for i: int in 6:
		var z := -67.4 - 6.0 * float(i)
		for side: float in [-1.0, 1.0]:
			_container(Vector3(19.2 * side, 1.3, z), true, TEAL if i % 2 == 0 else RUST)
	for i: int in 9:
		_block(Vector3(-16.0 + 4.0 * float(i), 0.3, -101.0), Vector3(0.6, 0.6, 0.6), CRATE)
	_block(Vector3(0, 3, -102.0), Vector3(40, 6, 1), null)
	for corner: Vector3 in [Vector3(-14, 0.7, -70), Vector3(14, 0.7, -70), Vector3(-15, 0.7, -97)]:
		_block(corner, Vector3(1.4, 1.4, 1.4), CRATE)
	_lamp(Vector3(-12, 0, -76))
	_lamp(Vector3(12, 0, -88))
	# Graffiti: the Rats mark their turf, somebody already knows you're coming.
	_tag("WHARF RATS", Vector3(-12, 1.5, -19.27), 0.0, SPRAY_YELLOW, 1.0)
	_tag("STRAYS GO HOME", Vector3(12, 1.4, -19.27), 0.0, SPRAY_RED, 0.8)
	_tag("RATS RUN THE DOCKS", Vector3(-7.97, 1.5, -34), PI * 0.5, SPRAY_WHITE, 0.9)
	_tag("NO WAY OUT", Vector3(7.97, 1.6, -44), -PI * 0.5, SPRAY_RED, 1.1)
	_tag("KING", Vector3(-7.97, 4.0, -52), PI * 0.5, SPRAY_YELLOW, 1.6)
	_tag("DEAD END", Vector3(17.97, 1.5, -80), -PI * 0.5, SPRAY_WHITE, 1.0)
	_tag("LONG LIVE THE KING", Vector3(-17.97, 1.5, -86), PI * 0.5, SPRAY_YELLOW, 1.0)
	# Neon: the only clean light on the waterfront.
	_neon("PIER 9", Vector3(-12, 3.4, -61.97), NEON_CYAN)
	_neon("BAIT + ICE", Vector3(12, 3.4, -61.97), NEON_PINK)


func zone_count() -> int:
	return ZONES.size()


func zone_name(index: int) -> String:
	return ZONES[index]["name"]


func zone_center(index: int) -> Vector3:
	return ZONES[index]["center"]


func zone_enter_z(index: int) -> float:
	return ZONES[index]["enter_z"]


func zone_spawn(index: int, spawn_index: int) -> Vector3:
	# reason: const dictionaries hold untyped arrays.
	var spawns: Array = ZONES[index]["spawns"]
	return spawns[spawn_index % spawns.size()]


## Removes the gate north of `zone_index` so the player can move on.
func open_gate(zone_index: int) -> void:
	if zone_index < _gates.size() and is_instance_valid(_gates[zone_index]):
		_gates[zone_index].queue_free()


## A wall of containers across the whole width at `z`, with a removable gate
## container in the middle.
func _cross_row(z: float) -> void:
	for x: float in [-18.0, -12.0, -6.0, 6.0, 12.0, 18.0]:
		_container(Vector3(x, 1.3, z), false, RUST if int(x) % 12 == 0 else TEAL)
	_gates.append(_container(Vector3(0, 1.3, z), false, TEAL))


func _container(at: Vector3, along_z: bool, material: Material) -> StaticBody3D:
	var body := _block(at, CONTAINER, material)
	if along_z:
		body.rotation.y = PI * 0.5
	return body


func _slab(at: Vector3, size: Vector3) -> void:
	_block(at, size, ASPHALT)


## Static box on the world layer. A null material makes it invisible
## (collision only).
func _block(at: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	if material != null:
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = material
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		body.add_child(instance)
	add_child(body)
	return body


func _lamp(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 4.2
	light.light_color = LAMP_COLOR
	light.light_energy = 8.0
	light.omni_range = 16.0
	light.omni_attenuation = 0.5
	add_child(light)


## Spray-painted text on a wall. `yaw` turns it to face out from the wall.
func _tag(text: String, at: Vector3, yaw: float, color: Color, size: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = TAG_FONT
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = 0.008 * size
	label.modulate = color
	label.shaded = true
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.position = at
	# Deterministic slant from the text itself: hand-sprayed, never level.
	label.rotation = Vector3(0.0, yaw, float(text.length() % 5 - 2) * 0.04)
	add_child(label)
	return label


## A lit sign: unshaded text plus a coloured light spilling onto the ground.
func _neon(text: String, at: Vector3, color: Color) -> void:
	var label := _tag(text, at, 0.0, color, 1.2)
	label.shaded = false
	label.rotation.z = 0.0
	label.outline_size = 10
	label.outline_modulate = Color(color, 0.25)
	var light := OmniLight3D.new()
	light.position = at + Vector3(0.0, -0.5, 2.0)
	light.light_color = color
	light.light_energy = 6.0
	light.omni_range = 12.0
	light.omni_attenuation = 0.6
	add_child(light)
