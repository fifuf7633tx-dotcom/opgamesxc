extends Node3D

const PlayerS := preload("res://scripts/player/player.gd")
const BotS := preload("res://scripts/ai/bot.gd")
const WDB := preload("res://scripts/weapons/weapon_db.gd")
const ControlsS := preload("res://scripts/player/touch_controls.gd")
const CarS := preload("res://scripts/gameplay/car.gd")
const HudS := preload("res://scripts/gameplay/hud.gd")

const HALF := 160.0
const PHASE_R := [100.0, 60.0, 32.0, 15.0, 4.0]

var mode := "solo"
var rng := RandomNumberGenerator.new()
var fighters: Array = []
var loot: Array = []
var occupied: Array = []
var mats := {}
var player
var hud
var controls
var ended := false
var match_time := 0.0
var loot_tick := 0.0
var drops: Array = []
var cars: Array = []
var drop_timer := 50.0
var zone_dmg_t := 0.0
var quality := 1

var zone_on := true
var zone_center := Vector2.ZERO
var zone_radius := 150.0
var zone_phase := -1
var zone_state := "wait"
var zone_timer := 45.0
var zone_final := false
var zone_from_r := 150.0
var zone_to_r := 150.0
var zone_from_c := Vector2.ZERO
var zone_to_c := Vector2.ZERO
var zone_mesh: MeshInstance3D

var sfx := {}
var sfx_playing := 0

func _ready() -> void:
    mode = str(Save.data["mode"])
    quality = int(Save.data["quality"])
    map_id = clampi(int(Save.data["map"]), 0, 3)
    rng.seed = 20260101
    if quality == 0:
        get_viewport().scaling_3d_scale = 0.75
    elif quality == 2:
        get_viewport().msaa_3d = Viewport.MSAA_2X
    sfx = {
        "light": _make_sfx(0.18, 22.0, 120.0, 0.8), "heavy": _make_sfx(0.3, 14.0, 80.0, 0.9),
        "sniper": _make_sfx(0.4, 9.0, 60.0, 0.85), "boom": _make_sfx(0.7, 5.0, 45.0, 0.9), "hit": _make_sfx(0.12, 30.0, 300.0, 0.2),
    }
    _setup_env()
    _build_map()
    _spawn_loot()
    _spawn_fighters()
    _spawn_cars()
    _setup_ui()
    _setup_zone()

# ---------------- helpers ----------------
func mat(c: Color) -> StandardMaterial3D:
    if not mats.has(c):
        var m := StandardMaterial3D.new()
        m.albedo_color = c
        m.roughness = 0.9
        mats[c] = m
    return mats[c]

func box(parent: Node, pos: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
    var b: Node3D = StaticBody3D.new() if solid else Node3D.new()
    b.position = pos
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.material_override = mat(color)
    b.add_child(mi)
    if solid:
        var cs := CollisionShape3D.new()
        var s := BoxShape3D.new()
        s.size = size
        cs.shape = s
        b.add_child(cs)
    parent.add_child(b)
    return b

func _make_sfx(length: float, decay: float, freq: float, noise: float) -> AudioStreamWAV:
    var rate := 22050
    var n := int(rate * length)
    var data := PackedByteArray()
    data.resize(n * 2)
    for i in n:
        var t := float(i) / rate
        var v := ((randf() * 2.0 - 1.0) * noise + sin(TAU * freq * t) * (1.0 - noise)) * exp(-t * decay)
        data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 28000.0))
    var s := AudioStreamWAV.new()
    s.format = AudioStreamWAV.FORMAT_16_BITS
    s.mix_rate = rate
    s.data = data
    return s

# ---------------- environment & map ----------------
func _setup_env() -> void:
    var we := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    sky.sky_material = ProceduralSkyMaterial.new()
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    if quality >= 1:
        env.fog_enabled = true
        env.fog_light_color = FOG[map_id]
        env.fog_density = 0.002
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-50, -30, 0)
    sun.shadow_enabled = quality >= 1
    sun.directional_shadow_max_distance = 80.0 if quality == 1 else 150.0
    add_child(sun)

