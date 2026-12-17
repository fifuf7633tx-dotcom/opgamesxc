extends Node3D
# Procedural humanoid soldier (original design). Feet at y = 0, faces -Z.

var shirt_mats: Array = []
var flash: MeshInstance3D
var crouch := false
var torso: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var cap_node: Node3D
var helmet_node: MeshInstance3D
var t := 0.0
const GLB := "res://assets/models/character.glb"
const MODEL_YAW := PI
var use_glb := false
var anim: AnimationPlayer
var anim_names := {}
var current := ""
var shooting := false
var dead := false

func _mat(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = 0.85
    return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, shirt := false) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.position = pos
    var m := _mat(c)
    mi.material_override = m
    if shirt:
        shirt_mats.append(m)
    parent.add_child(mi)
    return mi

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
    var n := Node3D.new()
    n.position = pos
    parent.add_child(n)
    return n

func _build_box(shirt_col: Color) -> void:
    var skins := [Color(0.87, 0.7, 0.57), Color(0.7, 0.52, 0.38), Color(0.55, 0.38, 0.27), Color(0.95, 0.8, 0.68)]
    var pants_cols := [Color(0.2, 0.22, 0.3), Color(0.25, 0.27, 0.2), Color(0.18, 0.18, 0.2), Color(0.35, 0.3, 0.22)]
    var cap_cols := [Color(0.1, 0.1, 0.12), Color(0.7, 0.15, 0.15), Color(0.15, 0.3, 0.6), Color(0.85, 0.85, 0.85)]
    var skin: Color = skins[randi() % skins.size()]
    var pants: Color = pants_cols[randi() % pants_cols.size()]
    var capc: Color = cap_cols[randi() % cap_cols.size()]
    var dark := Color(0.08, 0.08, 0.09)
    var vest := shirt_col.darkened(0.45)

    _box(self, Vector3(0.36, 0.2, 0.22), Vector3(0, 0.92, 0), pants)
    leg_l = _pivot(self, Vector3(-0.1, 0.9, 0))
    leg_r = _pivot(self, Vector3(0.1, 0.9, 0))
    for lg in [leg_l, leg_r]:
        _box(lg, Vector3(0.15, 0.8, 0.17), Vector3(0, -0.4, 0), pants)
        _box(lg, Vector3(0.17, 0.12, 0.27), Vector3(0, -0.84, -0.04), dark)

    torso = _pivot(self, Vector3(0, 1.02, 0))
    _box(torso, Vector3(0.44, 0.55, 0.25), Vector3(0, 0.28, 0), shirt_col, true)
    _box(torso, Vector3(0.47, 0.3, 0.28), Vector3(0, 0.36, 0), vest)
    _box(torso, Vector3(0.32, 0.38, 0.16), Vector3(0, 0.3, 0.2), Color(0.2, 0.25, 0.15))
    # head
    var head := _pivot(torso, Vector3(0, 0.68, 0))
    var hm := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.14
    sm.height = 0.28
    hm.mesh = sm
    hm.material_override = _mat(skin)
    head.add_child(hm)
    _box(head, Vector3(0.04, 0.03, 0.02), Vector3(-0.055, 0.02, -0.125), dark)
    _box(head, Vector3(0.04, 0.03, 0.02), Vector3(0.055, 0.02, -0.125), dark)
    cap_node = _pivot(head, Vector3.ZERO)
    _box(cap_node, Vector3(0.29, 0.08, 0.3), Vector3(0, 0.11, 0), capc)
    _box(cap_node, Vector3(0.2, 0.02, 0.12), Vector3(0, 0.09, -0.2), capc)
    helmet_node = MeshInstance3D.new()
    var hs := SphereMesh.new()
    hs.radius = 0.17
    hs.height = 0.3
    helmet_node.mesh = hs
    helmet_node.material_override = _mat(Color(0.25, 0.32, 0.2))
    helmet_node.position = Vector3(0, 0.05, 0)
    helmet_node.visible = false
    head.add_child(helmet_node)
    # arms (holding a rifle pose)
    arm_r = _pivot(torso, Vector3(0.29, 0.5, 0))
    arm_l = _pivot(torso, Vector3(-0.29, 0.5, 0))
    for ar in [arm_r, arm_l]:
        _box(ar, Vector3(0.11, 0.52, 0.11), Vector3(0, -0.25, 0), shirt_col, true)
        _box(ar, Vector3(0.09, 0.09, 0.09), Vector3(0, -0.54, 0), skin)
    arm_r.rotation = Vector3(deg_to_rad(80.0), deg_to_rad(18.0), 0)
    arm_l.rotation = Vector3(deg_to_rad(72.0), deg_to_rad(-22.0), 0)
    # gun
    _box(torso, Vector3(0.07, 0.13, 0.7), Vector3(0.12, 0.38, -0.5), dark)
    _box(torso, Vector3(0.05, 0.05, 0.25), Vector3(0.12, 0.34, -0.95), dark)
    flash = MeshInstance3D.new()
    var fm := SphereMesh.new()
    fm.radius = 0.09
    fm.height = 0.18
    flash.mesh = fm
    var fmat := _mat(Color(1, 0.85, 0.3))
    fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flash.material_override = fmat
    flash.position = Vector3(0.12, 0.34, -1.12)
    flash.visible = false
    torso.add_child(flash)

func build(shirt_col: Color) -> void:
    if ResourceLoader.exists(GLB):
        var ps = load(GLB)
        if ps is PackedScene:
            _build_glb(ps, shirt_col)
            return
    _build_box(shirt_col)

