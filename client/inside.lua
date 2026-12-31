-- The room: cabinets, machines, plushies, visitors, the woman behind the bar and the way out. Everything here exists only on this player's own game;
-- the server says what there is (C.state).
local built, wanted, syncing = false, false, false
local cabs, people, machines, toys = {}, {}, {}, {} -- [slot] = { kind, obj }, [slot] = ped, [what] = obj, [place] = { item, obj }
local host, shownFloor, shownMural

local function fade(out)
    if out then DoScreenFadeOut(400) else DoScreenFadeIn(600) end
    local limit = GetGameTimer() + 1500
    while not (out and IsScreenFadedOut() or not out and IsScreenFadedIn()) and GetGameTimer() < limit do Wait(0) end
end

-- Moves the player and waits until the floor is there, so nobody falls through the map.
local function put(x, y, z, heading, interior)
    local ped = PlayerPedId()
    ClearPedTasksImmediately(ped)
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, heading)
    SetGameplayCamRelativeHeading(0.0)
    local limit = GetGameTimer() + 8000
    while GetGameTimer() < limit do
        local id = interior and GetInteriorAtCoords(x, y, z) or 0
        if (not interior or id ~= 0 and IsInteriorReady(id)) and HasCollisionLoadedAroundEntity(ped) then break end
        RequestCollisionAtCoord(x, y, z)
        Wait(50)
    end
    FreezeEntityPosition(ped, false)
end

---------------------------------------------------------------- things
local function remove(e) if e and DoesEntityExist(e) then DeleteEntity(e) end end
function C.prop(model, at, heading)
    local hash = C.model(model)
    if not hash then return nil end
    local obj = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if obj == 0 then return nil end
    SetEntityHeading(obj, heading)
    FreezeEntityPosition(obj, true)
    return obj
end
local function person(models, at, first)
    local hash
    for i = 0, #models - 1 do hash = hash or C.model(models[(first + i - 1) % #models + 1]) end
    if not hash then return nil end
    local ped = CreatePed(4, hash, at.x, at.y, at.z, at.w, false, false)
    SetModelAsNoLongerNeeded(hash)
    if ped == 0 then return nil end
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    FreezeEntityPosition(ped, true)
    return ped
end
function C.female(ped) return not IsPedMale(ped) end
-- On a car or a motorcycle of a racing cabinet, left or right. The animation starts from the cabinet, so it says where the visitor is.
local function sit(ped, slot, seat)
    local at = Slots[slot].at
    local dict = seat.dict:format(C.female(ped) and 'female' or 'male')
    if not C.dict(dict) or GetAnimDuration(dict, 'idle') <= 0.0 then return false end
    local from = OffsetFrom(at, vector3(slot % 2 == 0 and seat.right or 0.0, 0.0, 0.0))
    local pos = GetAnimInitialOffsetPosition(dict, 'idle', from.x, from.y, from.z, 0.0, 0.0, at.w, 0.0, 2)
    local rot = GetAnimInitialOffsetRotation(dict, 'idle', from.x, from.y, from.z, 0.0, 0.0, at.w, 0.0, 2)
    if #(pos - at.xyz) > 3.0 then return false end
    SetEntityCollision(ped, false, false)
    SetEntityCoordsNoOffset(ped, pos.x, pos.y, pos.z, false, false, false)
    SetEntityHeading(ped, rot.z)
    TaskPlayAnim(ped, dict, 'idle', 8.0, 8.0, -1, 1, 0.0, false, false, false)
    return true