const MAP_NAMES := ["Green Island", "Desert Ruins", "Snow Valley", "Urban Zone"]
const GROUND := [Color(0.32, 0.5, 0.25), Color(0.76, 0.65, 0.4), Color(0.9, 0.93, 0.97), Color(0.35, 0.36, 0.38)]
const WATER := [Color(0.1, 0.3, 0.6), Color(0.55, 0.45, 0.3), Color(0.6, 0.75, 0.85), Color(0.18, 0.18, 0.2)]
const FOG := [Color(0.7, 0.8, 0.9), Color(0.9, 0.8, 0.6), Color(0.85, 0.9, 0.95), Color(0.6, 0.62, 0.66)]
var map_id := 0
var town_pal: Array = []

func _build_map() -> void:
    box(self, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), GROUND[map_id])
    var water := MeshInstance3D.new()
    var pm := PlaneMesh.new()
    pm.size = Vector2(3000, 3000)
    water.mesh = pm
    water.position.y = -0.3
    var wm := StandardMaterial3D.new()
    wm.albedo_color = WATER[map_id]
    wm.roughness = 0.1 if map_id == 0 else 0.9
    water.material_override = wm
    add_child(water)
    match map_id:
        0:
            _map_island()
        1:
            _map_desert()
        2:
            _map_snow()
        _:
            _map_city()

func _sites(mil: Vector2, fac: Vector2, wh: Vector2) -> void:
    _military(mil)
    _factory(fac)
    var w := _building(Vector3(wh.x, 0, wh.y), 18, 12, Color(0.55, 0.55, 0.6), 0)
    _building_loot(w, 18, 12, 3)
    occupied.append(Vector3(wh.x, wh.y, 16))

func _map_island() -> void:
    town_pal = [Color(0.75, 0.7, 0.6), Color(0.65, 0.5, 0.45), Color(0.6, 0.65, 0.7), Color(0.8, 0.78, 0.7)]
    box(self, Vector3(25, 0.03, 0), Vector3(10, 0.05, HALF * 2), Color(0.15, 0.4, 0.7), false)
    _town(Vector2(-60, -40), 8, false)
    _town(Vector2(50, 55), 8, false)
    _town(Vector2(-115, -10), 4, true)
    _town(Vector2(110, 10), 4, true)
    _town(Vector2(0, 125), 3, true)
    _road(Vector2(-60, -40), Vector2(50, 55))
    _road(Vector2(50, 55), Vector2(0, 125))
    _road(Vector2(-60, -40), Vector2(-115, -10))
    _airport(Vector2(-95, 95))
    _sites(Vector2(95, -95), Vector2(-20, -120), Vector2(30, -30))
    for hp_pos in [Vector2(-20, 40), Vector2(115, 95), Vector2(-120, -100), Vector2(10, 10)]:
        _hill(hp_pos)
    _trees([60, 100, 140][quality], 0)

func _map_desert() -> void:
    town_pal = [Color(0.85, 0.75, 0.55), Color(0.8, 0.65, 0.45), Color(0.7, 0.55, 0.4), Color(0.9, 0.8, 0.65)]
    _town(Vector2(-60, -50), 8, false)
    _town(Vector2(60, 40), 8, false)
    _town(Vector2(-110, 30), 4, true)
    _town(Vector2(105, -30), 4, true)
    _town(Vector2(0, 120), 3, true)
    _road(Vector2(-60, -50), Vector2(60, 40))
    _road(Vector2(60, 40), Vector2(0, 120))
    _sites(Vector2(100, -100), Vector2(-30, -120), Vector2(0, 0))
    for hp_pos in [Vector2(-30, 40), Vector2(120, 100), Vector2(-120, -100), Vector2(20, -60), Vector2(-100, 100)]:
        _hill(hp_pos, Color(0.8, 0.68, 0.42))
    _trees([20, 35, 50][quality], 1)

