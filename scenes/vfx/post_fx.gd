extends CanvasLayer
## Full-screen PS1 output pass (shaders/ps1_post.gdshader). Sits on canvas
## layer 0, under the HUD, so UI text stays crisp.

const POST_SHADER := preload("res://shaders/ps1_post.gdshader")

var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = POST_SHADER
	var rect := ColorRect.new()
	rect.material = _material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	EventBus.setting_changed.connect(_on_setting_changed)
	_apply()


func _apply() -> void:
	_material.set_shader_parameter(&"scanlines", bool(Config.get_setting(&"ps1/scanlines")))
	# The PS1 jitter toggle also brings back the dithered 15-bit output.
	_material.set_shader_parameter(&"retro", bool(Config.get_setting(&"ps1/vertex_snap")))


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_apply()
