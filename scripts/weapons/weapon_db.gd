extends RefCounted

const W := {
    "knife": {"name": "Knife", "dmg": 45.0, "rate": 0.55, "mag": 0, "reload": 0.0, "range": 2.6, "spread": 0.0, "pellets": 1, "rank": 0.0},
    "pistol": {"name": "Pistol", "dmg": 22.0, "rate": 0.3, "mag": 12, "reload": 1.4, "range": 60.0, "spread": 0.02, "pellets": 1, "rank": 1.0},
    "smg": {"name": "SMG", "dmg": 14.0, "rate": 0.075, "mag": 30, "reload": 1.8, "range": 50.0, "spread": 0.04, "pellets": 1, "rank": 2.0},
    "shotgun": {"name": "Shotgun", "dmg": 11.0, "rate": 0.9, "mag": 6, "reload": 2.6, "range": 25.0, "spread": 0.09, "pellets": 8, "rank": 3.0},
    "sniper": {"name": "Sniper", "dmg": 90.0, "rate": 1.5, "mag": 5, "reload": 3.0, "range": 250.0, "spread": 0.002, "pellets": 1, "rank": 3.5},
    "rifle": {"name": "Assault Rifle", "dmg": 24.0, "rate": 0.11, "mag": 30, "reload": 2.2, "range": 90.0, "spread": 0.025, "pellets": 1, "rank": 4.0},
}
const ORDER := ["pistol", "smg", "shotgun", "sniper", "rifle"]
const LOOT_NAMES := {"medkit": "Medkit", "armor": "Armor", "ammo": "Ammo", "grenade": "Grenade", "wall": "Ice Wall", "helmet": "Helmet"}
const LOOT_COLORS := {
    "medkit": Color(0.2, 0.9, 0.3), "armor": Color(0.3, 0.5, 1.0), "ammo": Color(1.0, 0.9, 0.2), "grenade": Color(0.25, 0.5, 0.25), "wall": Color(0.6, 0.85, 1.0), "helmet": Color(0.9, 0.5, 0.1),
}
