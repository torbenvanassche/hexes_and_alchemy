extends Node3D

const PLAINS := preload("res://resources/region_info/plains.tres")
const MEDIEVAL_PALETTE := preload("res://materials/kay_fantasy_default.tres")
const MINIMUM_FRAME_WIDTH := 10.0

@onready var _camera: Camera3D = $Camera
@onready var _original_size := _camera.size

func _ready() -> void:
	for mesh: MeshInstance3D in $Island/Terrain.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = PLAINS.material
	for mesh: MeshInstance3D in $Island/Inlet.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = MEDIEVAL_PALETTE
	for mesh: MeshInstance3D in $Island/UntexturedDetails.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = MEDIEVAL_PALETTE
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()

func _fit_camera() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x > 0.0:
		_camera.size = maxf(_original_size, MINIMUM_FRAME_WIDTH * viewport_size.y / viewport_size.x)
