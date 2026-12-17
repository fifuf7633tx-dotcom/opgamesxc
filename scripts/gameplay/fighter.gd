extends CharacterBody3D
# Base class for the human player and bots.

const WDB := preload("res://scripts/weapons/weapon_db.gd")
const GRAV := 22.0
const ModelS := preload("res://scripts/gameplay/character_model.gd")
const WallS := preload("res://scripts/weapons/ice_wall.gd")
const GrenadeS := preload("res://scripts/weapons/grenade.gd")

signal died(victim, killer)
signal shot(pos: Vector3, wid: String)
signal damaged(victim, amount: float)
signal hit_dealt(head: bool)

var hp := 100.0
var armor := 0.0
var alive := true
var kills := 0
var fighter_name := "Bot"
var is_player := false
var weapons: Array = ["knife", "pistol"]
var cur := 1
var mags := {"pistol": 12}
var reserve := 48
var max_weapons := 3
var reload_left := 0.0
var cooldown := 0.0
var grenades := 0
var gren_cd := 0.0
var walls := 3
var helmet := false
var wall_cd := 0.0
var flash: MeshInstance3D
var model
var flash_t := 0.0
var shoot_t := 0.0

func _part(mesh: Mesh, pos: Vector3, col: Color) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.position = pos
    var m := StandardMaterial3D.new()
    m.albedo_color = col
    m.roughness = 0.8
    mi.material_override = m
    add_child(mi)
    return mi

func build_body(c: Color) -> void:
    var cs := CollisionShape3D.new()
    var cap := CapsuleShape3D.new()
    cap.radius = 0.35
    cap.height = 1.8
    cs.shape = cap
    cs.position.y = 0.9
    add_child(cs)
    model = ModelS.new()
    add_child(model)
    model.build(c)
    flash = model.flash

func tick(delta: float) -> void:
    shoot_t = maxf(0.0, shoot_t - delta)
    if model:
        model.shooting = shoot_t > 0.0
        model.animate(delta, Vector2(velocity.x, velocity.z).length())
    cooldown = maxf(0.0, cooldown - delta)
    gren_cd = maxf(0.0, gren_cd - delta)
    wall_cd = maxf(0.0, wall_cd - delta)
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0 and flash:
            flash.visible = false
    if reload_left > 0.0:
        reload_left -= delta
        if reload_left <= 0.0:
            var wid: String = weapons[cur]
            var w: Dictionary = WDB.W[wid]
            var need: int = int(w["mag"]) - int(mags[wid])
            var take := mini(need, reserve)
            mags[wid] = int(mags[wid]) + take
            reserve -= take

func start_reload() -> void:
    var wid: String = weapons[cur]
    var w: Dictionary = WDB.W[wid]
    if int(w["mag"]) == 0 or reload_left > 0.0 or reserve <= 0 or int(mags[wid]) >= int(w["mag"]):
        return
    reload_left = float(w["reload"])

func switch_weapon() -> void:
    cur = (cur + 1) % weapons.size()
    reload_left = 0.0

func _lowest_idx() -> int:
    var li := -1
    var lr := 99.0
    for i in weapons.size():
        var r: float = float(WDB.W[weapons[i]]["rank"])
        if r > 0.0 and r < lr:
            lr = r
            li = i
    return li

func wants(kind: String) -> bool:
    match kind:
        "medkit":
            return hp < 100.0
        "armor":
            return armor < 100.0
        "ammo":
            return reserve < 300
        "grenade":
            return grenades < 6
        "wall":
            return walls < 5
        "helmet":
            return not helmet
        _:
            if weapons.has(kind):
                return false
            if weapons.size() < max_weapons:
                return true
            var li := _lowest_idx()
            return li >= 0 and float(WDB.W[kind]["rank"]) > float(WDB.W[weapons[li]]["rank"])

func add_weapon(id: String) -> void:
    if weapons.has(id):
        return
    if weapons.size() < max_weapons:
        weapons.append(id)
        cur = weapons.size() - 1
    else:
        var li := _lowest_idx()
        if li < 0:
            return
        mags.erase(weapons[li])
        weapons[li] = id
        cur = li
    mags[id] = int(WDB.W[id]["mag"])
    reload_left = 0.0

func pickup(kind: String) -> void:
    match kind:
        "medkit":
            hp = minf(100.0, hp + 50.0)
        "armor":
            armor = minf(100.0, armor + 50.0)
        "ammo":
            reserve += 60
        "grenade":
            grenades += 2
        "wall":
            walls += 1
        "helmet":
            helmet = true
            if model:
                model.set_helmet(true)
        _:
            add_weapon(kind)

func fire(origin: Vector3, dir: Vector3) -> bool:
    if not alive or cooldown > 0.0 or reload_left > 0.0:
        return false
    var wid: String = weapons[cur]
    var w: Dictionary = WDB.W[wid]
    if int(w["mag"]) > 0:
        if int(mags[wid]) <= 0:
            start_reload()
            return false
        mags[wid] = int(mags[wid]) - 1
    cooldown = float(w["rate"])
    for i in int(w["pellets"]):
        var rnd := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
        _ray(origin, (dir + rnd * float(w["spread"])).normalized(), w)
    if flash:
        flash.visible = true
        flash_t = 0.05
    shoot_t = 0.3
    shot.emit(origin, wid)
    return true

func _ray(origin: Vector3, d: Vector3, w: Dictionary) -> void:
    var q := PhysicsRayQueryParameters3D.create(origin, origin + d * float(w["range"]))
    q.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(q)
    if hit.is_empty():
        return
    var c = hit["collider"]
    var hp_pos: Vector3 = hit["position"]
    if c != null and c.has_method("take_damage"):
        var head: bool = (hp_pos.y - c.global_position.y) > 1.55
        c.take_damage(float(w["dmg"]), self, head)
        if c.get("alive") != null:
            hit_dealt.emit(head)
    elif is_player:
        var sp := MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = 0.06
        sm.height = 0.12
        sp.mesh = sm
        get_parent().add_child(sp)
        sp.global_position = hp_pos
        get_tree().create_timer(0.4).timeout.connect(sp.queue_free)

func place_wall() -> bool:
    if not alive or walls <= 0 or wall_cd > 0.0:
        return false
    walls -= 1
    wall_cd = 1.0
    var w = WallS.new()
    get_parent().add_child(w)
    w.global_position = global_position - global_transform.basis.z * 2.5 + Vector3(0, 1.2, 0)
    w.rotation.y = rotation.y
    return true

func throw_grenade(origin: Vector3, dir: Vector3, speed := 20.0) -> bool:
    if not alive or grenades <= 0 or gren_cd > 0.0:
        return false
    grenades -= 1
    gren_cd = 1.0
    var g = GrenadeS.new()
    g.thrower = self
    g.game = get_parent()
    g.vel = dir.normalized() * speed
    get_parent().add_child(g)
    g.global_position = origin
    return true

func take_damage(amount: float, killer, head := false) -> void:
    if not alive:
        return
    if head:
        amount *= 1.2 if helmet else 2.0
    var absorbed := minf(armor, amount * 0.5)
    armor -= absorbed
    hp -= amount - absorbed
    damaged.emit(self, amount)
    if hp <= 0.0:
        die(killer)

func die(killer) -> void:
    alive = false
    hp = 0.0
    collision_layer = 0
    collision_mask = 0
    if killer != null and is_instance_valid(killer) and killer != self:
        killer.kills += 1
    died.emit(self, killer)
    on_death_visual()

func on_death_visual() -> void:
    if model and model.use_glb:
        model.play_death()
    else:
        rotation.x = -PI / 2.0
