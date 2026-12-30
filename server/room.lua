-- Going in and out. Every arcade is the same room in a world of its own (routing bucket). The door is open to all.
local core, fail, inside = W.core, W.fail, W.inside

local function grace(src) if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Grace(src, 15) end end
local function restore(src, key) if GetPlayerRoutingBucket(src) == W.bucket(key) then SetPlayerRoutingBucket(src, 0) end end

W.on('enter', function(src, key)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if GetResourceState('rsg-ipl') ~= 'started' then return fail('err_room') end
    if type(key) ~= 'string' or not W.all[key] or inside[src] or not W.atDoor(src, key) then return fail('err_far') end
    core:Save(src) -- the place to come back to after a disconnect is this side of the door
    inside[src] = { key = key, at = GetGameTimer() }
    grace(src)
    SetRoutingBucketPopulationEnabled(W.bucket(key), false)
    SetPlayerRoutingBucket(src, W.bucket(key))
    TriggerClientEvent('rsg-arcade:client:enter', src, W.view(W.all[key], cid))
    return { ok = true, close = true }
end)

function W.leave(src)
    local at = inside[src]
    if not at then return false end
    W.stopPlay(src)
    inside[src] = nil
    grace(src)
    restore(src, at.key)
    TriggerClientEvent('rsg-arcade:client:leave', src)
    return true
end
-- The player is somewhere else already (hospital, prison, logout, moved by staff): only tidy up.
function W.clear(src)
    local at = inside[src]
    if not at then return end
    W.stopPlay(src)
    inside[src] = nil
    if GetPlayerName(src) then
        restore(src, at.key)
        TriggerClientEvent('rsg-arcade:client:gone', src)
    end
end
AddEventHandler('rsg-core:server:respawned', function(src) W.clear(src) end)

W.on('leave', function(src)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if not inside[src] then return fail('err_generic') end
    if not W.near(src, Room.exit, Config.Reach + 2.5) then return fail('err_far') end
    W.leave(src)
    return { ok = true }
end)
if Config.LeaveCommand then
    RegisterCommand(Config.LeaveCommand, function(src)
        if src == 0 or not inside[src] then return end
        local cid, err = W.who(src)
        if not cid then return W.notify(src, err, 'error') end
        W.leave(src)
    end, false)
end

---------------------------------------------------------------- the office and the basement: only the owner opens them
local function free(a) -- nobody stands in the secret door
    for src, at in pairs(inside) do
        local pos = at.key == a.key and W.posOf(src)
        if pos and #(pos.xy - Doors.basement.at.xy) < 1.6 then return false end
    end
    return true
end
-- Whoever is behind a locked door can open it for a moment, so nobody is ever shut in.
local function letOut(a, which)
    local open = a.open -- a new table when the arcade gets another owner
    open[which] = true
    local mark = {}
    open[which .. 'Shuts'] = mark
    W.show(a)
    CreateThread(function()
        Wait(Config.DoorSeconds * 1000)
        for _ = 1, 30 do
            if which ~= 'basement' or free(a) then break end
            Wait(1000)
        end
        if a.open ~= open or open[which .. 'Shuts'] ~= mark then return end -- the owner did something meanwhile
        open[which], open[which .. 'Shuts'] = nil, nil
        W.show(a)
    end)
end
W.on('door', function(src, which, want)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    local at = inside[src]
    local a, pos = at and W.all[at.key], W.posOf(src)
    if not a or not pos or (which ~= 'office' and which ~= 'basement') or type(want) ~= 'boolean' then return fail('err_generic') end
    if not W.near(src, Doors[which].at, which == 'office' and 6.0 or 4.5) then return fail('err_far') end
    if W.role(a, cid) ~= 'owner' then
        if not want or not Behind[which](pos) then return fail('err_locked') end
        if not a.open[which] then letOut(a, which) end
        return { ok = true, msg = 'door_out' }
    end
    a.open[which], a.open[which .. 'Shuts'] = want or nil, nil
    W.show(a)
    W.log(Config.LogDoors, 'door', src, want and 'Door unlocked' or 'Door locked', 'info', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Door', value = which } })
    return { ok = true, msg = want and 'door_open' or 'door_shut' }
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src, at in pairs(inside) do grace(src) restore(src, at.key) end -- the client puts itself outside when its half stops
end)
CreateThread(function()
    while true do
        Wait(3000)
        local now, list = GetGameTimer(), {}
        for src, at in pairs(inside) do
            local pos = W.posOf(src)
            if GetPlayerRoutingBucket(src) ~= W.bucket(at.key) or pos and now - at.at > 20000 and #(pos - Room.centre) > 80.0 then list[#list + 1] = src end
        end
        for _, src in ipairs(list) do W.clear(src) end
    end
end)
