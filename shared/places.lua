-- From the game's own scripts am_mp_arcade.c, am_mp_arc_cab_manager.c and am_mp_arcade_claw_crane.c, except where it says estimate.
-- The six arcades. busy: how many visitors come, compared with the others (my numbers). They all use the same room, each in a world of its own (routing bucket).
Arcades = {
    pixelpetes = { label = "Pixel Pete's", area = 'Paleto Bay', price = 90000, busy = 0.85, door = vector3(-247.69, 6212.92, 30.94), heading = 135.0 },
    wonderama = { label = 'Wonderama', area = 'Grapeseed', price = 100000, busy = 0.9, door = vector3(1695.17, 4785.12, 40.98), heading = 90.0 },
    videogeddon = { label = 'Videogeddon', area = 'La Mesa', price = 115000, busy = 1.0, door = vector3(758.35, -815.93, 25.29), heading = 270.0 },
    warehouse = { label = 'Warehouse Arcade', area = 'Davis', price = 125000, busy = 1.05, door = vector3(-116.38, -1772.14, 28.86), heading = 230.0 },
    insertcoin = { label = 'Insert Coin', area = 'Rockford Hills', price = 140000, busy = 1.15, door = vector3(-1273.22, -304.11, 36.23), heading = 75.0 },
    eightbit = { label = 'Eight-Bit', area = 'West Vinewood', price = 150000, busy = 1.2, door = vector3(-599.52, 279.63, 81.07), heading = 175.0 },
}
-- heading above: where somebody who comes out looks (estimate).
ArcadeOrder = { 'pixelpetes', 'wonderama', 'videogeddon', 'warehouse', 'insertcoin', 'eightbit' } -- the world is Room.bucket + the place in this list

Room = {
    bucket = 50000,
    centre = vector3(2730.05, -380.79, -49.0),
    exit = vector4(2737.89, -374.35, -48.99, 181.33), -- where people come in, and go out again. The height is the floor's, 1 m below a player's own coordinates
    desk = vector4(2723.66, -385.41, -49.97, 271.9),  -- the woman behind the bar, who has the books
    deskModels = { 'ig_wendy', 'a_f_y_hipster_01' },  -- the first one that exists
    floors = 8, murals = 8,                           -- entity_set_floor_option_01 to 08 and entity_set_mural_option_01 to 08
    floor = 1, mural = 5,                             -- what rsg-ipl shows, put back when somebody leaves
}

-- The four machines: where they stand, and where somebody who uses them stands (from the machine: to the side, forward, up).
Machines = {
    claw = { model = 'ch_prop_arcade_claw_01a', at = vector4(2731.353, -371.671, -50.0, 0.0), stand = { vector3(0.0, -0.95, 0.0) } },
    strength = { model = 'sum_prop_arcade_strength_01a', at = vector4(2733.5, -371.671, -49.99, 0.0), stand = { vector3(0.0, -1.0, 0.0) },
        parts = { -- what moves or lights up on it (over: upside down)
            hammer = { model = 'sum_prop_arcade_strength_ham_01a', at = vector3(0.005, -0.2, 0.985), over = true },
            lighton = { model = 'sum_prop_arcade_str_lighton', at = vector3(0.0, 0.0, 0.0) },
            lightoff = { model = 'sum_prop_arcade_str_lightoff', at = vector3(0.0, 0.0, 0.0) },
            bar = { model = 'sum_prop_arcade_str_bar_01a', at = vector3(0.0, 0.0, 0.0) },
        } },
    love = { model = 'ch_prop_arcade_love_01a', at = vector4(2735.393, -371.401, -50.0, 0.0), stand = { vector3(-0.4, -0.9, 0.0), vector3(0.4, -0.9, 0.0) } },
    fortune = { model = 'ch_prop_arcade_fortune_01a', at = vector4(2730.043, -373.551, -50.0, 90.0), stand = { vector3(0.0, -0.9, 0.0) } }, -- a cabinet place of the game; that it is this one is an estimate
}

