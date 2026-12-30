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
