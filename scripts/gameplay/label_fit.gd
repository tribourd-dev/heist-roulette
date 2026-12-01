class_name LabelFit
extends RefCounted
## NPC labels near the camera (#343): a Label3D keeps its world size, so up close
## a guard's "@#$%!" filled the view. fit() shrinks a label as the local camera
## gets nearer than FULL_AT, which caps its size on screen; far away it's as
## before. Local only (each peer fits labels to its own camera).

## From here out a label is its full size (metres).
const FULL_AT := 8.0
## Never smaller than this, so a label right in your face is still there.
const MIN_SCALE := 0.15


## Pure: the label's scale at `distance` metres from the camera.
static func scale_for(distance: float) -> float:
	return clampf(distance / FULL_AT, MIN_SCALE, 1.0)


## Scale `label` for the current camera (left alone with no camera: headless).
static func fit(label: Label3D) -> void:
	if label == null or not label.is_inside_tree():
		return
	var cam := label.get_viewport().get_camera_3d()
	if cam == null:
		return
	label.scale = Vector3.ONE * scale_for(cam.global_position.distance_to(label.global_position))
