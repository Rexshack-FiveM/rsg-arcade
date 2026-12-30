-- The two doors inside that only the owner opens: the manager's office and the secret door to the basement. All arcades use the same room, so rsg-doorlock,
-- which knows one state for each door, does not fit: every player's own game locks them the way the server says for this arcade (C.state.doors).
local fortune, turned, turning    -- the secret door (our own object), its heading, and whether it is moving
local office = {}                 -- [entity] = { id, frozen, since } the office door, which belongs to the room
local known, last = 0, nil        -- how many of them there are, and where the player last stood outside the office

local function isOpen(which) return C.state ~= nil and C.state.doors[which] == true end
local function isOwner() return C.state ~= nil and C.state.role == 'owner' end
local function toggle(which, open)
    local res = C.request('door', which, open)
    if res then C.notify(res.msg, 'success') end
end
local function here() return GetEntityCoords(PlayerPedId()) end
local function addSpot(which, pos)
    local function on(fn) return function() return C.inside and C.state ~= nil and fn() end end
    C.addSpot('in_door_' .. which, { pos = pos, radius = 0.8, dist = Config.Reach + 0.3, options = {
        { name = 'unlock', label = 'target_door_unlock', icon = 'fa-solid fa-lock-open', can = on(function() return isOwner() and not isOpen(which) end), act = function() toggle(which, true) end },
        { name = 'lock', label = 'target_door_lock', icon = 'fa-solid fa-lock', can = on(function() return isOwner() and isOpen(which) end), act = function() toggle(which, false) end },
        { name = 'out', label = 'target_door_out', icon = 'fa-solid fa-door-open', can = on(function() return not isOwner() and not isOpen(which) and Behind[which](here()) end), act = function() toggle(which, true) end },
        { name = 'locked', label = 'target_door_locked', icon = 'fa-solid fa-lock', can = on(function() return not isOwner() and not isOpen(which) and not Behind[which](here()) end), act = function() C.notify('err_locked', 'error') end } } })
end

---------------------------------------------------------------- the secret door
local function turn()
    if turning then return end
    turning = true
    CreateThread(function()
        while fortune and DoesEntityExist(fortune) do
            local want = isOpen('basement') and Doors.basement.open or Doors.basement.shut
            if turned == want then break end
            local step = 100.0 * GetFrameTime() -- degrees
            turned = want > turned and math.min(want, turned + step) or math.max(want, turned - step)
            SetEntityHeading(fortune, turned)
            Wait(0)
        end
        turning = false
    end)
end

---------------------------------------------------------------- the office door
local names = {}
for _, m in ipairs(Doors.office.models) do names[joaat(m)] = m end
local function nameOf(obj)
    local ok, name = pcall(GetEntityArchetypeName, obj)
    return ok and type(name) == 'string' and name ~= '' and name:lower() or names[GetEntityModel(obj)] or ''
end
-- The door at the place of the office door, whatever its model: that depends on the look of the room.
local function isOffice(obj)
    if obj == fortune then return false end
    if #(GetEntityCoords(obj) - Doors.office.at) > Doors.office.reach then return false end
    local name = nameOf(obj)
    if not name:find('door', 1, true) then return false end
    for _, no in ipairs(Doors.office.never) do if name:find(no, 1, true) then return false end end
    return true
end
-- The game wants the ratio first and the state last; a state from before the door was loaded gets lost, so this runs again and again.
local function keep(obj, d)
    local locked = not isOpen('office')
    if not locked then
        if d.frozen then FreezeEntityPosition(obj, false) d.frozen = false end
        if DoorSystemGetDoorState(d.id) ~= 0 then DoorSystemSetDoorState(d.id, 0, false, true) end
        d.since = nil
        return
    end
    if not d.since then
        d.since = GetGameTimer()
        DoorSystemSetHoldOpen(d.id, false)
        DoorSystemSetOpenRatio(d.id, 0.0, false, false)
    end
    if DoorSystemGetDoorState(d.id) ~= 1 then DoorSystemSetDoorState(d.id, 1, false, true) end
    if GetGameTimer() - d.since < 1000 then return end
    if math.abs(DoorSystemGetOpenRatio(d.id)) > 0.02 then
        if d.frozen then FreezeEntityPosition(obj, false) d.frozen = false end
        if GetGameTimer() - d.since > 3000 then d.since = nil end -- once more
    elseif not d.frozen then
        FreezeEntityPosition(obj, true)
        d.frozen = true
    end
end
local function forget(obj, d)
    if d.frozen and DoesEntityExist(obj) then FreezeEntityPosition(obj, false) end
    if IsDoorRegisteredWithSystem(d.id) then
        DoorSystemSetDoorState(d.id, 0, false, true)
        RemoveDoorFromSystem(d.id)
    end
    office[obj] = nil
