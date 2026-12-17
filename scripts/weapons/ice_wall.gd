extends StaticBody3D
# Deployable cover wall. Takes bullet damage and expires.

var hp := 150.0
var life := 25.0
var mesh_node: MeshInstance3D

func _ready() -> void:
    var sz := Vector3(3.0, 2.4, 0.35)
    mesh_node = MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = sz
    mesh_node.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.7, 0.9, 1.0, 0.65)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.roughness = 0.1
    mesh_node.material_override = m
    mesh_node.scale = Vector3(1, 0.05, 1)
    add_child(mesh_node)
    var cs := CollisionShape3D.new()
    var s := BoxShape3D.new()
    s.size = sz
    cs.shape = s
    add_child(cs)
    var tw := create_tween()
    tw.tween_property(mesh_node, "scale", Vector3.ONE, 0.25)

func take_damage(amount: float, _killer, _head := false) -> void:
    hp -= amount
    if hp <= 0.0:
        queue_free()

func _process(delta: float) -> void:
    life -= delta
    if life <= 0.0:
        queue_free()