func _map_snow() -> void:
    town_pal = [Color(0.8, 0.85, 0.9), Color(0.6, 0.65, 0.75), Color(0.75, 0.7, 0.65), Color(0.5, 0.55, 0.6)]
    _town(Vector2(-50, -60), 8, false)
    _town(Vector2(60, 50), 8, false)
    _town(Vector2(-120, 30), 4, true)
    _town(Vector2(110, -20), 4, true)
    _town(Vector2(-10, 120), 3, true)
    _road(Vector2(-50, -60), Vector2(60, 50))
    _road(Vector2(-50, -60), Vector2(-120, 30))
    _airport(Vector2(-100, 100))
    _sites(Vector2(100, -100), Vector2(0, -125), Vector2(20, 0))
    for hp_pos in [Vector2(-20, 30), Vector2(120, 100), Vector2(-120, -100), Vector2(30, -60), Vector2(70, -20)]:
        _hill(hp_pos, Color(0.92, 0.95, 1.0))
    _trees([80, 130, 180][quality], 2)

func _map_city() -> void:
    town_pal = [Color(0.55, 0.55, 0.58), Color(0.65, 0.6, 0.55), Color(0.5, 0.5, 0.55), Color(0.6, 0.62, 0.66)]
    for c in [Vector2(-60, -50), Vector2(60, -50), Vector2(-60, 60), Vector2(60, 60)]:
        _town(c, 12, false)
    _road(Vector2(-60, -50), Vector2(60, -50))
    _road(Vector2(-60, 60), Vector2(60, 60))
    _road(Vector2(-60, -50), Vector2(-60, 60))
    _road(Vector2(60, -50), Vector2(60, 60))
    _road(Vector2(0, -120), Vector2(0, 120))
    for gx in [-20, 0, 20]:
        for gz in [-20, 0, 20]:
            var h := rng.randf_range(20.0, 40.0)
            box(self, Vector3(gx, h / 2.0, gz), Vector3(10, h, 10), Color(0.4, 0.45, 0.55))
            occupied.append(Vector3(gx, gz, 8))
    var fac := _building(Vector3(0, 0, -125), 22, 16, Color(0.5, 0.4, 0.35), 0)
    _building_loot(fac, 22, 16, 4)
    occupied.append(Vector3(0, -125, 18))
    var wh := _building(Vector3(0, 0, 118), 18, 12, Color(0.55, 0.55, 0.6), 0)
    _building_loot(wh, 18, 12, 3)
    occupied.append(Vector3(0, 118, 14))
    _trees([15, 25, 35][quality], 0)

func _road(a: Vector2, b: Vector2) -> void:
    var d := b - a
    var r := box(self, Vector3((a.x + b.x) / 2.0, 0.03, (a.y + b.y) / 2.0), Vector3(6, 0.06, d.length()), Color(0.2, 0.2, 0.22), false)
    r.rotation.y = atan2(d.x, d.y)

func _hill(p: Vector2, col := Color(0.35, 0.42, 0.25)) -> void:
    var cm := CylinderMesh.new()
    cm.top_radius = 6.0
    cm.bottom_radius = 22.0
    cm.height = 9.0
    var body := StaticBody3D.new()
    body.position = Vector3(p.x, 4.5, p.y)
    var mi := MeshInstance3D.new()
    mi.mesh = cm
    mi.material_override = mat(col)
    body.add_child(mi)
    var cs := CollisionShape3D.new()
    cs.shape = cm.create_convex_shape()
    body.add_child(cs)
    add_child(body)
    occupied.append(Vector3(p.x, p.y, 22))

