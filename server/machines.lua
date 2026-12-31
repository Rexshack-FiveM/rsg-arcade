-- The four machines. The server takes the money, decides whether the claw holds, what the love meter says and what the fortune teller knows.
-- The strength test is played on the player's own game, so its score is only good for the board: there is no prize.
local core, inv, fail = W.core, W.inv, W.fail
local plays = {}    -- [src] = { key, what, at, ... }; a.use[what] is who plays: one player, or for the love meter { first, second }
local counted = {}  -- [src] = when a play last made an arcade more popular

function W.playPrice(what) return math.floor(Economy.Price('service', Config[({ claw = 'Claw', strength = 'Strength', love = 'Love', fortune = 'Fortune' })[what]].price)) end

---------------------------------------------------------------- the plushies in the crane
local common, chances = {}, Config.Claw.rare
for name, p in pairs(Config.Plushies) do if not p.rare then common[#common + 1] = name end end
table.sort(common)
local function pickToy()
    local roll = math.random()
    for name, chance in pairs(chances) do
        if Config.Plushies[name] then
            if roll < chance then return name end
            roll = roll - chance
        end
    end
    return common[math.random(#common)]
end
-- Fills the empty places whose time has come (all: every place; rare: one of them gets a rare plushie). Returns true when something changed.
function W.fillToys(a, all, rare)
    local now, changed = os.time(), false
    for i, at in ipairs(Claw.toys) do
        local t = a.toys[i]
        if all or not t or not t.item and now >= t.at then
            -- Not always in quite the same place, so that nobody can learn the way by heart.
            a.toys[i] = { item = pickToy(), x = at.x + (math.random() - 0.5) * 0.04, y = at.y + (math.random() - 0.5) * 0.04 }
            changed = true
        end
    end
    if rare then
        local names = {}
        for name, p in pairs(Config.Plushies) do if p.rare then names[#names + 1] = name end end
        if #names > 0 then a.toys[math.random(#Claw.toys)].item = names[math.random(#names)] end
    end
    return changed
end

---------------------------------------------------------------- shared
local function atMachine(src, what)
    local cid, err = W.who(src)
    if not cid then return nil, err end
    local at = W.inside[src]
    if not at then return nil, 'err_generic' end
    local m = Machines[what].at
    if not W.near(src, m, Config.Reach + 2.0) then return nil, 'err_far' end
    return W.all[at.key], cid
end
-- Takes the money. What is left after the tax goes into the owner's safe.
local function charge(src, a, what, shown)
    local price = W.playPrice(what)
    if price ~= shown then return 'err_price' end
    if price > 0 and not core:RemoveMoney(src, Config.PayWith, price, 'service:arcade') then return 'err_money' end
    local tax = price > 0 and Economy.Collect(price, 'sales tax: arcade') or 0
    if a.owner == '' then return end
    a.d.safe = a.d.safe + math.max(0, math.floor(price - tax))
    local now = GetGameTimer()
    if not counted[src] or now - counted[src] >= Config.Popular.playSeconds * 1000 then
        counted[src] = now
        W.addPop(a, Config.Popular.play)
    end
    W.save(a)
end
local function free(a, what, src) return a.use[what] == nil or a.use[what] == src end
local function begin(src, a, what, more)
    local p = { key = a.key, what = what, at = GetGameTimer() }
    for k, v in pairs(more or {}) do p[k] = v end
    a.use[what], plays[src] = src, p
    return p
end
local function done(src)
    local p = plays[src]
    if not p then return end
    plays[src] = nil
    local a = W.all[p.key]
    if a.use[p.what] == src then a.use[p.what] = nil end
    return p, a
end
local function start(src, what)
    local a, cid = atMachine(src, what)
    if not a then return nil, cid end
    if plays[src] then return nil, 'err_wait' end
    if not free(a, what, src) then return nil, 'err_taken' end
    return a, cid
end

---------------------------------------------------------------- the claw crane
-- Gives what the claw brought up. Called when it opened over the hole, or when the player left before that.
local function give(src, p)
    if not p.won then return end
    local item = p.won
    p.won = nil
    if inv:AddItem(src, item, 1) then
        W.notify(src, 'claw_won', 'success', L('item_' .. item))
        if Config.Plushies[item].rare then W.log(Config.LogRare, 'plushie', src, 'Rare plushie won', 'success', { { name = 'Arcade', value = Arcades[p.key].label }, { name = 'Plushie', value = Config.Plushies[item].item.label } }) end
    else
        W.notify(src, 'err_carry', 'error')
    end
end

W.on('claw', function(src, shown)
    local a, cid = start(src, 'claw')
    if not a then return fail(cid) end
    local heavy
    for name, x in pairs(Config.Plushies) do if not heavy or x.item.weight > Config.Plushies[heavy].item.weight then heavy = name end end
    if not inv:CanCarryItem(src, heavy, 1) then return fail('err_carry') end -- said before it costs anything
    local err = charge(src, a, 'claw', shown)
    if err then return fail(err) end
    begin(src, a, 'claw')
    return { ok = true, seconds = Config.Claw.seconds }
end)

-- x, y: where the claw goes down, from the machine.
W.on('clawDrop', function(src, x, y)
    local p = plays[src]
    if not p or p.what ~= 'claw' or p.dropped then return fail('err_generic') end
    if type(x) ~= 'number' or type(y) ~= 'number' or x ~= x or y ~= y then return fail('err_generic') end
    x, y = math.max(Claw.min.x, math.min(Claw.max.x, x)), math.max(Claw.min.y, math.min(Claw.max.y, y))
    local C, a, age = Config.Claw, W.all[p.key], (GetGameTimer() - p.at) / 1000
    local way = math.max(math.abs(x - Claw.home.x), math.abs(y - Claw.home.y)) -- both directions at the same time
    if way / C.speed > age + 1.0 then
        W.flag(src, 'claw faster than the machine', 2)
        x, y = Claw.home.x, Claw.home.y
    end
    p.dropped = GetGameTimer()
    local best, gap
    for i = 1, #Claw.toys do
        local t = a.toys[i]
        if t and t.item then
            local d = math.sqrt((t.x - x) ^ 2 + (t.y - y) ^ 2)
            if not gap or d < gap then best, gap = i, d end
        end
    end
    local luck = gap and (gap <= C.good and C.luck.good or gap <= C.near and C.luck.near) or 0
    if luck <= 0 then return { ok = true } end
    local item = a.toys[best].item
    if Config.Plushies[item].rare then luck = luck * C.rareLuck end
    if math.random() >= luck then return { ok = true, touched = best } end -- lifted a little, and lost
    p.won = item
    a.toys[best] = { at = os.time() + C.refill }
    return { ok = true, toy = best, item = item }
end)

W.on('clawDone', function(src)
    local p = plays[src]
    if not p or p.what ~= 'claw' then return fail('err_generic') end
    if p.won and GetGameTimer() - p.dropped < 2000 then return fail('err_wait') end
    local _, a = done(src)
    give(src, p)
    W.show(a)
    return { ok = true }
end)

---------------------------------------------------------------- the strength test
W.on('strength', function(src, shown)
    local a, cid = start(src, 'strength')
    if not a then return fail(cid) end
    local err = charge(src, a, 'strength', shown)
    if err then return fail(err) end
    begin(src, a, 'strength')
    local board = {}
    for i, s in ipairs(a.d.scores) do board[i] = { name = s.n, score = s.s } end
    return { ok = true, seconds = Config.Strength.seconds, max = Config.Strength.max, board = board }
end)

W.on('strengthDone', function(src, score)
    local p = plays[src]
    if not p or p.what ~= 'strength' then return fail('err_generic') end
    score = W.int(score, 0, Config.Strength.max)
    if not score or GetGameTimer() - p.at < Config.Strength.seconds * 1000 - 500 then done(src) return fail('err_generic') end
    local _, a = done(src)
    local cid, S = core:GetCitizenId(src), a.d.scores
    local old, first = nil, S[1] and S[1].s or 0
    for i, s in ipairs(S) do if s.c == cid then old = i end end
    if score > 0 and (not old or S[old].s < score) then
        if old then table.remove(S, old) end
        local at = 1
        while S[at] and S[at].s >= score do at = at + 1 end
        table.insert(S, at, { c = cid, n = W.nameOf(src), s = score })
        while #S > Config.Strength.top do table.remove(S) end
        W.save(a)
    end
    if score > first then
        for id, at in pairs(W.inside) do if at.key == a.key and id ~= src then W.notify(id, 'record_other', 'info', W.nameOf(src), score) end end
        W.log(Config.LogRecords, 'record', src, 'New best score at the strength test', 'info', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Score', value = tostring(score) } })
    end
    -- The machine is on every player's own game, so the others in this arcade are told what it has to show.
    for id, at in pairs(W.inside) do if at.key == a.key and id ~= src then TriggerClientEvent('rsg-arcade:client:axe', id, score, first) end end
    return { ok = true, record = score > first, before = first }
end)

---------------------------------------------------------------- the love meter
-- The first player pays when the second one joins. Both then stop their own hand between 0 and 10.
local OUTCOMES = 10
local function loveEnd(a, first, second, key, ...)
    a.use.love, plays[first] = nil, nil
    if second then plays[second] = nil end
    for _, id in ipairs({ first, second }) do TriggerClientEvent('rsg-arcade:client:love', id, { over = true, key = key, args = { ... } }) end
end
local function loveResult(first, p)
    local a, b = p.values[1], p.values[2]
    local at = W.all[p.key]
    if not a or not b then return loveEnd(at, first, p.partner, 'love_late') end
    if math.abs(a - b) >= 5 then return loveEnd(at, first, p.partner, 'love_uneven') end
    loveEnd(at, first, p.partner, 'love_' .. math.min(OUTCOMES, (a + b) // 2 + 1)) -- the average, 0 to 10
end

W.on('love', function(src, shown)
    local a, cid = atMachine(src, 'love')
    if not a then return fail(cid) end
    if plays[src] then return fail('err_wait') end
    local first = a.use.love
    if not first then
        if W.playPrice('love') ~= shown then return fail('err_price') end
        if (core:GetMoney(src, Config.PayWith) or 0) < shown then return fail('err_money') end
        local p = begin(src, a, 'love', { values = {} })
        SetTimeout(Config.Love.wait * 1000, function()
            if plays[src] == p and not p.partner then loveEnd(a, src, nil, 'love_nobody') end
        end)
        for id, at in pairs(W.inside) do if at.key == a.key and id ~= src then W.notify(id, 'love_wanted', 'info', W.nameOf(src)) end end
        return { ok = true, waiting = true, seconds = Config.Love.wait, side = 1 }
    end
    local p = plays[first]
    if not p or p.partner then return fail('err_taken') end
    if not W.who(first) or not W.near(first, Machines.love.at, Config.Reach + 2.5) then
        loveEnd(a, first, nil, 'love_nobody')
        return fail('err_taken')
    end
    if charge(first, a, 'love', W.playPrice('love')) then
        loveEnd(a, first, nil, 'err_money')
        return fail('love_nobody')
    end
    p.partner = src
    plays[src] = { key = a.key, what = 'love', at = GetGameTimer(), first = first }
    TriggerClientEvent('rsg-arcade:client:love', first, { go = true, name = W.nameOf(src), seconds = Config.Love.seconds })
    SetTimeout((Config.Love.seconds + 3) * 1000, function() if plays[first] == p then loveResult(first, p) end end)
    return { ok = true, side = 2, name = W.nameOf(first), seconds = Config.Love.seconds }
end)

W.on('loveAnswer', function(src, value)
    local mine = plays[src]
    if not mine or mine.what ~= 'love' then return fail('err_generic') end
    local first = mine.first or src
    local p = plays[first]
    value = W.int(value, 0, 10)
    if not p or not p.partner or not value then return fail('err_generic') end
    local side = first == src and 1 or 2
    if p.values[side] then return fail('err_generic') end
    p.values[side] = value
    if p.values[1] and p.values[2] then loveResult(first, p) end
    return { ok = true }
end)

---------------------------------------------------------------- the fortune teller
local last = {}
W.on('fortune', function(src, shown)
    local a, cid = start(src, 'fortune')
    if not a then return fail(cid) end
    local err = charge(src, a, 'fortune', shown)
    if err then return fail(err) end
    local p, n = begin(src, a, 'fortune'), nil
    repeat n = math.random(Config.Fortune.texts) until n ~= last[src] or Config.Fortune.texts < 2
    last[src] = n
    SetTimeout(9000, function() if plays[src] == p then done(src) end end)
    return { ok = true, text = n }
end)

---------------------------------------------------------------- stopping early
W.on('stop', function(src) W.stopPlay(src) return { ok = true } end)
-- Whatever a player does at a machine ends: they walked away, left or are gone. The money stays in the machine.
function W.stopPlay(src)
    local p = plays[src]
    if not p then return end
    if p.what == 'love' then
        local first = p.first or src
        local f = plays[first]
        if f and f.what == 'love' then return loveEnd(W.all[p.key], first, f.partner, 'love_nobody') end
    end
    local _, a = done(src)
    if p.what == 'claw' and p.dropped then
        if GetPlayerName(src) then give(src, p) end
        W.show(a)
    end
end
-- A game that lost its player (a crash of the client script, for example) must not keep the machine busy.
CreateThread(function()
    while true do
        Wait(5000)
        local now, list = GetGameTimer(), {}
        for src, p in pairs(plays) do
            local limit = p.what == 'claw' and Config.Claw.seconds + 25 or p.what == 'strength' and Config.Strength.seconds + 20 or nil
            if limit and now - p.at > limit * 1000 then list[#list + 1] = src end
        end
        for _, src in ipairs(list) do W.stopPlay(src) end
    end
end)
local function forget(src) counted[src], last[src] = nil, nil end
AddEventHandler('playerDropped', function() forget(source) end)
AddEventHandler('rsg-core:server:playerUnloaded', forget)