-- Inside the claw crane, in metres from the machine.
Claw = {
    parts = { -- how far each part follows the claw: the rail moves to the back and to the front, the carriage and the claw also to the sides
        carriage = { model = 'ch_prop_arcade_claw_01a_r2', at = vector3(-0.29, -0.097, 1.723), x = true, y = true },
        rail = { model = 'ch_prop_arcade_claw_01a_r1', at = vector3(0.004, -0.1, 1.785), y = true },
        claw = { model = 'ch_prop_arcade_claw_01a_c_d', at = vector3(-0.29, -0.097, 1.68), x = true, y = true, z = true },
    },
    home = vector3(-0.29, -0.097, 1.68),
    min = vector2(-0.29, -0.097), max = vector2(0.29, 0.54),
    down = 1.27,                    -- how low the claw goes (estimate)
    hang = 0.25,                    -- how far a plushie hangs under the claw (estimate)
    cam = vector3(0.0, -0.862, 1.571), pitch = -18.69, fov = 50.68,
    toys = { vector3(0.02, -0.01, 1.01), vector3(0.24, -0.04, 1.01), vector3(0.29, 0.19, 1.01), vector3(0.06, 0.2, 1.01), vector3(-0.24, 0.25, 1.02),
        vector3(-0.25, 0.55, 1.01), vector3(0.01, 0.55, 1.04), vector3(0.3, 0.55, 1.025), vector3(0.2, 0.37, 1.01), vector3(-0.06, 0.37, 1.01) },
}

-- Where cabinets stand: x, y, z and heading. big: wide places.
Slots = {
    { at = vector4(2728.738, -383.07, -50.0, 180.0) }, { at = vector4(2729.64, -383.07, -50.0, 180.0) }, { at = vector4(2728.738, -384.72, -50.0, 0.0) }, { at = vector4(2729.638, -384.72, -50.0, 0.0) },
    { at = vector4(2733.81, -375.180, -50.0, -90.0) }, { at = vector4(2733.81, -376.083, -50.0, -90.0) }, { at = vector4(2733.81, -376.983, -50.0, -90.0) }, { at = vector4(2733.81, -377.882, -50.0, -90.0) },
    { at = vector4(2723.36, -379.508, -50.0, 0.0) }, { at = vector4(2724.33, -379.508, -50.0, 0.0) }, { at = vector4(2725.291, -379.508, -50.0, 0.0) }, { at = vector4(2726.251, -379.508, -50.0, 0.0) },
    { at = vector4(2727.211, -379.508, -50.0, 0.0) }, { at = vector4(2728.201, -379.508, -50.0, 0.0) }, { at = vector4(2729.147, -379.508, -50.0, 0.0) },
    { at = vector4(2734.327, -385.089, -50.0, -90.0) }, { at = vector4(2733.891, -386.164, -50.0, -135.0) }, { at = vector4(2733.226, -386.83, -50.0, -135.0) }, { at = vector4(2732.556, -387.504, -50.0, -135.0) },
    { at = vector4(2730.043, -375.461, -50.0, 90.0) }, { at = vector4(2730.043, -374.551, -50.0, 90.0) },
    { big = true, at = vector4(2733.93, -382.84, -50.0, -90.0) }, { big = true, at = vector4(2738.177, -385.993, -49.41, -90.0) }, { big = true, at = vector4(2731.607, -391.839, -49.41, 180.0) },
    { big = true, at = vector4(2730.444, -377.6, -50.0, 90.0) },
}