func _trees(count: int, kind: int) -> void:
    var trunk := CylinderMesh.new()
    trunk.top_radius = 0.25
    trunk.bottom_radius = 0.3
    trunk.height = 3.0
    var leaf := SphereMesh.new()
    leaf.radius = 1.8
    leaf.height = 3.6
    var cone := CylinderMesh.new()
    cone.top_radius = 0.0
    cone.bottom_radius = 1.7
    cone.height = 3.6
    var shape := CylinderShape3D.new()
    shape.radius = 0.3
    shape.height = 3.0
    var placed := 0
    var tries := 0
    while placed < count and tries < count * 6:
        tries += 1
        var p := Vector2(rng.randf_range(-HALF + 5, HALF - 5), rng.randf_range(-HALF + 5, HALF - 5))
        if _is_occupied(p, 3.0) or (map_id == 0 and absf(p.x - 25.0) < 7.0):
            continue
        placed += 1
        var t := StaticBody3D.new()
        t.position = Vector3(p.x, 1.5, p.y)
        var m1 := MeshInstance3D.new()
        m1.mesh = trunk
        m1.material_override = mat(Color(0.2, 0.5, 0.25) if kind == 1 else Color(0.4, 0.28, 0.15))
        t.add_child(m1)
        if kind != 1:
            var m2 := MeshInstance3D.new()
            m2.mesh = cone if kind == 2 else leaf
            m2.position.y = 2.8 if kind == 2 else 2.6
            m2.material_override = mat(Color(0.75, 0.88, 0.82) if kind == 2 else Color(0.12, 0.4, 0.15))
            t.add_child(m2)
        var cs := CollisionShape3D.new()
        cs.shape = shape
        t.add_child(cs)
        add_child(t)

func _is_occupied(p: Vector2, margin: float) -> bool:
    for o in occupied:
        if Vector2(o.x, o.y).distance_to(p) < o.z + margin:
            return true
    return false

func _building(pos: Vector3, w: float, d: float, color: Color, rot90: int) -> Node3D:
    var root := Node3D.new()
    root.position = pos
    root.rotation.y = rot90 * PI / 2.0
    add_child(root)
    var h := 3.2
    var t := 0.3
    var door := 2.4
    box(root, Vector3(0, h / 2, -d / 2), Vector3(w, h, t), color)
    box(root, Vector3(-w / 2, h / 2, 0), Vector3(t, h, d), color)
    box(root, Vector3(w / 2, h / 2, 0), Vector3(t, h, d), color)
    var seg := (w - door) / 2.0
    box(root, Vector3(-(door / 2 + seg / 2), h / 2, d / 2), Vector3(seg, h, t), color)
    box(root, Vector3((door / 2 + seg / 2), h / 2, d / 2), Vector3(seg, h, t), color)
    box(root, Vector3(0, h - 0.4, d / 2), Vector3(door, 0.8, t), color)
    box(root, Vector3(0, h + 0.15, 0), Vector3(w + 0.4, 0.3, d + 0.4), color.darkened(0.3))
    box(root, Vector3(-w / 4, 0.5, -d / 4), Vector3(1.2, 1.0, 1.2), Color(0.45, 0.33, 0.2))
    return root

func _building_loot(b: Node3D, w: float, d: float, n: int) -> void:
    for i in n:
        var lp := b.to_global(Vector3(rng.randf_range(-w / 2 + 1.5, w / 2 - 1.5), 0.6, rng.randf_range(-d / 2 + 1.5, d / 2 - 2.0)))
        _add_loot(lp, _roll_loot())

func _town(c: Vector2, n: int, small: bool) -> void:
    occupied.append(Vector3(c.x, c.y, 30))
    var pal := town_pal
    for i in n:
        var gx := i % 4
        var gz := i / 4
        var p := c + Vector2((gx - 1.5) * 18.0 + rng.randf_range(-2, 2), (gz - 0.5) * 18.0 + rng.randf_range(-2, 2))
        var w := rng.randf_range(5, 8) if small else rng.randf_range(7, 14)
        var d := rng.randf_range(5, 8) if small else rng.randf_range(7, 12)
        var b := _building(Vector3(p.x, 0, p.y), w, d, pal[rng.randi() % pal.size()], rng.randi() % 4)
        _building_loot(b, w, d, 1 if small else 2)

