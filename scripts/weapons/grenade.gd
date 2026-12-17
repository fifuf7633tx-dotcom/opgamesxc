extends Node3D

const RADIUS := 8.0
var thrower
var game
var vel := Vector3.ZERO
var fuse := 2.5

func _ready() -> void:
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.12
    sm.height = 0.24
    mi.mesh = sm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.15, 0.3, 0.15)
    mi.material_override = m
    add_child(mi)

func _physics_process(delta: float) -> void:
    fuse -= delta
    if fuse <= 0.0:
        _explode()
        return
    vel.y -= 20.0 * delta
    var from := global_position
    var to := from + vel * delta
    var q := PhysicsRayQueryParameters3D.create(from, to)
    if thrower != null and is_instance_valid(thrower):
        q.exclude = [thrower.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(q)
    if hit.is_empty():
        global_position = to
    else:
        var n: Vector3 = hit["normal"]
        var hp: Vector3 = hit["position"]
        global_position = hp + n * 0.1
        vel = vel.bounce(n) * 0.4
        if vel.length() < 1.0:
            vel = Vector3.ZERO

func _explode() -> void:
    var pos := global_position
    var who = thrower if (thrower != null and is_instance_valid(thrower)) else null
    for f in game.fighters:
        if not f.alive:
            continue
        var d := pos.distance_to(f.global_position + Vector3(0, 1, 0))
        if d < RADIUS:
            f.take_damage(120.0 * (1.0 - d / RADIUS), who)
    game.explosion_fx(pos)
    queue_free()
