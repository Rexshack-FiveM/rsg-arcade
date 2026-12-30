-- Holding a plushie: using it in the inventory takes it in the hands, using it again puts it away. The item stays in the pockets all the time.
local core, inv = W.core, W.inv
local STATE = 'rsgPlush' -- player state bag: every game near draws the plushie in the hands
local held, last = {}, {} -- [src] = item, [src] = when they took one

local function stop(src)
    if not held[src] then return end
    held[src] = nil
    if GetPlayerName(src) then
        Player(src).state:set(STATE, nil, true)
        TriggerClientEvent('rsg-arcade:client:hold', src, nil)
    end
end

-- From rsg-inventory. It is no net event, so players cannot send it.
AddEventHandler('rsg-arcade:server:hold', function(src, item)
    local name = type(item) == 'table' and item.name
    if not name or not Config.Plushies[name] then return end
    if held[src] == name then return stop(src) end
    local cid, err = W.who(src)
    if not cid then return W.notify(src, err, 'error') end
    local _, ped = W.posOf(src)
    if not ped then return end
    if GetVehiclePedIsIn(ped, false) ~= 0 then return W.notify(src, 'err_vehicle', 'error') end
    local ok, smokes = pcall(function() return GetResourceState('rsg-smoking') == 'started' and exports['rsg-smoking']:IsSmoking(src) end)
    if (GetSelectedPedWeapon(ped) & 0xFFFFFFFF) ~= (joaat('WEAPON_UNARMED') & 0xFFFFFFFF) or ok and smokes then return W.notify(src, 'err_hands', 'error') end
    local now = GetGameTimer()
    if last[src] and now - last[src] < 1500 then return W.notify(src, 'err_wait', 'info') end
    held[src], last[src] = name, now
    Player(src).state:set(STATE, name, true)
    TriggerClientEvent('rsg-arcade:client:hold', src, name)
end)

RegisterNetEvent('rsg-arcade:server:putAway', function() stop(source) end) -- only ever their own

CreateThread(function() -- given away, dropped or put in a stash
    while true do
        Wait(1500)
        local gone = {}
        for src, name in pairs(held) do
            local ok, n = pcall(function() return inv:GetItemCount(src, name) end)
            if ok and (tonumber(n) or 0) < 1 then gone[#gone + 1] = src end
        end
        for _, src in ipairs(gone) do stop(src) end
    end
end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) stop(src) last[src] = nil end)
AddEventHandler('playerDropped', function() held[source], last[source] = nil, nil end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src in pairs(held) do Player(src).state:set(STATE, nil, true) end
end)