func _military(c: Vector2) -> void:
    occupied.append(Vector3(c.x, c.y, 34))
    var col := Color(0.3, 0.35, 0.25)
    for s in [-1, 1]:
        for seg in [-1, 1]:
            box(self, Vector3(c.x + seg * 12.5, 1.5, c.y + s * 20), Vector3(15, 3, 0.5), col)
            box(self, Vector3(c.x + s * 20, 1.5, c.y + seg * 12.5), Vector3(0.5, 3, 15), col)
    for off in [Vector2(-8, -8), Vector2(8, -6), Vector2(0, 8)]:
        var b := _building(Vector3(c.x + off.x, 0, c.y + off.y), 9, 7, col, 0)
        _building_loot(b, 9, 7, 3)
    box(self, Vector3(c.x + 15, 5, c.y + 15), Vector3(3, 10, 3), Color(0.25, 0.28, 0.2))

func _airport(c: Vector2) -> void:
    occupied.append(Vector3(c.x, c.y, 40))
    box(self, Vector3(c.x, 0.03, c.y), Vector3(14, 0.06, 90), Color(0.15, 0.15, 0.17), false)
    var h := _building(Vector3(c.x + 22, 0, c.y), 20, 16, Color(0.7, 0.7, 0.75), 3)
    _building_loot(h, 20, 16, 4)
    box(self, Vector3(c.x - 18, 7, c.y + 20), Vector3(4, 14, 4), Color(0.8, 0.8, 0.85))

func _factory(c: Vector2) -> void:
    occupied.append(Vector3(c.x, c.y, 24))
    var f := _building(Vector3(c.x, 0, c.y), 22, 16, Color(0.5, 0.4, 0.35), 0)
    _building_loot(f, 22, 16, 4)
    for dx in [-8, 8]:
        var cm := CylinderMesh.new()
        cm.top_radius = 1.2
        cm.bottom_radius = 1.5
        cm.height = 14.0
        var body := StaticBody3D.new()
        body.position = Vector3(c.x + dx, 7, c.y - 14)
        var mi := MeshInstance3D.new()
        mi.mesh = cm
        mi.material_override = mat(Color(0.35, 0.3, 0.3))
        body.add_child(mi)
        var cs := CollisionShape3D.new()
        cs.shape = cm.create_convex_shape()
        body.add_child(cs)
        add_child(body)

# ---------------- loot ----------------
func _roll_loot() -> String:
    var pool := ["pistol", "smg", "rifle", "shotgun", "sniper", "medkit", "armor", "ammo", "ammo", "medkit", "smg", "rifle", "grenade", "grenade", "wall", "helmet"]
    return pool[rng.randi() % pool.size()]

func _loot_name(kind: String) -> String:
    if WDB.W.has(kind):
        return str(WDB.W[kind]["name"])
    return str(WDB.LOOT_NAMES[kind])

func _add_loot(pos: Vector3, kind: String) -> void:
    var n := Node3D.new()
    n.position = pos
    n.set_meta("kind", kind)
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(0.7, 0.25, 0.4) if WDB.W.has(kind) else Vector3(0.4, 0.4, 0.4)
    mi.mesh = bm
    mi.material_override = mat(WDB.LOOT_COLORS.get(kind, Color(1.0, 0.55, 0.1)))
    n.add_child(mi)
    var lb := Label3D.new()
    lb.text = _loot_name(kind)
    lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    lb.position.y = 0.7
    lb.pixel_size = 0.008
    n.add_child(lb)
    add_child(n)
    loot.append(n)

func _spawn_loot() -> void:
    if mode == "practice" or mode == "training":
        return
    for i in 50:
        var p := Vector2(rng.randf_range(-HALF + 10, HALF - 10), rng.randf_range(-HALF + 10, HALF - 10))
        if not _is_occupied(p, 2.0):
            _add_loot(Vector3(p.x, 0.6, p.y), _roll_loot())

