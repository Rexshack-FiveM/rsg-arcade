-- A plushie in the hands: the player's own pose, and the plushies of everybody near. They exist only on this player's own game.
local H, STATE = Config.Hold, 'rsgPlush'
local holding -- what the player holds
local seen = {} -- [server id] = { name, ped, prop }

local function pose(ped) return IsEntityPlayingAnim(ped, H.dict, H.clip, 3) end

---------------------------------------------------------------- the player
local function allowed(ped)
    return not (IsEntityDead(ped) or IsPedRagdoll(ped) or IsPedSwimming(ped) or IsPedFalling(ped) or IsPedCuffed(ped) or IsPedInAnyVehicle(ped, true) or C.busy
        or LocalPlayer.state.handsup == true or GetSelectedPedWeapon(ped) ~= joaat('WEAPON_UNARMED'))
end
-- In a home of their own (or with a key) the player can put the plushie on show. rsg-housing 1.5.0 does that, with rsg-gizmo.
local function canPlace(name)
    if GetResourceState('rsg-housing') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-housing']:CanPlaceDecor(name) end)
    return ok and yes == true
end
local function hold(name)
    if not C.dict(H.dict) then holding = nil TriggerServerEvent('rsg-arcade:server:putAway') return end
    local again, missing, told = 0, nil, nil
    local home, asked, place = false, 0, false -- place: G was pressed
    while holding == name do
        Wait(0)
        local ped, now = PlayerPedId(), GetGameTimer()
        if not C.moving then
            if not allowed(ped) then break end
            if not IsNuiFocused() then
                if IsControlJustPressed(0, H.key) or IsDisabledControlJustPressed(0, H.key) then break end
                if now >= asked then home, asked = canPlace(name), now + 500 end
                if home and (IsControlJustPressed(0, H.place) or IsDisabledControlJustPressed(0, H.place)) then place = true break end
                if told ~= home then -- at the start, and again when they come home with it
                    told = home
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName(L('help_plush', H.keyName) .. (home and '~n~' .. L('help_plush_place', H.placeName) or ''))
                    EndTextCommandDisplayHelp(0, false, true, 6000)
                end
            end
            if pose(ped) then missing = nil
            elseif now >= again then
                missing = missing or now
                if again == 0 or now - missing > 700 then -- the first time, or something else had the hands (a phone, eating) and may still need them
                    if again ~= 0 and now - missing < 3000 then again = missing + 3000
                    else
                        TaskPlayAnim(ped, H.dict, H.clip, 4.0, -4.0, -1, 49, 0.0, false, false, false) -- upper body, repeating: the player can walk
                        again, missing = now + 700, nil
                    end
                end
            end
        end
    end
    if holding == name then
        holding = nil
        TriggerServerEvent('rsg-arcade:server:putAway')
    end
    if not holding then
        StopAnimTask(PlayerPedId(), H.dict, H.clip, 3.0)
        RemoveAnimDict(H.dict)
        if place then pcall(function() exports['rsg-housing']:PlaceDecor(name) end) end
    end
end
RegisterNetEvent('rsg-arcade:client:hold', function(name)
    holding = name and Config.Plushies[name] and name or nil
    if holding then hold(holding) end
end)

---------------------------------------------------------------- everybody near
local function drop(id)
    local s = seen[id]
    seen[id] = nil
    if s and s.prop and DoesEntityExist(s.prop) then DeleteEntity(s.prop) end
end
local function add(id, name, ped)
    local s = { name = name, ped = ped }
    seen[id] = s
    local model = Config.Plushies[name].model
    local at = GetEntityCoords(ped)
    local prop = C.prop(model, at, 0.0)
    if not prop then return end
    if not DoesEntityExist(ped) then DeleteEntity(prop) return end
    s.prop = prop
    FreezeEntityPosition(prop, false)
    SetEntityCollision(prop, false, false)
    -- The middle of the plushie comes between the hands, wherever its model has its own origin. With this turn the model's up is the bone's x, its front the bone's y.
    local low, high = GetModelDimensions(joaat(model))
    local m = (low + high) / 2
    AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, H.bone), H.pos.x - m.z, H.pos.y + m.y, H.pos.z - m.x, H.rot.x, H.rot.y, H.rot.z, true, true, false, false, 2, true)
end
CreateThread(function()
    while true do
        local me, near = GetEntityCoords(PlayerPedId()), {}
        for _, p in ipairs(GetActivePlayers()) do
            local id, ped = GetPlayerServerId(p), GetPlayerPed(p)
            local name = Player(id).state[STATE]
            if name and Config.Plushies[name] and ped ~= 0 and #(GetEntityCoords(ped) - me) <= H.view then
                near[id] = true
                local s = seen[id]
                if s and (s.name ~= name or s.ped ~= ped or s.prop and not DoesEntityExist(s.prop)) then drop(id) s = nil end
                if not s then add(id, name, ped) s = seen[id] end
                if s.prop then SetEntityVisible(s.prop, IsEntityVisible(ped) and pose(ped), false) end -- not in the air while the hands do something else
            end
        end
        for id in pairs(seen) do if not near[id] then drop(id) end end
        Wait(next(seen) and 100 or 700)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(seen) do drop(id) end
    if holding then StopAnimTask(PlayerPedId(), H.dict, H.clip, 3.0) end
end)
