class_name BeehiveMound
extends Node3D

## Đồng bộ các PhantomCamera3D (top_level = true) với Marker3D đặt trong không gian local
## của BeehiveMound, luôn trực chuẩn hóa (orthonormalized) để không bị lệch góc hay méo scale
## dù BeehiveMound được xoay / thu phóng trong scene.

@export var entrance_cam: PhantomCamera3D
@export var entrance_cam_start: Node3D
@export var exit_arrival_cam: PhantomCamera3D
@export var exit_arrival_point: Node3D


func _ready() -> void:
	_sync_cameras()


func _sync_cameras() -> void:
	if entrance_cam != null and entrance_cam_start != null:
		entrance_cam.global_transform = entrance_cam_start.global_transform.orthonormalized()
	if exit_arrival_cam != null and exit_arrival_point != null:
		exit_arrival_cam.global_transform = exit_arrival_point.global_transform.orthonormalized()