func find_loot(f, rng_m: float):
    var best = null
    var bs := INF
    for l in loot:
        var kind: String = l.get_meta("kind")
        if not f.wants(kind):
            continue
        var d: float = f.global_position.distance_to(l.global_position)
        if d > rng_m:
            continue
        var score := d - (30.0 if kind == "medkit" and f.hp < 60.0 else 0.0)
        if score < bs:
            bs = score
            best = l
    return best

func _loot_check() -> void:
    for f in fighters:
        if not f.alive:
            continue
        for i in range(loot.size() - 1, -1, -1):
            var l: Node3D = loot[i]
            if f.global_position.distance_squared_to(l.global_position) < 4.0:
                var kind: String = l.get_meta("kind")
                if f.wants(kind):
                    f.pickup(kind)
                    l.queue_free()
                    loot.remove_at(i)
                    if f.is_player:
                        hud.feed("Picked up " + _loot_name(kind))

# ---------------- fighters ----------------
func _spawn_point() -> Vector3:
    for i in 40:
        var a := rng.randf() * TAU
        var r := rng.randf_range(40.0, 140.0)
        var p := Vector2(cos(a), sin(a)) * r
        if not _is_occupied(p, 6.0):
            return Vector3(p.x, 1.5, p.y)
    return Vector3(0, 1.5, 0)

func _register(f) -> void:
    fighters.append(f)
    f.died.connect(_on_died)
    f.shot.connect(_on_shot)

func _spawn_fighters() -> void:
    controls = ControlsS.new()
    player = PlayerS.new()
    player.controls = controls
    player.position = _spawn_point() if mode in ["solo", "bots"] else Vector3(0, 1.5, 10)
    if mode == "practice" or mode == "training":
        player.max_weapons = 9
        player.reserve = 999
        player.grenades = 99
        player.walls = 99
    add_child(player)
    if mode == "practice" or mode == "training":
        for id in WDB.ORDER:
            player.add_weapon(id)
    _register(player)
    player.damaged.connect(_on_player_damaged)
    player.hit_dealt.connect(_on_player_hit)
    var cols := [Color(0.8, 0.2, 0.2), Color(0.9, 0.6, 0.1), Color(0.6, 0.2, 0.7), Color(0.2, 0.7, 0.5), Color(0.7, 0.7, 0.2)]
    var diff := int(Save.data["difficulty"])
    if mode == "solo" or mode == "bots":
        var n := clampi(int(Save.data["bots"]), 1, 49)
        for i in n:
            var b = BotS.new()
            b.position = _spawn_point()
            b.max_weapons = 3
            add_child(b)
            b.setup(self, diff, cols[i % cols.size()], "Bot %d" % (i + 1))
            _register(b)
    elif mode == "training":
        for i in 8:
            var b = BotS.new()
            b.stationary = true
            b.position = Vector3(-14 + i * 4, 1.0, -15 - (i % 2) * 15)
            add_child(b)
            b.setup(self, 0, Color(0.9, 0.9, 0.2), "Target %d" % (i + 1))
            _register(b)

func _spawn_cars() -> void:
    var full := mode in ["solo", "bots"]
    var n := 6 if full else 2
    var cols := [Color(0.75, 0.1, 0.1), Color(0.1, 0.3, 0.7), Color(0.9, 0.9, 0.9), Color(0.1, 0.1, 0.1), Color(0.9, 0.6, 0.1), Color(0.1, 0.5, 0.3)]
    for i in n:
        var c = CarS.new()
        c.game = self
        c.paint_color = cols[i % cols.size()]
        var p := _spawn_point() if full else Vector3(-8.0 + i * 16.0, 0, 14)
        c.position = Vector3(p.x, 0.3, p.z)
        c.rotation.y = rng.randf() * TAU
        add_child(c)
        cars.append(c)

