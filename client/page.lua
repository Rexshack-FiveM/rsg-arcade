-- The page (door, and the woman behind the bar) and the small panel of a machine. The page only asks; the server decides.
local isOpen, opening, arcade = false, false, nil
local GENERIC = { ok = false, err = 'err_generic' }

function C.closePage()
    if not isOpen then return end
    isOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

-- key: the arcade at whose door the player stands, or the one they are in.
function C.openPage(key)
    if isOpen or opening or C.moving or C.busy or IsPauseMenuActive() or IsNuiFocused() or C.dead() then return end
    opening = true
    local data = C.request('page', key)
    opening = false
    if not data or isOpen or IsNuiFocused() then return end
    isOpen, arcade = true, key
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = data })
    CreateThread(function()
        while isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if C.dead() then C.closePage() end
            Wait(0)
        end
    end)
end

-- data: { title, text, bar (0 to 1), mark (0 to 1), value, list = { { n, text, value } }, good } or nil.
function C.hud(data) SendNUIMessage({ action = 'hud', data = data }) end

RegisterNUICallback('close', function(_, cb) C.closePage() cb({ ok = true }) end)
RegisterNUICallback('page', function(_, cb) cb(isOpen and Callback.await('page', arcade) or GENERIC) end)

local ASKS = { buy = { 'price' }, sell = { 'price' }, withdraw = { 'amount' }, cabinet = { 'kind', 'price' }, remove = { 'slot', 'price' }, decor = { 'what', 'n', 'price' }, nearby = {}, hire = { 'target' }, fire = { 'cid' } }
for name, fields in pairs(ASKS) do
    RegisterNUICallback(name, function(data, cb)
        if not isOpen or type(data) ~= 'table' then return cb(GENERIC) end
        local res = Callback.await(name, arcade, data[fields[1] or ''], data[fields[2] or ''], data[fields[3] or '']) or GENERIC
        cb(res)
        if res.ok and res.close then
            C.closePage()
            if res.msg then C.notify(res.msg, 'success', table.unpack(res.args or {})) end
        end
    end)
end
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and isOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
