-- The Axe of Fury reacting to the hammer: the red bar that climbs to the score, the screen with the score and the best score, the lights, and the hammer
-- resting on it. The game keeps these as separate objects and draws the bar and the screen itself. Models, times and heights are those of its script.
local SHOW = 'arc_strenght_01a' -- the names of the two drawable parts, spelled like this in the game
local BAR = 'arc_strenght_02a'
local PICTURES, SCREEN = 'ArcadeUI_Axe_of_Fury', 'STRENGTH_TEST_SCORE'
local SOUNDS = 'sum20_am_Axe_of_Fury_sounds'
-- For each result: when the hammer lands and when it is back on the machine (parts of the animation), and the seconds the bar takes to climb and to drop.
C.axe = {
    result_perfect = { hit = 0.233, back = 0.683, climb = 0.5 }, result_good = { hit = 0.225, back = 0.701, climb = 0.7 },
    result_average = { hit = 0.178, back = 0.775, climb = 0.9 }, result_bad = { hit = 0.187, back = 0.681, climb = 1.1 },
}
local parts = {}          -- lighton, lightoff, bar, hammer
local movie, bar, show    -- the screen's scaleform and the two render targets
local shot, flash, best   -- the last hit { score, at, climb, hold, top }, the flashing for a best score { at, score, step }, and the best score shown

function C.axeResult(score)
    local part = score / Config.Strength.max
    return part > 0.75 and 'result_perfect' or part > 0.5 and 'result_good' or part > 0.25 and 'result_average' or 'result_bad'
end

local function tell(name, ...)
    BeginScaleformMovieMethod(movie, name)
    for i, v in ipairs({ ... }) do
        if i == 1 then ScaleformMovieMethodAddParamInt(v) else ScaleformMovieMethodAddParamFloat(v) end
    end
    EndScaleformMovieMethod()
end
local function lights(on)
    if parts.lighton then SetEntityVisible(parts.lighton, on, false) end
    if parts.lightoff then SetEntityVisible(parts.lightoff, not on, false) end
end
function C.axeHammer(resting) if parts.hammer then SetEntityVisible(parts.hammer, resting, false) end end

local function target(name, model)
    local hash = joaat(model)
    if not IsNamedRendertargetRegistered(name) then RegisterNamedRendertarget(name, false) end
    if not IsNamedRendertargetLinked(hash) then LinkNamedRendertarget(hash) end
    return GetNamedRendertargetRenderId(name)
end

-- The middle of the red area on the bar: 1.5 is out of sight below, a smaller number is higher up.
local function height(now)
    if not shot then return 1.5 end
    local t = (now - shot.at) / 1000
    local part = t < shot.climb and t / shot.climb or t < shot.climb + shot.hold and 1.0 or 1.0 - (t - shot.climb - shot.hold) / shot.climb
    if part <= 0.0 and t > shot.climb then shot = nil return 1.5 end
    return 1.5 - (1.5 - shot.top) * part
end
-- A best score makes the lights and the screen flash. Returns whether the score is on the screen now.
local function blink(now)
    if not flash then return true end
    if now < flash.at then return true end
    local step = (now - flash.at) // 500
    if step ~= flash.step then
        flash.step = step
        if step == 1 then best = flash.score tell('SET_INSTANT_HIGH_SCORE', best) end
        lights(step <= 6 and step % 2 == 0)
        if step > 6 then flash = nil return true end
    end
    return step % 2 == 0
end
local function draw(now)
    SetTextRenderId(bar)
    SetScriptGfxDrawOrder(4)
    SetScriptGfxDrawBehindPausemenu(true)
    DrawRect(0.5, height(now), 1.0, 1.0, 255, 0, 0, 255)
    local on = blink(now)
    SetTextRenderId(show)
    SetScriptGfxDrawOrder(4)
    SetScriptGfxDrawBehindPausemenu(true)
    DrawInteractiveSprite(PICTURES, 'SCORE_DISPLAY_AXE_OF_FURY', 0.5, 0.5, 1.0, 1.0, 0.0, 255, 255, 255, 255)
    if on then DrawScaleformMovie(movie, 0.4, 0.375, 0.525, 0.575, 255, 255, 255, 255, 0) end
    SetTextRenderId(GetDefaultScriptRendertargetRenderId())