func nearest_car(pos: Vector3, max_d: float):
    var best = null
    var bd := max_d
    for c in cars:
        if not is_instance_valid(c) or c.driver != null:
            continue
        var d := pos.distance_to(c.global_position)
        if d < bd:
            bd = d
            best = c
    return best

func alive_count() -> int:
    var n := 0
    for f in fighters:
        if f.alive:
            n += 1
    return n

func _on_died(victim, killer) -> void:
    var kn := "The zone"
    if killer != null and is_instance_valid(killer):
        kn = killer.fighter_name
    hud.feed("%s eliminated %s" % [kn, victim.fighter_name])
    if killer == player and victim != player:
        hud.kill_icon(victim.fighter_name)
    if ended or not (mode in ["solo", "bots"]):
        return
    var alive := alive_count()
    if victim == player:
        ended = true
        Save.record_match(player.kills, alive + 1, false)
        hud.show_result("ELIMINATED", "Placement #%d    Kills %d" % [alive + 1, player.kills])
    elif alive == 1 and player.alive:
        ended = true
        Save.record_match(player.kills, 1, true)
        hud.show_result("WINNER", "Kills %d" % player.kills)

func _on_shot(pos: Vector3, wid: String) -> void:
    if player == null or wid == "knife" or sfx_playing >= 12:
        return
    if pos.distance_to(player.global_position) > 70.0:
        return
    var key := "light"
    if wid == "shotgun":
        key = "heavy"
    elif wid == "sniper":
        key = "sniper"
    var p := AudioStreamPlayer3D.new()
    p.stream = sfx[key]
    p.position = pos
    p.unit_size = 12.0
    p.max_distance = 80.0
    add_child(p)
    sfx_playing += 1
    p.finished.connect(func():
        sfx_playing -= 1
        p.queue_free())
    p.play()

func explosion_fx(pos: Vector3) -> void:
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 1.0
    sm.height = 2.0
    mi.mesh = sm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(1.0, 0.6, 0.15, 0.8)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mi.material_override = m
    mi.position = pos
    add_child(mi)
    var tw := create_tween()
    tw.tween_property(mi, "scale", Vector3.ONE * 8.0, 0.35)
    tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.35)
    tw.tween_callback(mi.queue_free)
    var p := AudioStreamPlayer3D.new()
    p.stream = sfx["boom"]
    p.position = pos
    p.unit_size = 25.0
    p.max_distance = 150.0
    add_child(p)
    p.finished.connect(p.queue_free)
    p.play()

func _on_player_hit(head: bool) -> void:
    if hud:
        hud.hit_marker(head)

func _spawn_airdrop() -> void:
    var p := zone_point()
    var c := Node3D.new()
    c.position = Vector3(p.x, 90.0, p.z)
    c.set_meta("landed", false)
    c.set_meta("age", 0.0)
    box(c, Vector3.ZERO, Vector3(1.2, 1.2, 1.2), Color(0.9, 0.4, 0.1), false)
    box(c, Vector3(0, 2.2, 0), Vector3(3.0, 0.2, 3.0), Color(0.95, 0.95, 0.95), false)
    add_child(c)
    drops.append(c)
    hud.feed("Airdrop incoming! Check the map.")

func _land_airdrop(c: Node3D) -> void:
    c.set_meta("landed", true)
    c.get_child(1).queue_free()
    var kinds := ["sniper", "rifle", "armor", "medkit", "ammo", "grenade", "helmet", "wall"]
    for i in 5:
        var a := TAU * float(i) / 5.0
        _add_loot(c.position + Vector3(cos(a) * 1.8, 0.0, sin(a) * 1.8), kinds[randi() % kinds.size()])
    hud.feed("Airdrop landed!")

