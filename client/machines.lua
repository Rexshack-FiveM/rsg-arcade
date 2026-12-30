-- Playing at a machine: standing at it, the strength test, the love meter and the fortune teller.
local now -- what the player does at a machine, or nil: { what }
local love -- the last message about the love meter

function C.playing() return now ~= nil and C.inside and not C.dead() end
function C.wait(ms)
    local till = GetGameTimer() + ms
    while C.playing() and GetGameTimer() < till do C.lock() Wait(0) end
end
-- The player stands still at the machine. Looking around, push to talk and the pause menu keep working.
function C.lock()
    for _, c in ipairs({ 21, 22, 23, 24, 25, 30, 31, 32, 33, 34, 35, 36, 37, 38, 44, 73, 75, 140, 141, 142, 143, 257, 263, 264 }) do DisableControlAction(0, c, true) end
end
local function sound(what, name, set)
    local at = Machines[what].at
    PlaySoundFromCoord(-1, name, at.x, at.y, at.z + 1.3, set, false, 0, false)
end
-- An animation of the game made for a machine: it starts at the machine itself. Without it the player just stands there.
local function anim(what, dict, clip, loop)
    local ped, at = PlayerPedId(), Machines[what].at
    if not C.dict(dict) or GetAnimDuration(dict, clip) <= 0.0 then return 0 end
    TaskPlayAnimAdvanced(ped, dict, clip, at.x, at.y, at.z, 0.0, 0.0, at.w, 4.0, 4.0, -1, loop and 1 or 2, 0.0, 2, 1)
    return math.floor(GetAnimDuration(dict, clip) * 1000)
end
local function sex() return C.female(PlayerPedId()) and 'female' or 'male' end
local function stand(what, side)
    local m, ped = Machines[what], PlayerPedId()
    local at = OffsetFrom(m.at, m.stand[side or 1])
    TaskGoStraightToCoord(ped, at.x, at.y, at.z + 1.0, 1.0, 2500, (m.at.w % 360) + 0.0, 0.1)
    local till = GetGameTimer() + 2500
    while GetGameTimer() < till and #(GetEntityCoords(ped).xy - at.xy) > 0.25 do C.lock() Wait(0) end
    ClearPedTasks(ped)
    SetEntityHeading(ped, m.at.w)
end

---------------------------------------------------------------- strength test
local function resultClip(score, max)
    local part = score / max
    return part > 0.75 and 'result_perfect' or part > 0.5 and 'result_good' or part > 0.25 and 'result_average' or 'result_bad'
end
local HIT = { result_perfect = 0.233, result_good = 0.225, result_average = 0.178, result_bad = 0.187 } -- when the hammer lands, from the game's script
local SOUND = { result_perfect = 'PerfectResult', result_good = 'GoodResult', result_average = 'AverageResult', result_bad = 'BadResult' }
local function board(list) local out = {} for i, s in ipairs(list) do out[i] = { n = i, text = s.name, value = s.score } end return out end