end
local function partsOf(kind, slot)
    local models = Config.Cabinets[kind].models
    local model = models[(slot - 1) % #models + 1]
    return model, CabinetParts[model]
end
local function visitor(slot)
    local s = Slots[slot]
    local at = OffsetFrom(s.at, vector3(0.0, s.big and -1.3 or -0.8, 0.0))
    local ped = person(VisitorModels, vector4(at.x, at.y, at.z, s.at.w), slot)
    if not ped then return nil end
    local _, parts = partsOf(cabs[slot].kind, slot)
    if parts and parts.seat and sit(ped, slot, parts.seat) then return ped end
    local dict = ('anim_heist@arcade@shared@%s@left@'):format(C.female(ped) and 'female' or 'male')
    if not s.big and C.dict(dict) then TaskPlayAnim(ped, dict, slot % 2 == 0 and 'playidle' or 'playidle_v2', 4.0, 4.0, -1, 1, 0.0, false, false, false)
    else TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_HANG_OUT_STREET', 0, true) end
    return ped
end

local function takeAway(c)
    remove(c.obj)
    for _, obj in ipairs(c.parts) do remove(obj) end
end
-- A cabinet with what belongs on it: cars, motorcycles, guns.
local function cabinet(kind, slot)
    local model, parts = partsOf(kind, slot)
    local at = Slots[slot].at
    local c = { kind = kind, obj = C.prop(model, at, at.w), parts = {} }
    for _, p in ipairs(parts or {}) do
        local obj = built and C.prop(p.model, OffsetFrom(at, p.at), at.w)
        if obj then
            c.parts[#c.parts + 1] = obj
            if p.pitch then SetEntityRotation(obj, p.pitch, 0.0, at.w, 2, true) end
            if p.tint then SetObjectTextureVariation(obj, p.tint) end
            SetEntityInvincible(obj, true)
        end
    end
    if built then return c end
    takeAway(c) -- the player left meanwhile
end

-- Where a cabinet is aimed at for a repair: the cabinet itself with everything on it, whatever its size. The wide ones have a platform in front, so their screen is far away.
local function bodyOf(obj, slot)
    local s = Slots[slot]
    local dist = s.big and 4.5 or 3.5
    if not obj then return { pos = s.at.xyz + vector3(0.0, 0.0, 1.0), dist = dist, reach = dist } end
    local low, high = GetModelDimensions(GetEntityModel(obj))
    local mid, size = (low + high) / 2, high - low + vector3(0.3, 0.3, 0.3)
    return { pos = OffsetFrom(s.at, mid), size = size, dist = dist, reach = math.max(size.x, size.y) / 2 + 1.3 }
end

-- The room has one look for everybody on this game, so it is changed when somebody comes in and put back when they leave.
local function decorate(floor, mural)
    local id = GetInteriorAtCoords(Room.centre.x, Room.centre.y, Room.centre.z)
    if id == 0 or shownFloor == floor and shownMural == mural then return end
    for i = 1, Room.floors do
        local set = ('entity_set_floor_option_%02d'):format(i)
        if i == floor then ActivateInteriorEntitySet(id, set) else DeactivateInteriorEntitySet(id, set) end
    end
    for i = 1, Room.murals do
        local set = ('entity_set_mural_option_%02d'):format(i)
        if i == mural then ActivateInteriorEntitySet(id, set) else DeactivateInteriorEntitySet(id, set) end
    end
    RefreshInterior(id)
    shownFloor, shownMural = floor, mural
end

local function repair(slot)
    if C.busy then return end
    C.busy = true
    local res = C.request('repair', slot)
    if res then
        local ped = PlayerPedId()
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_WELDING', 0, true)
        local till, stopped = GetGameTimer() + res.seconds * 1000, false
        while GetGameTimer() < till do
            C.help('help_repair', math.ceil((till - GetGameTimer()) / 1000))
            if C.dead() or not C.inside or IsControlJustPressed(0, 73) then stopped = true break end
            Wait(0)
        end
        ClearPedTasks(ped)
        if not stopped then
            res = C.request('repairDone', slot)
            if res then C.notify(res.msg, 'success', table.unpack(res.args or {})) end
        end
    end
    C.busy = false
end
local function broken(slot)
    for _, c in ipairs(C.state and C.state.cabs or {}) do if c.s == slot then return c.b end end
    return false
end

-- Brings the room in line with what the server said. Loading a model takes time, so a newer message starts it over.
local function sync()
    wanted = true
    if syncing or not built then return end
    syncing = true
    while wanted and built and C.state do
        wanted = false
        local s, want = C.state, {}
        decorate(s.floor, s.mural)
        for _, c in ipairs(s.cabs) do want[c.s] = c.k end
        for slot, c in pairs(cabs) do
            if want[slot] ~= c.kind then
                takeAway(c)
                remove(people[slot])
                cabs[slot], people[slot] = nil, nil
                C.removeSpot('cab_' .. slot)
            end
        end
        for slot, kind in pairs(want) do
            if built and not cabs[slot] then
                cabs[slot] = cabinet(kind, slot)
                if not cabs[slot] then break end
                local spot, ents = bodyOf(cabs[slot].obj, slot), { cabs[slot].obj }
                for _, obj in ipairs(cabs[slot].parts) do ents[#ents + 1] = obj end
                C.addSpot('cab_' .. slot, { pos = spot.pos, radius = 0.7, size = spot.size, heading = Slots[slot].at.w, dist = spot.dist, reach = spot.reach, ents = ents, options = {
                    { name = 'repair', label = 'target_repair', icon = 'fa-solid fa-screwdriver-wrench', can = function() return C.inside and C.state.role ~= nil and broken(slot) end, act = function() repair(slot) end } } })
            end
        end
        for i = 1, #Claw.toys do
            local t, have = s.toys[i] or nil, toys[i]
            if have and (not t or t.item ~= have.item) then remove(have.obj) toys[i] = nil end
            if built and t and not toys[i] then
                toys[i] = { item = t.item, obj = C.prop(Config.Plushies[t.item].model, OffsetFrom(Machines.claw.at, vector3(t.x, t.y, Claw.toys[i].z)), Machines.claw.at.w + (i * 47) % 60 - 30.0) }
            end
        end
        local there = {}
        for _, slot in ipairs(s.crowd) do there[slot] = true end
        for slot, ped in pairs(people) do if not there[slot] or not cabs[slot] then remove(ped) people[slot] = nil end end
        for slot in pairs(there) do if built and cabs[slot] and not people[slot] then people[slot] = visitor(slot) end end
    end
    syncing = false
end
-- For staff (/arcade doors): what stands in the way of a repair.
RegisterNetEvent('rsg-arcade:client:doors', function()
    if not C.inside or not C.state then return end
    print(('[rsg-arcade] repairs: you are %s here, busy: %s, rsg-target: %s'):format(C.state.role or 'nobody', C.busy and 'yes' or 'no', C.useTarget() and 'yes' or 'no'))
    for _, c in ipairs(C.state.cabs) do
        local obj = c.b and cabs[c.s] and cabs[c.s].obj
        if c.b then print(('[rsg-arcade] broken: place %d, %s, %.1f m away, object %s'):format(c.s, c.k, #(GetEntityCoords(PlayerPedId()) - Slots[c.s].at.xyz), obj and DoesEntityExist(obj) and 'there' or 'MISSING')) end
    end
end)
function C.toy(i) return toys[i] and toys[i].obj end
function C.machine(what) return machines[what] end
RegisterNetEvent('rsg-arcade:client:state', function(s)
    if not C.inside then return end
    C.state = s
    C.syncDoors()
    sync()
end)

local function clearRoom()
    for slot, c in pairs(cabs) do takeAway(c) C.removeSpot('cab_' .. slot) end
    for _, ped in pairs(people) do remove(ped) end
    for _, m in pairs(machines) do remove(m) end
    for _, t in pairs(toys) do remove(t.obj) end
    remove(host)
    C.dropDoors()
    C.dropAxe()
    cabs, people, machines, toys, host = {}, {}, {}, {}, nil
end

local function build()
    host = person(Room.deskModels, Room.desk, 1)
    if host then TaskStartScenarioInPlace(host, 'WORLD_HUMAN_STAND_MOBILE', 0, true) end
    for what, m in pairs(Machines) do if built then machines[what] = C.prop(m.model, m.at, m.at.w) end end
    if built then C.buildClaw() end
    if built then C.buildAxe() end
    if built then C.buildDoors() end
    sync()
end
local function here() return C.inside end
local function addSpots()
    C.addSpot('in_desk', { pos = Room.desk.xyz + vector3(0.0, 0.0, 1.0), radius = 0.9, dist = Config.Reach + 0.8, options = {
        { name = 'desk', label = 'target_books', icon = 'fa-solid fa-store', can = here, act = function() C.openPage() end } } })
    C.addSpot('in_exit', { pos = Room.exit.xyz + vector3(0.0, 0.0, 1.0), radius = 1.0, dist = Config.Reach, options = {
        { name = 'exit', label = 'target_exit', icon = 'fa-solid fa-door-open', can = here, act = function() C.request('leave') end } } })
    for what, m in pairs(Machines) do
        C.addSpot('in_' .. what, { pos = m.at.xyz + vector3(0.0, 0.0, 1.2), radius = 0.7, dist = Config.Reach, options = {
            { name = what, label = 'target_' .. what, args = { C.state.prices[what] }, icon = 'fa-solid fa-gamepad', can = here, act = function() C.play(what) end } } })
    end
end
local function loop()
    while C.inside do
        local e = Room.exit
        DrawMarker(1, e.x, e.y, e.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.7, 0.7, 0.2, 96, 165, 250, 110, false, false, 2, false, nil, nil, false)
        if C.state and C.state.role then
            for _, c in ipairs(C.state.cabs) do
                local at = c.b and Slots[c.s].at
                if at then DrawMarker(2, at.x, at.y, at.z + 2.2, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.3, 0.3, 0.3, 251, 146, 60, 190, true, false, 2, false, nil, nil, false) end
            end
        end
        Wait(0)
    end
end

---------------------------------------------------------------- in and out
local function reset()
    C.inside = false
    C.stopPlaying()
    if built then
        built = false
        C.removeSpots('in_')
        C.dropClaw()
        clearRoom()
        decorate(Room.floor, Room.mural)
        shownFloor, shownMural = nil, nil
    end
    C.state = nil
end

RegisterNetEvent('rsg-arcade:client:enter', function(state)
    C.closePage()
    C.moving, C.inside, C.state = true, true, state
    fade(true)
    local e = Room.exit
    put(e.x, e.y, e.z + 1.0, e.w, true)
    if C.inside then
        built = true
        build()
    end
    C.moving = false
    if not C.inside then clearRoom() return fade(false) end -- sent out again meanwhile
    addSpots()
    fade(false)
    C.notify('welcome', 'info', Arcades[state.key].label)
    loop()
end)
RegisterNetEvent('rsg-arcade:client:leave', function()
    C.closePage()
    local out = Arcades[C.state and C.state.key or ArcadeOrder[1]]
    C.moving = true
    fade(true)
    reset()
    put(out.door.x, out.door.y, out.door.z + 1.0, out.heading, false)
    C.moving = false
    fade(false)
end)
RegisterNetEvent('rsg-arcade:client:gone', function() -- somewhere else already
    C.closePage()
    reset()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local out = C.inside and C.state and Arcades[C.state.key]
    reset()
    if not out then return end
    FreezeEntityPosition(PlayerPedId(), false)
    SetEntityCoordsNoOffset(PlayerPedId(), out.door.x, out.door.y, out.door.z + 1.0, false, false, false)
    DoScreenFadeIn(0)
end)