func _airdrop_step(delta: float) -> void:
    if ended or not (mode in ["solo", "bots"]):
        return
    drop_timer -= delta
    if drop_timer <= 0.0:
        drop_timer = randf_range(60.0, 90.0)
        _spawn_airdrop()
    for i in range(drops.size() - 1, -1, -1):
        var d: Node3D = drops[i]
        if not is_instance_valid(d):
            drops.remove_at(i)
            continue
        if not d.get_meta("landed"):
            d.position.y = maxf(0.6, d.position.y - 9.0 * delta)
            if d.position.y <= 0.6:
                _land_airdrop(d)
        else:
            d.set_meta("age", float(d.get_meta("age")) + delta)
            if float(d.get_meta("age")) > 60.0:
                d.queue_free()
                drops.remove_at(i)

func _on_player_damaged(_v, _a) -> void:
    if hud:
        hud.flash_damage()
    _play2d("hit")

func _play2d(key: String) -> void:
    var p := AudioStreamPlayer.new()
    p.stream = sfx[key]
    add_child(p)
    p.finished.connect(p.queue_free)
    p.play()

# ---------------- UI ----------------
func _setup_ui() -> void:
    var cl := CanvasLayer.new()
    add_child(cl)
    cl.add_child(controls)
    hud = HudS.new()
    cl.add_child(hud)
    hud.setup(self)

# ---------------- safe zone ----------------
func _setup_zone() -> void:
    zone_on = (mode == "solo")
    zone_mesh = MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 1.0
    cm.bottom_radius = 1.0
    cm.height = 120.0
    cm.cap_top = false
    cm.cap_bottom = false
    cm.radial_segments = 48
    cm.rings = 1
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.1, 0.3, 1.0, 0.25)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    zone_mesh.mesh = cm
    zone_mesh.material_override = m
    zone_mesh.position.y = 60.0
    zone_mesh.visible = zone_on
    add_child(zone_mesh)
    _update_zone_mesh()

func _update_zone_mesh() -> void:
    zone_mesh.scale = Vector3(zone_radius, 1, zone_radius)
    zone_mesh.position.x = zone_center.x
    zone_mesh.position.z = zone_center.y

func in_zone(p: Vector3, margin: float) -> bool:
    if not zone_on:
        return true
    return Vector2(p.x, p.z).distance_to(zone_center) < zone_radius - margin

func zone_point() -> Vector3:
    var r := zone_radius if zone_on else 120.0
    var a := randf() * TAU
    var d := sqrt(randf()) * r * 0.8
    var p := zone_center + Vector2(cos(a), sin(a)) * d
    return Vector3(p.x, 0, p.y)

func _process(delta: float) -> void:
    if ended:
        pass
    else:
        match_time += delta
    for l in loot:
        l.rotate_y(delta)
    loot_tick -= delta
    if loot_tick <= 0.0:
        loot_tick = 0.25
        _loot_check()
    _airdrop_step(delta)
    if zone_on:
        _zone_step(delta)

func _zone_step(delta: float) -> void:
    if not zone_final:
        zone_timer -= delta
    if zone_state == "wait" and not zone_final and zone_timer <= 0.0:
        zone_phase += 1
        zone_state = "shrink"
        zone_timer = 30.0
        zone_from_r = zone_radius
        zone_to_r = PHASE_R[zone_phase]
        zone_from_c = zone_center
        var a := randf() * TAU
        zone_to_c = zone_from_c + Vector2(cos(a), sin(a)) * (zone_from_r - zone_to_r) * sqrt(randf()) * 0.8
    elif zone_state == "shrink":
        var t := 1.0 - maxf(zone_timer, 0.0) / 30.0
        zone_radius = lerpf(zone_from_r, zone_to_r, t)
        zone_center = zone_from_c.lerp(zone_to_c, t)
        _update_zone_mesh()
        if zone_timer <= 0.0:
            zone_state = "wait"
            zone_timer = 40.0
            if zone_phase + 1 >= PHASE_R.size():
                zone_final = true
    zone_dmg_t -= delta
    if zone_dmg_t <= 0.0:
        zone_dmg_t = 1.0
        for f in fighters:
            if f.alive and not in_zone(f.global_position, 0.0):
                f.take_damage(3.0 + maxf(zone_phase, 0) * 1.5, null)
