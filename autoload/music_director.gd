extends Node
## Music director (ARCHITECTURE.md §10): a bass loop that always plays plus a
## combat layer faded in by combat intensity.
# ponytail: two synced synthesized loops. M6 replaces this with
# AudioStreamInteractive (base + combat layers + boss) and real stems.

const BASE_DB := -14.0
const COMBAT_DB := -10.0
const SILENT_DB := -60.0
## How fast the combat layer follows intensity, per second.
const FADE_RATE := 1.5

var intensity: float = 0.0

var _combat_level: float = 0.0
var _base := AudioStreamPlayer.new()
var _combat := AudioStreamPlayer.new()


func _ready() -> void:
	EventBus.combat_intensity_changed.connect(_on_combat_intensity_changed)
	_base.stream = Synth.music_loop(false)
	_base.volume_db = BASE_DB
	_combat.stream = Synth.music_loop(true)
	_combat.volume_db = SILENT_DB
	add_child(_base)
	add_child(_combat)
	_base.play()
	_combat.play()


# Render-cosmetic fade, not simulation, so _process is fine here.
func _process(delta: float) -> void:
	_combat_level = move_toward(_combat_level, intensity, FADE_RATE * delta)
	_combat.volume_db = lerpf(SILENT_DB, COMBAT_DB, sqrt(_combat_level))


func _on_combat_intensity_changed(value: float) -> void:
	intensity = clampf(value, 0.0, 1.0)