end
local function release()
    if movie then SetScaleformMovieAsNoLongerNeeded(movie) movie = nil end
    for _, name in ipairs({ BAR, SHOW }) do if IsNamedRendertargetRegistered(name) then ReleaseNamedRendertarget(name) end end
    SetStreamedTextureDictAsNoLongerNeeded(PICTURES)
    bar, show, shot, flash, best = nil, nil, nil, nil, nil
end

local round = 0
function C.buildAxe()
    local m = Machines.strength
    for name, p in pairs(m.parts) do
        parts[name] = C.prop(p.model, OffsetFrom(m.at, p.at), m.at.w)
        if parts[name] then
            SetEntityCollision(parts[name], false, false)
            if p.over then SetEntityRotation(parts[name], 0.0, 180.0, m.at.w, 2, true) end
        end
    end
    lights(false)
    round = round + 1
    local mine = round
    CreateThread(function()
        local handle, limit = RequestScaleformMovie(SCREEN), GetGameTimer() + 8000
        RequestStreamedTextureDict(PICTURES, false)
        while mine == round and not (HasScaleformMovieLoaded(handle) and HasStreamedTextureDictLoaded(PICTURES)) and GetGameTimer() < limit do Wait(50) end
        if mine ~= round then SetScaleformMovieAsNoLongerNeeded(handle) return end
        if not HasScaleformMovieLoaded(handle) then print('^3[rsg-arcade] the screen of the Axe of Fury did not load^0') return end
        movie, bar, show = handle, target(BAR, m.parts.bar.model), target(SHOW, m.model)
        tell('SET_INSTANT_SCORE', 0)
        while mine == round do
            local now = GetGameTimer()
            if not flash and C.state and best ~= C.state.best then best = C.state.best tell('SET_INSTANT_HIGH_SCORE', best or 0) end
            if #(GetEntityCoords(PlayerPedId()) - m.at.xyz) < 25.0 then draw(now) Wait(0) else Wait(300) end
        end
    end)
end
function C.dropAxe()
    round = round + 1
    for _, obj in pairs(parts) do if DoesEntityExist(obj) then DeleteEntity(obj) end end
    parts = {}
    release()
end

-- The hammer lands: everything on the machine happens from here, for the player and for whoever is in the same arcade.
function C.axeHit(score, before)
    local m, r = Machines.strength, C.axe[C.axeResult(score)]
    local now, max = GetGameTimer(), Config.Strength.max
    local great = score > before or score == max
    local part = score / max
    for _, name in ipairs({ ('Hit_%02d'):format(math.max(0, math.min(2, math.ceil(part * 3) - 1))), ('Result_%02d'):format(math.floor(part * 5)) }) do
        PlaySoundFromCoord(-1, name, m.at.x, m.at.y, m.at.z + 1.3, SOUNDS, false, 0, false)
    end
    if score > before and C.state then C.state.best = score end
    if not movie then return end
    local hold = great and 3.35 or 2.0
    shot = score > 0 and { at = now, climb = r.climb, hold = hold, top = 1.4101 - 0.8192 * part - (score == max and 0.0909 or 0.0) } or nil
    tell('SET_SCORE', score, r.climb, hold, r.climb)
    if great and score > 0 then flash = { at = now + 1100, score = math.max(score, before) } end
end
-- Somebody else in this arcade swings the hammer. The message comes when the swing begins.
RegisterNetEvent('rsg-arcade:client:axe', function(score, before)
    if not C.inside then return end
    local clip, dict = C.axeResult(score), 'anim_heist@arcade@strength@male@'
    local long = C.dict(dict) and GetAnimDuration(dict, clip) or 0.0
    Wait(math.floor(long * C.axe[clip].hit * 1000))
    if C.inside then C.axeHit(score, before) end
end)
