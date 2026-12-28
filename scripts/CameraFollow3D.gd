extends Camera3D
## CameraFollow3D — mashinani orqadan kuzatib boruvchi kamera.
## Mashina bilan qattiq bog'lanmagan (child emas), shuning uchun
## burilishda kamera keskin aylanmaydi — silliq "chase cam" effekti beradi.

var target: Node3D = null

@export var offset: Vector3 = Vector3(0, 6, 10)
@export var follow_speed: float = 5.0
@export var look_at_offset: Vector3 = Vector3(0, 1.2, 0)

func _ready() -> void:
	current = true

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return

	var basis := target.global_transform.basis
	var desired_position: Vector3 = target.global_position \
		+ basis.z * offset.z \
		+ Vector3(0, offset.y, 0) \
		+ basis.x * offset.x

	var lerp_weight: float = clamp(follow_speed * delta, 0.0, 1.0)
	global_position = global_position.lerp(desired_position, lerp_weight)
	look_at(target.global_position + look_at_offset, Vector3.UP)