func _build_glb(ps: PackedScene, shirt_col: Color) -> void:
    use_glb = true
    var inst: Node3D = ps.instantiate()
    add_child(inst)
    inst.rotation.y = _detect_yaw(inst)
    var pants_cols := [Color(0.2, 0.25, 0.4), Color(0.25, 0.27, 0.2), Color(0.18, 0.18, 0.2), Color(0.4, 0.33, 0.22)]
    for n in inst.find_children("*", "MeshInstance3D", true, false):
        var mi: MeshInstance3D = n
        var nm := String(mi.name)
        var col := Color.WHITE
        var recolor := false
        if nm.contains("Body"):
            col = shirt_col
            recolor = true
        elif nm.contains("Legs"):
            col = pants_cols[randi() % pants_cols.size()]
            recolor = true
        if recolor:
            var base := mi.get_active_material(0)
            if base is StandardMaterial3D:
                var m: StandardMaterial3D = base.duplicate()
                m.albedo_color = col
                mi.set_surface_override_material(0, m)
                if nm.contains("Body"):
                    shirt_mats.append(m)
    var aps := inst.find_children("*", "AnimationPlayer", true, false)
    if aps.size() > 0:
        anim = aps[0]
        for key in ["Idle_Gun_Shoot", "Idle_Gun", "Run_Shoot", "Run", "Walk", "Death", "Idle"]:
            for n in anim.get_animation_list():
                var full := String(n)
                if full.ends_with(key):
                    anim_names[key] = full
                    break
        for key in ["Idle_Gun", "Idle_Gun_Shoot", "Run", "Walk", "Run_Shoot", "Idle"]:
            if anim_names.has(key):
                anim.get_animation(anim_names[key]).loop_mode = Animation.LOOP_LINEAR
        _play("Idle_Gun")
    var dark := Color(0.08, 0.08, 0.09)
    _box(self, Vector3(0.07, 0.13, 0.7), Vector3(0.22, 1.2, -0.5), dark)
    _box(self, Vector3(0.05, 0.05, 0.25), Vector3(0.22, 1.17, -0.95), dark)
    flash = MeshInstance3D.new()
    var fm := SphereMesh.new()
    fm.radius = 0.09
    fm.height = 0.18
    flash.mesh = fm
    var fmat := _mat(Color(1, 0.85, 0.3))
    fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flash.material_override = fmat
    flash.position = Vector3(0.22, 1.17, -1.12)
    flash.visible = false
    add_child(flash)
    helmet_node = MeshInstance3D.new()
    var hs := SphereMesh.new()
    hs.radius = 0.17
    hs.height = 0.3
    helmet_node.mesh = hs
    helmet_node.material_override = _mat(Color(0.25, 0.32, 0.2))
    helmet_node.position = Vector3(0, 1.72, 0)
    helmet_node.visible = false
    add_child(helmet_node)

func _find_bone(skel: Skeleton3D, want: String) -> int:
    for i in skel.get_bone_count():
        var bn := skel.get_bone_name(i).to_lower().replace(".", "_")
        if bn == want:
            return i
    return -1

# Works out which way the model faces (from its shoulders) and rotates it to face -Z.
func _detect_yaw(inst: Node3D) -> float:
    var sks := inst.find_children("*", "Skeleton3D", true, false)
    if sks.size() == 0:
        return MODEL_YAW
    var skel: Skeleton3D = sks[0]
    var ir := _find_bone(skel, "shoulder_r")
    var il := _find_bone(skel, "shoulder_l")
    if ir < 0 or il < 0:
        return MODEL_YAW
    var rel := global_transform.affine_inverse() * skel.global_transform
    var pr: Vector3 = rel * skel.get_bone_global_rest(ir).origin
    var pl: Vector3 = rel * skel.get_bone_global_rest(il).origin
    var right := pr - pl
    right.y = 0.0
    if right.length() < 0.0001:
        return MODEL_YAW
    var f := Vector3.UP.cross(right)
    return PI - atan2(f.x, f.z)

func _play(name: String) -> void:
    if anim == null or current == name or not anim_names.has(name):
        return
    current = name
    anim.play(anim_names[name], 0.15)

func play_death() -> void:
    dead = true
    if use_glb and anim != null and anim_names.has("Death"):
        anim.speed_scale = 1.0
        anim.play(anim_names["Death"], 0.1)

func set_helmet(on: bool) -> void:
    helmet_node.visible = on
    if cap_node:
        cap_node.visible = not on

func animate(delta: float, spd: float) -> void:
    if use_glb:
        scale.y = lerpf(scale.y, 0.8 if crouch else 1.0, clampf(10.0 * delta, 0.0, 1.0))
        if dead or anim == null:
            return
        var want := "Idle_Gun"
        if spd > 3.2:
            want = "Run_Shoot" if shooting else "Run"
        elif spd > 0.5:
            want = "Walk"
        elif shooting:
            want = "Idle_Gun_Shoot"
        _play(want)
        anim.speed_scale = clampf(spd / 4.5, 0.8, 1.4) if spd > 0.5 else 1.0
        return
    t += delta * (4.0 + spd * 1.3)
    var amp := clampf(spd / 5.0, 0.0, 1.0)
    leg_l.rotation.x = sin(t) * 0.8 * amp
    leg_r.rotation.x = -sin(t) * 0.8 * amp
    torso.position.y = 1.02 + absf(sin(t)) * 0.03 * amp
    var breathe := sin(Time.get_ticks_msec() * 0.003) * 0.015
    arm_r.rotation.x = deg_to_rad(80.0) + sin(t * 2.0) * 0.03 * amp + breathe
    arm_l.rotation.x = deg_to_rad(72.0) + sin(t * 2.0) * 0.03 * amp + breathe
    scale.y = lerpf(scale.y, 0.78 if crouch else 1.0, clampf(10.0 * delta, 0.0, 1.0))
