extends CharacterBody3D
# Arcade drivable car. Model: simplified from "BMW M4csl" by Mpgs Studios (CC BY 4.0), see assets/models/CREDITS-car.txt

const CAR_GLB := "res://assets/models/car.glb"
const GRAV := 22.0

var game
var driver = null
var input_throttle := 0.0
var input_steer := 0.0
var speed := 0.0
var hp := 400.0
var paint_color := Color(0.75, 0.1, 0.1)

func _ready() -> void:
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = Vector3(1.9, 1.1, 4.5)
    cs.shape = bs
    cs.position.y = 0.75
    add_child(cs)
    var ok := false
    if ResourceLoader.exists(CAR_GLB):
        var ps = load(CAR_GLB)
        if ps is PackedScene:
            var inst: Node3D = ps.instantiate()
            add_child(inst)
            for n in inst.find_children("*", "MeshInstance3D", true, false):
                var mi: MeshInstance3D = n
                for i in mi.mesh.get_surface_count():
                    var m := mi.get_active_material(i)
                    if m is StandardMaterial3D and m.resource_name == "Paint":
                        var d: StandardMaterial3D = m.duplicate()
                        d.albedo_color = paint_color
                        mi.set_surface_override_material(i, d)
            ok = true
    if not ok:
        _fallback_visual()

func _fallback_visual() -> void:
    var body := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(1.9, 0.6, 4.4)
    body.mesh = bm
    body.position.y = 0.6
    var m := StandardMaterial3D.new()
    m.albedo_color = paint_color
    body.material_override = m
    add_child(body)
    var cab := MeshInstance3D.new()
    var cm := BoxMesh.new()
    cm.size = Vector3(1.6, 0.5, 2.0)
    cab.mesh = cm
    cab.position = Vector3(0, 1.15, 0.2)
    cab.material_override = m
    add_child(cab)

func _physics_process(delta: float) -> void:
    var t := input_throttle if driver != null else 0.0
    var s := input_steer if driver != null else 0.0
    if t > 0.05:
        speed += t * 14.0 * delta
    elif t < -0.05:
        speed += t * (22.0 if speed > 0.5 else 8.0) * delta
    else:
        speed = move_toward(speed, 0.0, 6.0 * delta)
    speed = clampf(speed, -8.0, 26.0)
    if driver != null:
        rotation.y -= s * 1.7 * delta * clampf(speed / 5.0, -1.0, 1.0)
    var fwd := -global_transform.basis.z
    velocity.x = fwd.x * speed
    velocity.z = fwd.z * speed
    if is_on_floor():
        if velocity.y < 0.0:
            velocity.y = 0.0
    else:
        velocity.y -= GRAV * delta
    move_and_slide()
    for i in get_slide_collision_count():
        var col := get_slide_collision(i)
        var c = col.get_collider()
        if c == null or c == driver or col.get_normal().y > 0.6:
            continue
        if absf(speed) > 6.0:
            if c.has_method("take_damage"):
                c.take_damage(absf(speed) * 4.0, driver)
            speed *= 0.5
        elif absf(speed) > 3.0:
            speed *= 0.7

func take_damage(amount: float, killer, _head := false) -> void:
    hp -= amount
    if driver != null and is_instance_valid(driver) and driver.alive:
        driver.take_damage(amount * 0.4, killer, false)
    if hp <= 0.0:
        _explode()

func _explode() -> void:
    if game:
        game.explosion_fx(global_position)
        for f in game.fighters:
            if f.alive and f.global_position.distance_to(global_position) < 5.0:
                f.take_damage(60.0, null)
        game.cars.erase(self)
    if driver != null and is_instance_valid(driver):
        driver.exit_car(driver.alive)
    queue_free()
