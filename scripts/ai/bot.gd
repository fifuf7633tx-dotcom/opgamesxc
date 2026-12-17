extends "res://scripts/gameplay/fighter.gd"

const SPEED := [3.6, 4.2, 4.8]
const AIM_ERR := [0.12, 0.06, 0.028]
const SIGHT := [40.0, 55.0, 75.0]
const REACT := [0.7, 0.4, 0.2]

var game: Node
var diff := 1
var stationary := false
var state := "roam"
var goal := Vector3.ZERO
var has_goal := false
var target = null
var think_t := 0.0
var react := 0.0
var strafe := 1.0
var strafe_t := 0.0
var stuck_t := 0.0
var last_pos := Vector3.ZERO

func setup(g: Node, difficulty: int, c: Color, nm: String) -> void:
    game = g
    diff = difficulty
    fighter_name = nm
    build_body(c)
    rotation.y = randf() * TAU
    think_t = randf() * 0.4

func _physics_process(delta: float) -> void:
    if not alive:
        return
    tick(delta)
    if not is_on_floor():
        velocity.y -= GRAV * delta
    elif velocity.y < 0.0:
        velocity.y = 0.0
    if stationary:
        velocity.x = 0.0
        velocity.z = 0.0
        move_and_slide()
        return
    think_t -= delta
    if think_t <= 0.0:
        think_t = randf_range(0.25, 0.45)
        _think()
    var move := Vector3.ZERO
    var spd: float = SPEED[diff]
    if state == "combat" and _target_ok():
        var to: Vector3 = target.global_position - global_position
        to.y = 0.0
        var dist := to.length()
        _face(to, delta, 10.0)
        var fwd := to.normalized()
        strafe_t -= delta
        if strafe_t <= 0.0:
            strafe_t = randf_range(0.8, 2.0)
            if randf() < 0.5:
                strafe = -strafe
        var ideal := _ideal_range()
        if dist > ideal + 4.0:
            move = fwd
        elif dist < ideal - 6.0:
            move = -fwd
        move += fwd.cross(Vector3.UP) * strafe * 0.6
        if grenades > 0 and dist > 10.0 and dist < 32.0 and randf() < 0.008:
            throw_grenade(global_position + Vector3(0, 1.6, 0), fwd + Vector3(0, 0.5, 0), clampf(sqrt(dist * 25.0), 8.0, 24.0))
        if walls > 0 and hp < 70.0 and randf() < 0.01:
            place_wall()
        react -= delta
        if react <= 0.0:
            _shoot_at(target)
    elif has_goal:
        var to2 := goal - global_position
        to2.y = 0.0
        if to2.length() < 1.8:
            has_goal = false
        else:
            _face(to2, delta, 6.0)
            move = to2.normalized()
    if move.length() > 0.01:
        move = move.normalized() * spd
    velocity.x = move.x
    velocity.z = move.z
    move_and_slide()
    stuck_t += delta
    if stuck_t > 1.0:
        stuck_t = 0.0
        if move.length() > 0.1 and global_position.distance_to(last_pos) < 0.6:
            if is_on_floor():
                velocity.y = 7.0
            if randf() < 0.5:
                has_goal = false
                strafe = -strafe
        last_pos = global_position
    if global_position.y < -4.0:
        die(null)

func _face(d: Vector3, delta: float, rate: float) -> void:
    if d.length() < 0.01:
        return
    rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(rate * delta, 0.0, 1.0))

func _target_ok() -> bool:
    return target != null and is_instance_valid(target) and target.alive

func _ideal_range() -> float:
    return maxf(1.5, float(WDB.W[weapons[cur]]["range"]) * 0.4)

func _shoot_at(t) -> void:
    var o := global_position + Vector3(0, 1.5, 0)
    var d: Vector3 = (t.global_position + Vector3(0, 1.3, 0)) - o
    var w: Dictionary = WDB.W[weapons[cur]]
    if d.length() > float(w["range"]) * 0.9:
        return
    var err: float = AIM_ERR[diff]
    d = d.normalized() + Vector3(randf_range(-err, err), randf_range(-err, err), randf_range(-err, err))
    fire(o, d.normalized())

func _pick_weapon() -> void:
    var bi := cur
    var br := -1.0
    for i in weapons.size():
        var id: String = weapons[i]
        var w: Dictionary = WDB.W[id]
        var ok: bool = int(w["mag"]) == 0 or int(mags[id]) > 0 or reserve > 0
        var rk: float = float(w["rank"]) if ok else -1.0
        if rk > br:
            br = rk
            bi = i
    if bi != cur and reload_left <= 0.0:
        cur = bi

func _los(eye: Vector3, f) -> bool:
    var q := PhysicsRayQueryParameters3D.create(eye, f.global_position + Vector3(0, 1.2, 0))
    q.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(q)
    return not hit.is_empty() and hit["collider"] == f

func _think() -> void:
    _pick_weapon()
    var best = null
    var best_d := INF
    var sight: float = SIGHT[diff]
    var eye := global_position + Vector3(0, 1.5, 0)
    for f in game.fighters:
        if f == self or not f.alive:
            continue
        var d := global_position.distance_to(f.global_position)
        if d < sight and d < best_d and _los(eye, f):
            best = f
            best_d = d
    if best != null:
        if best != target:
            react = REACT[diff]
        target = best
        state = "combat"
        return
    target = null
    state = "roam"
    if not game.in_zone(global_position, 6.0):
        goal = game.zone_point()
        has_goal = true
        state = "zone"
        return
    var l = game.find_loot(self, 60.0)
    if l != null:
        goal = l.global_position
        has_goal = true
    elif not has_goal:
        goal = game.zone_point()
        has_goal = true
