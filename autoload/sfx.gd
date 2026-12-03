extends Node
## Combat SFX: listens on the EventBus and plays synthesized one-shots from a
## small pool (hard rule 5: pool, don't churn).
# ponytail: non-positional AudioStreamPlayer on the Master bus. Move to pooled
# AudioStreamPlayer3D + an SFX bus when the M6 audio pass lands.

const POOL_SIZE := 8

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0

@onready var _hit: AudioStreamWAV = Synth.thump(0.14, 170.0, 60.0, 0.9)
@onready var _ko: AudioStreamWAV = Synth.thump(0.4, 110.0, 35.0, 0.5)
@onready var _whoosh: AudioStreamWAV = Synth.whoosh(0.13)
@onready var _block: AudioStreamWAV = Synth.clank(0.09)


func _ready() -> void:
	for i: int in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	EventBus.hit_landed.connect(_on_hit_landed)
	EventBus.attack_started.connect(_on_attack_started)
	EventBus.combatant_downed.connect(_on_combatant_downed)


func _play(stream: AudioStream, volume_db: float, pitch: float) -> void:
	var player := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func _on_hit_landed(_attacker: Node, _target: Node, damage: float) -> void:
	if damage <= 0.0:
		_play(_block, -8.0, 1.0)
		return
	# Heavier hits land lower and louder.
	_play(_hit, clampf(-12.0 + damage * 0.4, -12.0, -4.0), clampf(1.3 - damage / 40.0, 0.7, 1.3))


func _on_attack_started(_attacker: Node, move: MoveData) -> void:
	_play(_whoosh, -16.0, 0.8 if move.guard_break else 1.2)


func _on_combatant_downed(_who: Node) -> void:
	_play(_ko, -6.0, 1.0)