local function strength(res)
    local dict, set = ('anim_heist@arcade@strength@%s@'):format(sex()), 'sum20_am_Axe_of_Fury_sounds'
    local ped = PlayerPedId()
    local hammer = C.prop('sum_prop_arcade_strength_ham_01a', GetEntityCoords(ped), 0.0)
    if hammer then
        FreezeEntityPosition(hammer, false)
        SetEntityCollision(hammer, false, false)
        AttachEntityToEntity(hammer, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
    end
    local list = board(res.board)
    C.hud({ title = L('machine_strength'), text = L('strength_ready'), list = list })
    anim('strength', dict, 'stage_1_loop', true)
    C.wait(1200)
    -- Hitting the key builds up power, which runs out again by itself.
    local power, stage, till, stopped, drawn = 0.0, 1, GetGameTimer() + res.seconds * 1000, false, 0
    while C.playing() and GetGameTimer() < till do
        C.lock()
        power = math.max(0.0, power - (14.0 + power * 0.12) * GetFrameTime())
        if IsDisabledControlJustPressed(0, 38) or IsDisabledControlJustPressed(0, 22) then
            power = math.min(100.0, power + 4.2)
            sound('strength', 'Button_Mash_Hit', set)
        end
        if IsDisabledControlJustPressed(0, 73) then stopped = true break end
        local s = math.min(4, math.floor(power / 25) + 1)
        if s ~= stage then stage = s anim('strength', dict, ('stage_%d_loop'):format(s), true) end
        if GetGameTimer() - drawn > 60 then
            drawn = GetGameTimer()
            C.hud({ title = L('machine_strength'), text = L('strength_keys'), bar = power / 100, value = L('seconds', math.ceil((till - GetGameTimer()) / 1000)), list = list })
        end
        Wait(0)
    end
    if C.playing() and not stopped then
        local score = math.floor(power / 100 * res.max + 0.5)
        local clip = resultClip(score, res.max)
        local long = anim('strength', dict, clip, false)
        local answer = Callback.await('strengthDone', score)
        C.wait(math.floor(long * HIT[clip]))
        sound('strength', SOUND[clip], set)
        C.hud({ title = L('machine_strength'), text = L(answer and answer.record and 'strength_record' or 'strength_score', score), bar = score / res.max, value = tostring(score), good = answer and answer.record, list = list })
        C.wait(math.max(2500, math.min(5000, math.floor(long * (1 - HIT[clip])))))
    end
    if hammer and DoesEntityExist(hammer) then DeleteEntity(hammer) end
end

---------------------------------------------------------------- love meter
local function loveGame(res)
    local side, set = res.side, 'DLC_H3_LoveMachine_Sounds'
    local dict = ('anim_heist@arcade@love@%s@%s@'):format(sex(), side == 1 and 'left' or 'right')
    anim('love', dict, 'idle', true)
    local name, seconds = res.name, res.seconds
    if res.waiting then
        local till, shown = GetGameTimer() + res.seconds * 1000, -1
        while C.playing() and not love and GetGameTimer() < till + 3000 do
            C.lock()
            local left = math.max(0, math.ceil((till - GetGameTimer()) / 1000))
            if left ~= shown then shown = left C.hud({ title = L('machine_love'), text = L('love_wait'), bar = left / res.seconds, value = L('seconds', left) }) end
            if IsDisabledControlJustPressed(0, 73) then return end
            Wait(0)
        end
        if not C.playing() then return end
        if not love then return C.notify('love_nobody', 'info') end
        if love.over then return C.notify(love.key, 'info', table.unpack(love.args or {})) end
        name, seconds, love = love.name, love.seconds, nil
    end
    anim('love', dict, 'playidle', true)
    -- The hand on the meter swings between 0 and 10. Both stop it, and see the other's answer only in the result.
    local from, till, value, drawn = GetGameTimer(), GetGameTimer() + seconds * 1000, nil, 0
    while C.playing() and not love and GetGameTimer() < till + 4000 do
        C.lock()
        local t = GetGameTimer()
        if not value then
            local swing = (1 - math.cos((t - from) / 1000 * 2.2)) / 2
            if t - drawn > 40 then drawn = t C.hud({ title = L('machine_love'), text = L('love_keys', name), bar = swing, value = tostring(math.floor(swing * 10 + 0.5)) }) end
            if IsDisabledControlJustPressed(0, 38) or IsDisabledControlJustPressed(0, 22) or t >= till then
                value = math.floor(swing * 10 + 0.5)
                C.hud({ title = L('machine_love'), text = L('love_sent'), bar = value / 10, value = tostring(value) })
                Callback.await('loveAnswer', value)
            end
        end
        Wait(0)
    end
    if not C.playing() then return end
    sound('love', 'Calculate_Outcome', set)
    C.wait(1500)
    C.hud({ title = L('machine_love'), text = L(love and love.key or 'love_late', table.unpack(love and love.args or {})) })
    C.wait(5000)
end
RegisterNetEvent('rsg-arcade:client:love', function(m) if now and now.what == 'love' then love = m end end)

---------------------------------------------------------------- fortune teller
local REACT = { 'reaction_surprised', 'reaction_pondering', 'reaction_confused', 'reaction_amused' }
local function fortune(res)
    local set, box = 'dlc_ch_nazar_speaks_sounds', C.machine('fortune')
    local dict = ('anim_heist@arcade@fortune@%s@'):format(sex())
    C.hud({ title = L('machine_fortune'), text = L('fortune_wait') })
    local long = anim('fortune', dict, 'start_game', false)
    local has = box and C.dict(dict)
    if has then PlayEntityAnim(box, 'prop_body_loop', dict, 8.0, true, false, false, 0.0, 0) end
    C.wait(math.max(2500, math.min(4000, long)))
    sound('fortune', 'fortune_bell', set)
    C.hud({ title = L('machine_fortune'), text = L('fortune_' .. res.text) })
    anim('fortune', dict, REACT[res.text % #REACT + 1], false)
    C.wait(7000)
    if has and DoesEntityExist(box) then StopEntityAnim(box, 'prop_body_loop', dict, 0.0) end
end

---------------------------------------------------------------- start and end
local GAMES = { claw = C.playClaw, strength = strength, love = loveGame, fortune = fortune }
function C.stopPlaying() now = nil end
function C.play(what)
    if now or C.busy or not C.inside or C.dead() then return end
    love, C.busy = nil, true
    local res = C.request(what, C.state.prices[what])
    if not res or not C.inside then C.busy = false return end
    local me = { what = what }
    now = me
    stand(what, res.side)
    if C.playing() then
        local ok, err = pcall(GAMES[what], res)
        if not ok then print(('^1[rsg-arcade] %s: %s^0'):format(what, tostring(err))) end
    end
    C.hud(nil)
    if not C.dead() then ClearPedTasks(PlayerPedId()) end
    if C.inside then Callback.await('stop') end
    if now == me then now = nil end
    C.busy = false
end