end
local function search()
    for obj, d in pairs(office) do if not DoesEntityExist(obj) then forget(obj, d) end end -- another floor loads the room again
    for _, obj in ipairs(GetGamePool('CObject')) do
        if not office[obj] and isOffice(obj) then
            local at, model = GetEntityCoords(obj), GetEntityModel(obj)
            local id = joaat(('rsg_arcade_%d_%d'):format(math.floor(at.x * 10), math.floor(at.y * 10)))
            if IsDoorRegisteredWithSystem(id) then RemoveDoorFromSystem(id) end
            AddDoorToSystem(id, model, at.x, at.y, at.z, false, false, false)
            DoorSystemSetAutomaticRate(id, 10.0, false, false)
            office[obj] = { id = id, frozen = false }
        end
    end
    local n, sum = 0, vector3(0.0, 0.0, 0.0)
    for obj in pairs(office) do
        local low, high = GetModelDimensions(GetEntityModel(obj))
        sum, n = sum + GetOffsetFromEntityInWorldCoords(obj, (low.x + high.x) / 2, 0.0, (low.z + high.z) / 2), n + 1
    end
    if n ~= known then
        known = n
        addSpot('office', n > 0 and sum / n or Doors.office.desk)
    end
end
-- Without a door that can be locked (the room may have none that the game can move), whoever walks in is put back where they came from.
local function guard()
    local pos = here()
    if not Behind.office(pos) then last = pos return end
    if known > 0 or isOpen('office') or isOwner() or C.busy then last = nil return end -- came in rightly, so may stay
    if not last or #(pos - last) > 3.0 then return end
    SetEntityCoordsNoOffset(PlayerPedId(), last.x, last.y, last.z, false, false, false)
    C.notify('err_locked', 'error')
    Wait(1000)
end

---------------------------------------------------------------- with the room
function C.buildDoors()
    local b = Doors.basement
    turned = isOpen('basement') and b.open or b.shut
    fortune = C.prop(b.model, b.at, turned)
    if fortune then
        SetEntityInvincible(fortune, true)
        ForceRoomForEntity(fortune, GetInteriorAtCoords(b.at.x, b.at.y - 1.0, b.at.z + 1.0), joaat('Mainw_RM'))
        addSpot('basement', b.at + b.middle)
    end
    known, last = -1, nil
    CreateThread(function()
        local mine, tick = fortune, 0
        while C.inside and fortune == mine do
            if tick % 8 == 0 then search() end -- every 2 seconds
            if tick % 2 == 0 then for obj, d in pairs(office) do if DoesEntityExist(obj) then keep(obj, d) end end end
            if tick > 12 then guard() end -- not before the door had time to load
            tick = tick + 1
            Wait(250)
        end
    end)
end
function C.syncDoors() if fortune then turn() end end
function C.dropDoors()
    for obj, d in pairs(office) do forget(obj, d) end
    if fortune and DoesEntityExist(fortune) then DeleteEntity(fortune) end
    fortune, known, last = nil, 0, nil
end

-- /arcade doors, for staff: what was found, in the F8 console.
RegisterNetEvent('rsg-arcade:client:doors', function()
    if not C.inside then return end
    local pos, n = here(), 0
    print(('[rsg-arcade] you stand at %.2f, %.2f, %.2f | behind the office door: %s | behind the basement door: %s'):format(pos.x, pos.y, pos.z, Behind.office(pos) and 'yes' or 'no', Behind.basement(pos) and 'yes' or 'no'))
    print(('[rsg-arcade] office %s, basement %s | office doors found: %d | secret door: %s'):format(isOpen('office') and 'open' or 'locked', isOpen('basement') and 'open' or 'locked', known, fortune and 'there' or 'MISSING'))
    for _, obj in ipairs(GetGamePool('CObject')) do
        local name, at = nameOf(obj), GetEntityCoords(obj)
        if #(at - pos) < 15.0 and name:find('door', 1, true) then
            n = n + 1
            local d = office[obj]
            print(('[rsg-arcade] %s at %.2f, %.2f, %.2f heading %.1f%s'):format(name, at.x, at.y, at.z, GetEntityHeading(obj), d and (' | OFFICE, game state %s, open %.2f, frozen %s'):format(DoorSystemGetDoorState(d.id), DoorSystemGetOpenRatio(d.id), d.frozen and 'yes' or 'no') or ''))
        end
    end
    print(('[rsg-arcade] %d doors within 15 m'):format(n))
end)