-- What the game puts on the wide cabinets as separate objects, by the model of the cabinet: at (to the side, forward, up), pitch, tint. All from am_mp_arc_cab_manager.c.
-- seat: the animations of somebody who sits there; right is how far to the side the second seat is.
local function pair(left, right, x, y, z, pitch) return { { model = left, at = vector3(-x, y, z), pitch = pitch, tint = 0 }, { model = right, at = vector3(x, y, z), pitch = pitch, tint = 1 } } end
CabinetParts = {
    ch_prop_arcade_race_01a = pair('ch_prop_arcade_race_car_01a', 'ch_prop_arcade_race_car_01b', 0.667, -0.179, 0.266),
    ch_prop_arcade_race_01b = pair('ch_prop_arcade_race_truck_01a', 'ch_prop_arcade_race_truck_01b', 0.667, -0.179, 0.266),
    ch_prop_arcade_race_02a = pair('ch_prop_arcade_race_bike_02a', 'ch_prop_arcade_race_bike_02a', 0.621, -0.064, 0.168),
    ch_prop_arcade_gun_01a = pair('ch_prop_arcade_wpngun_01a', 'ch_prop_arcade_wpngun_01a', 0.498, 0.13, 0.786, -75.0),
}
CabinetParts.ch_prop_arcade_gun_01a[3] = { model = 'ch_prop_arcade_gun_bird_01a', at = vector3(0.0, 0.0, 0.0) }
CabinetParts.ch_prop_arcade_race_01a.seat = { dict = 'anim_heist@arcade@driving@car@%s@', right = 1.34 }
CabinetParts.ch_prop_arcade_race_01b.seat = CabinetParts.ch_prop_arcade_race_01a.seat
CabinetParts.ch_prop_arcade_race_02a.seat = { dict = 'anim_heist@arcade@driving@bike@%s@', right = 1.242 }

-- People who come to play. Each place gets another one.
VisitorModels = { 'a_m_y_hipster_01', 'a_f_y_hipster_02', 'a_m_y_skater_01', 'a_f_y_skater_01', 'a_m_y_stwhi_02', 'a_f_y_hipster_04', 'a_m_y_skater_02', 'a_m_y_beachvesp_01' }

-- A place given from a machine (to the side, forward, up) in the world.
function OffsetFrom(at, o)
    local r = math.rad(at.w)
    local c, s = math.cos(r), math.sin(r)
    return vector3(at.x + o.x * c - o.y * s, at.y + o.x * s + o.y * c, at.z + o.z)
end

-- The doors inside that only the owner opens. The place and the turn of the secret door are the game's own. The office door was found in game with /arcade doors.
-- From the arcade a door (the same kind, at 2721.15, -378.84) goes to the corridor with the toilet; that one is for everybody. The office door is at the other end.
Doors = {
    basement = { model = 'ch_prop_arcade_fortune_door_01a', at = vector3(2727.911, -371.9659, -48.3982), shut = 0.0, open = 90.0, middle = vector3(-0.6, -0.2, 1.1) }, -- middle (estimate): where it is aimed at
    office = {
        at = vector3(2724.82, -373.71, -48.4), reach = 0.7,                                       -- the hinge; a door so close to it is the one
        desk = vector3(2726.5, -376.4, -47.4),                                                    -- the laptop: the lock is here when no door is found
        never = { 'toilet', 'safe', 'fortune' },
        models = { 'ch_prop_ch_corridor_door_flat', 'ch_prop_ch_corridor_door_beam', 'ch_prop_ch_corridor_door_derelict' }, -- names in case the game does not tell them
    },
}
-- Is somebody at pos (a player's own coordinates) behind that door? Whoever is can always get out. The basement is reached through the office; the toilet is beside it (up to x 2725.3, y -375.3).
Behind = {}
function Behind.basement(pos) return pos.z < -51.0 or pos.y > -371.9 and pos.x < 2730.4 and (pos.x > 2724.9 or pos.z < -49.3) end
function Behind.office(pos) return Behind.basement(pos) or pos.z > -47.8 and pos.x > 2724.9 and pos.x < 2729.8 and pos.y > -379.3 and (pos.y > -375.3 or pos.x > 2725.6) end
