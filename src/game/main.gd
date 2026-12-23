extends Node3D
## Giriş sahnesi. Aşama 0'da yalnızca boş bir zemin gösterir.

@onready var _info: Label = %Info


func _ready() -> void:
	_info.text = "%s v%s" % [
		ProjectSettings.get_setting("application/config/name"),
		ProjectSettings.get_setting("application/config/version"),
	]
