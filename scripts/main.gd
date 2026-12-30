extends Node3D

func _ready() -> void:
    var label := Label.new()
    label.text = "SKYHAWK - Flight Dynamics Lab"
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var canvas := CanvasLayer.new()
    add_child(canvas)
    canvas.add_child(label)
