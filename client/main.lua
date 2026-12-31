-- The doors and the map, and what the other client files share (table C). The server decides everything that matters.
C = {
    mine = nil,              -- [key] = { owned, role }; nil before the character is there
    state = nil,             -- the arcade the player is in, as the server describes it (W.view)
    inside = false, moving = false, busy = false,
}
local spots, zones = {}, {}

function C.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'star' }) end
function C.help(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
-- Asks the server and shows what went wrong. Returns the answer, or nil.
function C.request(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    C.notify(res and res.err or 'err_generic', 'error', table.unpack(res and res.args or {}))
end
function C.dead() return IsEntityDead(PlayerPedId()) end

local function load(request, loaded, name)
    local limit = GetGameTimer() + 6000
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
function C.model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash) and hash or nil
end
function C.dict(name) return DoesAnimDictExist(name) and load(RequestAnimDict, HasAnimDictLoaded, name) end

---------------------------------------------------------------- spots: rsg-target, or a marker and the E key
-- ents (a list, the main one first): the options are on these objects themselves, wherever they are aimed at; the zone then only helps when the game does not say what was hit.
-- A spot: pos, radius (or size and heading for a box), dist, reach (for the E key, from pos; dist when missing), and options = { { name, label, args, icon, can, act }, ... }. can has to be quick: rsg-target asks it often.
function C.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function free() return not C.busy and not C.moving end
local function text(o) return L(o.label, table.unpack(o.args or {})) end
local function addZone(name)
    local s = spots[name]
    if not s or zones[name] or not C.useTarget() then return end
    local own = {}
    for _, ent in ipairs(s.ents or {}) do own[ent] = true end
    local function list(mark, can)
        local options = {}
        for i, o in ipairs(s.options) do
            options[i] = { name = 'arc_' .. name .. '_' .. o.name, label = text(o), icon = o.icon, distance = s.dist, indicator = mark, canInteract = function(ent) return can(ent) and free() and o.can() == true end,
                onSelect = function() CreateThread(o.act) end }
        end
        return options
    end
    for i, ent in ipairs(s.ents or {}) do exports['rsg-target']:addLocalEntity(ent, list(i == 1, function() return true end)) end
    local options = list(not next(own), function(ent) return not own[ent or 0] end)
    if s.size then
        zones[name] = exports['rsg-target']:addBoxZone({ coords = s.pos, size = s.size, rotation = s.heading, name = 'rsg-arcade:' .. name, options = options })
        return
    end
    zones[name] = exports['rsg-target']:addSphereZone({ coords = s.pos, radius = s.radius, name = 'rsg-arcade:' .. name, options = options })
end
local function removeZone(name)
    if zones[name] and GetResourceState('rsg-target') == 'started' then
        exports['rsg-target']:removeZone(zones[name])
        local names = {}
        for i, o in ipairs(spots[name].options) do names[i] = 'arc_' .. name .. '_' .. o.name end
        for _, ent in ipairs(spots[name].ents or {}) do exports['rsg-target']:removeLocalEntity(ent, names) end
    end
    zones[name] = nil
end
function C.addSpot(name, spot) removeZone(name) spots[name] = spot addZone(name) end
function C.removeSpot(name) removeZone(name) spots[name] = nil end
function C.removeSpots(prefix)
    local list = {}
    for name in pairs(spots) do if name:sub(1, #prefix) == prefix then list[#list + 1] = name end end
    for _, name in ipairs(list) do C.removeSpot(name) end
end

AddEventHandler('onClientResourceStart', function(res)
    if res ~= 'rsg-target' then return end
    zones = {}
    for name in pairs(spots) do addZone(name) end
end)

CreateThread(function()
    while true do
        local wait = 700
        if not C.useTarget() and free() and not IsNuiFocused() and not C.dead() and not IsPedInAnyVehicle(PlayerPedId(), false) then
            local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, nil
            for _, s in pairs(spots) do
                local d = #(pos - s.pos)
                if d < (s.reach or s.dist) and (not gap or d < gap) then
                    for _, o in ipairs(s.options) do if o.can() then best, gap = o, d break end end
                end
            end
            if best then
                wait = 0
                C.help('prompt', text(best))
                if IsControlJustPressed(0, 38) then CreateThread(best.act) Wait(500) end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the map and the doors
local blips = {}
local function drop()
    for _, b in pairs(blips) do if DoesBlipExist(b) then RemoveBlip(b) end end
    blips = {}
end
-- The name on the map of a business with an owner.
local function named(label, owner)
    return Config.BlipOwner and owner and Config.BlipOwner:format(label, (owner:gsub('~', ''))) or label
end
RegisterNetEvent('rsg-arcade:client:mine', function(mine)
    C.mine = next(mine) and mine or nil
    drop()
    if not C.mine or not Config.Blip then return end
    for _, key in ipairs(ArcadeOrder) do
        local at, look, m, label = Arcades[key].door, Config.Blip, C.mine[key] or {}, Arcades[key].label
        local b = AddBlipForCoord(at.x, at.y, at.z)
        SetBlipSprite(b, look.sprite)
        SetBlipColour(b, look.colour)
        SetBlipScale(b, look.scale)
        SetBlipAsShortRange(b, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(m.owned and named(label, m.owner) or L('blip_sale', label))
        EndTextCommandSetBlipName(b)
        blips[key] = b
    end
end)

CreateThread(function()
    TriggerServerEvent('rsg-arcade:server:hello')
    for _, key in ipairs(ArcadeOrder) do
        local a = Arcades[key]
        local function outside() return C.mine ~= nil and not C.inside end
        C.addSpot('door_' .. key, { pos = a.door + vector3(0.0, 0.0, 1.0), radius = 1.6, dist = Config.DoorDistance + 0.5, options = {
            { name = 'enter', label = 'target_enter', args = { a.label }, icon = 'fa-solid fa-door-open', can = outside, act = function() C.request('enter', key) end },
            { name = 'desk', label = 'target_desk', args = { a.label }, icon = 'fa-solid fa-store', can = function() return outside() and (C.mine[key].role ~= nil or not C.mine[key].owned) end, act = function() C.openPage(key) end } } })
    end
end)

-- A ring on the ground at the door that is near.
CreateThread(function()
    while true do
        local wait = 1000
        if not C.inside then
            local pos = GetEntityCoords(PlayerPedId())
            for _, key in ipairs(ArcadeOrder) do
                local d = Arcades[key].door
                if #(pos - d) < 15.0 then
                    wait = 0
                    DrawMarker(1, d.x, d.y, d.z - 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9, 0.9, 0.3, 96, 165, 250, 110, false, false, 2, false, nil, nil, false)
                end
            end
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    drop()
    for name in pairs(zones) do removeZone(name) end
end)
