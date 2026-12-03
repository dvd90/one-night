class_name HitSparks
extends Node3D
## Pooled impact sparks: one burst at the victim on every damaging hit
## (hard rule 5: pool, don't churn).

const HIT_SPARK_SCENE := preload("res://scenes/vfx/hit_spark.tscn")
const POOL_SIZE := 8

var _sparks: Array[CPUParticles3D] = []
var _next: int = 0


func _ready() -> void:
	for i: int in POOL_SIZE:
		var spark: CPUParticles3D = HIT_SPARK_SCENE.instantiate()
		add_child(spark)
		_sparks.append(spark)
	EventBus.hit_landed.connect(_on_hit_landed)


func _on_hit_landed(_attacker: Node, target: Node, damage: float) -> void:
	if damage <= 0.0 or target is not Node3D:
		return
	var spark := _sparks[_next]
	_next = (_next + 1) % POOL_SIZE
	spark.global_position = (target as Node3D).global_position + Vector3.UP * 1.1
	spark.restart()
