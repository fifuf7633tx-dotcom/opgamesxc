extends "res://scripts/gameplay/fighter.gd"

var controls
var yaw := 0.0
var pitch := 0.0
var pivot: Node3D
var cam: Camera3D
var crouching := false
var scoped := false
var cam_z := 3.2
var car = null

func _ready() -> void:
    is_player = true
    fighter_name = "You"
    var c: Array = Save.data["char_color"]
    build_body(Color(c[0], c[1], c[2]))
    pivot = Node3D.new()
    pivot.position.y = 1.5
    add_child(pivot)
    cam = Camera3D.new()
    cam.position = Vector3(0.6, 0.4, cam_z)
    cam.current = true
    cam.far = 400.0
    pivot.add_child(cam)

func _physics_process(delta: float) -> void:
    if not alive:
        return
    tick(delta)
    var look: Vector2 = controls.consume_look()
    var sens: float = 0.005 * float(Save.data["sens"])
    yaw -= look.x * sens
    pitch = clampf(pitch - look.y * sens, -1.2, 0.8)
    rotation.y = yaw
    pivot.rotation.x = pitch

    if car != null:
        var dv: Vector2 = controls.move_vec
        dv += Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
            float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
        dv = dv.limit_length(1.0)
        car.input_throttle = -dv.y
        car.input_steer = dv.x
        global_position = car.global_position + Vector3(0, 0.5, 0)
        yaw = lerp_angle(yaw, car.rotation.y, 1.5 * delta)
        if controls.take("use"):
            exit_car(true)
        return
    if controls.take("use"):
        _try_enter_car()

    var mv: Vector2 = controls.move_vec
    mv += Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
        float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
    mv = mv.limit_length(1.0)
    if controls.take("crouch"):
        crouching = not crouching
    model.crouch = crouching
    if controls.take("scope"):
        scoped = not scoped
    var spd := 4.8
    if controls.is_held("sprint") or Input.is_key_pressed(KEY_SHIFT):
        spd = 7.5
    if crouching:
        spd = 2.5
    pivot.position.y = lerpf(pivot.position.y, 1.0 if crouching else 1.5, 10.0 * delta)
    var dir := transform.basis * Vector3(mv.x, 0, mv.y)
    velocity.x = dir.x * spd
    velocity.z = dir.z * spd
    if is_on_floor():
        if velocity.y < 0.0:
            velocity.y = 0.0
        if controls.take("jump") or Input.is_key_pressed(KEY_SPACE):
            velocity.y = 7.0
    else:
        velocity.y -= GRAV * delta
    move_and_slide()

    if controls.take("reload") or Input.is_key_pressed(KEY_R):
        start_reload()
    if controls.take("switch"):
        switch_weapon()
    if controls.take("wall") or Input.is_key_pressed(KEY_E):
        place_wall()
    if controls.take("grenade") or Input.is_key_pressed(KEY_G):
        throw_grenade(global_position + Vector3(0, 1.6, 0) - global_transform.basis.z * 0.6,
            -cam.global_transform.basis.z + Vector3(0, 0.45, 0), 20.0)
    if controls.is_held("fire") or Input.is_key_pressed(KEY_F):
        var o := cam.global_position
        var d := -cam.global_transform.basis.z
        if weapons[cur] == "knife":
            o = global_position + Vector3(0, 1.2, 0)
            d = -global_transform.basis.z
        fire(o, d)
    if global_position.y < -4.0:
        die(null)

func _process(delta: float) -> void:
    if not alive or cam == null:
        return
    var aiming: bool = controls.is_held("aim")
    var target_fov := 70.0
    if scoped:
        target_fov = 25.0
    elif aiming:
        target_fov = 50.0
    cam.fov = lerpf(cam.fov, target_fov, 12.0 * delta)
    var dz := 6.5 if car != null else (1.8 if aiming else 3.2)
    cam_z = lerpf(cam_z, dz, 10.0 * delta)
    var want := pivot.global_transform * Vector3(0.6, 0.4, cam_z)
    var q := PhysicsRayQueryParameters3D.create(pivot.global_position, want)
    q.exclude = [get_rid()]
    var h := get_world_3d().direct_space_state.intersect_ray(q)
    if h.is_empty():
        cam.global_position = want
    else:
        var hp_pos: Vector3 = h["position"]
        cam.global_position = hp_pos + (pivot.global_position - hp_pos).normalized() * 0.15

func _try_enter_car() -> void:
    var c = get_parent().nearest_car(global_position, 4.5)
    if c == null:
        return
    car = c
    c.driver = self
    collision_layer = 0
    collision_mask = 0
    velocity = Vector3.ZERO
    model.visible = false

func exit_car(restore: bool) -> void:
    var c = car
    car = null
    if c != null and is_instance_valid(c):
        c.driver = null
        c.input_throttle = 0.0
        c.input_steer = 0.0
        global_position = c.global_position + c.global_transform.basis.x * 2.4 + Vector3(0, 0.3, 0)
    if restore:
        collision_layer = 1
        collision_mask = 1
        model.visible = true
        velocity = Vector3.ZERO

func on_death_visual() -> void:
    if car != null:
        exit_car(false)
        model.visible = true
    if model:
        model.play_death()
