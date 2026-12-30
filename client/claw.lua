-- The claw crane: the player steers, the server says what the claw holds.
local parts = {}                       -- [name] = obj
local M, P = Machines.claw, Claw.parts
local SOUNDS = 'dlc_ch_claw_crane_sounds'
local pos = Claw.home                  -- where the claw is, from the machine

local function sound(name) PlaySoundFromCoord(-1, name, M.at.x, M.at.y, M.at.z + 1.5, SOUNDS, false, 10, false) end
local function show()
    local dx, dy, dz = pos.x - Claw.home.x, pos.y - Claw.home.y, pos.z - Claw.home.z
    for name, p in pairs(P) do
        local obj = parts[name]
        if obj and DoesEntityExist(obj) then
            local at = OffsetFrom(M.at, vector3(p.at.x + (p.x and dx or 0.0), p.at.y + (p.y and dy or 0.0), p.at.z + (p.z and dz or 0.0)))
            SetEntityCoordsNoOffset(obj, at.x, at.y, at.z, false, false, false)
        end
    end
end
function C.buildClaw()
    pos = Claw.home
    for name, p in pairs(P) do
        parts[name] = C.prop(p.model, OffsetFrom(M.at, p.at), M.at.w)
        if parts[name] then SetEntityCollision(parts[name], false, false) end
    end
end
function C.dropClaw()
    for _, obj in pairs(parts) do if DoesEntityExist(obj) then DeleteEntity(obj) end end
    parts = {}
end

-- Moves the claw to a place at a speed (metres a second). toy: something that hangs on it. Returns false when the player is gone.
local function go(target, speed, toy)
    while C.playing() do
        local gap = target - pos
        local far, step = #gap, speed * GetFrameTime()
        pos = far <= step and target or pos + gap / far * step
        show()
        if toy and DoesEntityExist(toy) then
            local at = OffsetFrom(M.at, vector3(pos.x, pos.y, pos.z - Claw.hang))
            SetEntityCoordsNoOffset(toy, at.x, at.y, at.z, false, false, false)
        end
        C.lock()
        if far <= step then return true end
        Wait(0)
    end
    return false
end
local function axis(minus, plus) return (IsDisabledControlPressed(0, plus) and 1 or 0) - (IsDisabledControlPressed(0, minus) and 1 or 0) end

function C.playClaw(res)
    local view = OffsetFrom(M.at, Claw.cam)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, view.x, view.y, view.z)
    SetCamRot(cam, Claw.pitch, 0.0, M.at.w, 2)
    SetCamFov(cam, Claw.fov)
    RenderScriptCams(true, true, 700, true, false)
    CreateThread(function() -- the player stands in front of the camera, so they do not see themselves, as in the game
        while DoesCamExist(cam) and C.playing() do SetEntityLocallyInvisible(PlayerPedId()) Wait(0) end
    end)
    local ready = GetGameTimer() + C.clawAnim('idle_to_game', false)
    sound('start')
    local seconds, till, dropped = res.seconds, GetGameTimer() + res.seconds * 1000, false
    local shown, won = -1, false
    while C.playing() and not dropped do
        C.lock()
        if ready and GetGameTimer() >= ready then ready = nil C.clawAnim('game', true) end
        local step, x, y = Config.Claw.speed * GetFrameTime(), axis(34, 35), axis(33, 32) -- A and D, S and W
        if x ~= 0 or y ~= 0 then
            pos = vector3(math.max(Claw.min.x, math.min(Claw.max.x, pos.x + x * step)), math.max(Claw.min.y, math.min(Claw.max.y, pos.y + y * step)), pos.z)
            show()
        end
        local left = math.max(0, math.ceil((till - GetGameTimer()) / 1000))
        if left ~= shown then
            shown = left
            C.hud({ title = L('machine_claw'), text = L('claw_keys'), bar = left / seconds, value = L('seconds', left) })
        end
        if left <= 0 or IsDisabledControlJustPressed(0, 22) or IsDisabledControlJustPressed(0, 38) then dropped = true end
        if IsDisabledControlJustPressed(0, 73) then break end
        Wait(0)
    end
    if dropped and C.playing() then
        C.clawAnim('press_grab', false)
        local got = Callback.await('clawDrop', pos.x, pos.y)
        if got and got.ok then
            C.hud({ title = L('machine_claw'), text = L('claw_down') })
            sound('descend')
            local over = pos
            go(vector3(pos.x, pos.y, Claw.down), 0.25)
            sound('descend_impact')
            C.wait(500)
            local toy = got.toy and C.toy(got.toy)
            sound('ascend')
            if got.touched and C.toy(got.touched) then -- it comes up a little way and falls back
                local lost = C.toy(got.touched)
                local was = GetEntityCoords(lost)
                go(vector3(over.x, over.y, Claw.down + 0.12), 0.2, lost)
                if DoesEntityExist(lost) then SetEntityCoordsNoOffset(lost, was.x, was.y, was.z, false, false, false) end
            end
            go(over, 0.25, toy)
            go(Claw.home, 0.3, toy)
            if toy and C.playing() then
                won = true
                sound('release_toy')
                go(vector3(Claw.home.x, Claw.home.y, 1.41), 0.3, toy)
                if DoesEntityExist(toy) then SetEntityVisible(toy, false, false) end
                sound(Config.Plushies[got.item].rare and 'rare_win' or 'win')
                go(Claw.home, 0.5)
            else
                sound('lose')
            end
            if C.playing() then
                Callback.await('clawDone')
                if not toy then C.notify('claw_lost', 'info') end
            end
        elseif got then C.notify(got.err, 'error') end
    end
    pos = Claw.home
    show()
    RenderScriptCams(false, true, 700, true, false)
    DestroyCam(cam, false)
    if dropped and C.playing() then C.wait(math.min(3000, C.clawAnim(won and 'win' or 'miss', false))) end
end
