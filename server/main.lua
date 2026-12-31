-- The state of the arcades, and what the other server files share (table W). They are kept in memory; every change is saved at once.
W = {
    core = exports['rsg-core'], inv = exports['rsg-inventory'],
    ready = false,
    all = {},      -- [key] = { key, owner, ownerName, price, team = { [citizenid] = name }, d (saved as JSON, see fresh()), crowd = { slot, ... }, toys = { [place] = { item, x, y } or { at } }, use = {} }
    srcOf = {},    -- [citizenid] = src; cleared on logout because server IDs are reused
    inside = {},   -- [src] = { key, at }
}
local core, inv, RES = W.core, W.inv, GetCurrentResourceName()
local busy, blocked, indexOf = {}, {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
for i, key in ipairs(ArcadeOrder) do indexOf[key] = i end
function W.bucket(key) return Room.bucket + indexOf[key] end

-- safe, pop: popularity 0 to 100. cabs: { s = place in Slots, k = kind, p = price paid, b = broken }. scores: { c = citizen id, n = name, s = score }, best first.
-- Not saved: open = { office = true, basement = true } while those doors are unlocked. After a restart, and for a new owner, they are locked.
local function fresh()
    local d = { safe = 0, pop = Config.Popular.start + 0.0, floor = Room.floor, mural = Room.mural, cabs = {}, scores = {} }
    for _, kind in ipairs(Config.StartCabinets) do
        local slot = Config.Cabinets[kind] and W.freeSlot(d, kind)
        if slot then d.cabs[#d.cabs + 1] = { s = slot, k = kind, p = 0, b = false } end
    end
    return d
end
W.fresh = fresh
-- The first empty place for a kind of cabinet, or nil. Yes: the start cabinets of a room are placed with it too.
function W.freeSlot(d, kind)
    local taken, big = {}, Config.Cabinets[kind].big == true
    for _, c in ipairs(d.cabs) do taken[c.s] = true end
    for i, s in ipairs(Slots) do if not taken[i] and (s.big == true) == big then return i end end
end

function W.fail(err, ...) return { ok = false, err = err, args = select('#', ...) > 0 and { ... } or nil } end
local fail = W.fail
function W.notify(src, key, kind, ...)
    if src then core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'star' }) end
end
function W.log(on, event, src, title, level, fields)
    if on then core:Log('arcade', event, { src = src, title = title, level = level or 'info', fields = fields }) end
end
function W.flag(src, what, weight)
    if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Flag(src, 'arcade', what, weight or 3) end
end
function W.guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-arcade] %s^0'):format(tostring(err))) end
    return ok
end
function W.int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
function W.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    return (('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end
function W.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
function W.near(src, at, dist)
    local pos = W.posOf(src)
    return pos ~= nil and #(vector2(pos.x, pos.y) - vector2(at.x, at.y)) <= dist and math.abs(pos.z - at.z) < 4.0
end
-- On foot in the normal world, at the door of an arcade.
function W.atDoor(src, key, more)
    local _, ped = W.posOf(src)
    return ped ~= nil and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0 and W.near(src, Arcades[key].door, Config.DoorDistance + 2.5 + (more or 0.0))
end
function W.blocked(src)
    local j = core:GetJob(src)
    return j ~= nil and blocked[j.name] == true
end
function W.cuffed(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, held = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and held == true
end
-- The player's citizen id when they can do something now, or nil and an error key.
function W.who(src)
    if not W.ready then return nil, 'err_generic' end
    local cid = core:GetCitizenId(src)
    if not cid then return nil, 'err_generic' end
    if core:IsDead(src) ~= false then return nil, 'err_dead' end
    if W.cuffed(src) then return nil, 'err_cuffed' end
    return cid
end
-- 'owner', 'team' or nil.
function W.role(a, cid)
    if not cid or a.owner == '' then return nil end
    return a.owner == cid and 'owner' or a.team[cid] and 'team' or nil
end
function W.tell(a, key, kind, ...)
    W.notify(W.srcOf[a.owner], key, kind, ...)
    for cid in pairs(a.team) do W.notify(W.srcOf[cid], key, kind, ...) end
end

-- One request at a time for each player: some of them wait for the database.
function W.on(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_wait') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if ok then return res end
        print(('^1[rsg-arcade] %s failed: %s^0'):format(name, tostring(res)))
        return fail('err_generic')
    end)
end

---------------------------------------------------------------- database
function W.save(a) MySQL.update('UPDATE rsg_arcade SET data = ? WHERE id = ?', { json.encode(a.d), a.key }) end
function W.note(a, name, kind, amount)
    MySQL.insert('INSERT INTO rsg_arcade_log (arcade, name, kind, amount, created) VALUES (?, ?, ?, ?, ?)', { a.key, name or '', kind, amount or 0, os.time() })
end
-- What was saved, without anything this version does not know.
local function clean(data)
    if type(data) ~= 'table' then return fresh() end
    local out, taken = { safe = math.tointeger(data.safe) or 0, pop = tonumber(data.pop) or Config.Popular.start, floor = W.int(data.floor, 1, Room.floors) or Room.floor, mural = W.int(data.mural, 1, Room.murals) or Room.mural, cabs = {}, scores = {} }, {}
    for _, c in ipairs(type(data.cabs) == 'table' and data.cabs or {}) do
        local kind, slot = Config.Cabinets[c.k], Slots[c.s]
        if kind and slot and not taken[c.s] and (slot.big == true) == (kind.big == true) then
            taken[c.s] = true
            out.cabs[#out.cabs + 1] = { s = c.s, k = c.k, p = math.tointeger(c.p) or 0, b = c.b == true }
        end
    end
    for _, s in ipairs(type(data.scores) == 'table' and data.scores or {}) do
        if type(s.c) == 'string' and type(s.n) == 'string' and math.tointeger(s.s) and #out.scores < Config.Strength.top then out.scores[#out.scores + 1] = { c = s.c, n = s.n, s = s.s } end
    end
    return out
end

---------------------------------------------------------------- what everybody in the room sees
function W.view(a, cid)
    local cabs, toys = {}, {}
    for i, c in ipairs(a.d.cabs) do cabs[i] = { s = c.s, k = c.k, b = c.b } end
    for i = 1, #Claw.toys do
        local t = a.toys[i]
        toys[i] = t and t.item and { item = t.item, x = t.x, y = t.y } or false
    end
    return { key = a.key, role = W.role(a, cid), best = a.d.scores[1] and a.d.scores[1].s or 0, cabs = cabs, toys = toys, crowd = a.crowd, floor = a.d.floor, mural = a.d.mural,
        doors = { office = a.open.office == true, basement = a.open.basement == true },
        prices = { claw = W.playPrice('claw'), strength = W.playPrice('strength'), love = W.playPrice('love'), fortune = W.playPrice('fortune') } }
end
function W.show(a)
    for src, at in pairs(W.inside) do
        if at.key == a.key then TriggerClientEvent('rsg-arcade:client:state', src, W.view(a, core:GetCitizenId(src))) end
    end
end

---------------------------------------------------------------- visitors
function W.addPop(a, n) a.d.pop = math.max(Config.Popular.min + 0.0, math.min(100.0, a.d.pop + n)) end
-- Dollars the visitors bring each time.
function W.earns(a)
    local sum = 0
    for _, c in ipairs(a.d.cabs) do if not c.b then sum = sum + Config.Cabinets[c.k].earn end end
    local part = Config.Trade.low + (1 - Config.Trade.low) * a.d.pop / 100
    return Economy.Price('fare', sum * part * Arcades[a.key].busy, 'cost')
end
-- Who stands at which cabinet. Broken ones stay empty.
local function crowd(a)
    local free, want = {}, Config.Crowd.low + (Config.Crowd.high - Config.Crowd.low) * a.d.pop / 100
    for _, c in ipairs(a.d.cabs) do if not c.b then free[#free + 1] = c.s end end
    a.crowd = {}
    while #free > 0 and #a.crowd < math.floor(want + 0.5) do a.crowd[#a.crowd + 1] = table.remove(free, math.random(#free)) end
end
W.crowdOf = crowd
function W.breakOne(a)
    local ok = {}
    for _, c in ipairs(a.d.cabs) do if not c.b then ok[#ok + 1] = c end end
    if #ok < 1 then return false end
    ok[math.random(#ok)].b = true
    return true
end
local function trade(a)
    if a.owner ~= '' then
        local d, sum = a.d, W.earns(a)
        if d.safe < Config.Trade.safe then
            local n = math.floor(sum + math.random()) -- 4.3 is 4, and sometimes 5
            d.safe = math.min(Config.Trade.safe, d.safe + n)
        end
        W.addPop(a, -Config.Popular.lose)
        local broken, new = 0, 0
        for _, c in ipairs(d.cabs) do if c.b then broken = broken + 1 end end
        for _ = 1, #d.cabs do
            if broken + 1 <= #d.cabs * Config.Repair.most and math.random() < Config.Repair.chance and W.breakOne(a) then broken, new = broken + 1, new + 1 end
        end
        if new > 0 then W.tell(a, 'broke', 'warn', Arcades[a.key].label, broken) end
        W.save(a)
    end
    crowd(a)
    W.show(a)
end

---------------------------------------------------------------- taking an arcade away from its owner. Yields.
function W.release(a)
    if a.owner == '' then return false end
    local old, d = a.owner, fresh()
    d.scores = a.d.scores
    if MySQL.update.await("UPDATE rsg_arcade SET owner = '', owner_name = '', price = 0, data = ? WHERE id = ? AND owner = ?", { json.encode(d), a.key, old }) ~= 1 then return false end
    a.owner, a.ownerName, a.price, a.team, a.d, a.open = '', '', 0, {}, d, {}
    MySQL.update('DELETE FROM rsg_arcade_team WHERE arcade = ?', { a.key })
    MySQL.update('DELETE FROM rsg_arcade_log WHERE arcade = ?', { a.key })
    crowd(a)
    W.sendAll()
    W.show(a)
    return true
end

---------------------------------------------------------------- players
function W.sendMine(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    local out = {}
    for key, a in pairs(W.all) do out[key] = { owned = a.owner ~= '', owner = a.owner ~= '' and a.ownerName or nil, role = W.role(a, cid) } end
    TriggerClientEvent('rsg-arcade:client:mine', src, out)
end
function W.sendAll() for _, id in ipairs(GetPlayers()) do W.sendMine(tonumber(id)) end end
local function arrived(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    W.srcOf[cid] = src
    W.sendMine(src)
end
local function gone(src)
    for cid, s in pairs(W.srcOf) do if s == src then W.srcOf[cid] = nil end end
    W.clear(src)
end
AddEventHandler('rsg-core:server:playerLoaded', function(src) if W.ready then arrived(src) end end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    gone(src)
    TriggerClientEvent('rsg-arcade:client:mine', src, {})
end)
AddEventHandler('playerDropped', function()
    gone(source)
    busy[source] = nil
end)
RegisterNetEvent('rsg-arcade:server:hello', function() if W.ready then arrived(source) end end)
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if type(cid) ~= 'string' then return end
    for _, a in pairs(W.all) do
        if a.owner == cid then W.release(a)
        elseif a.team[cid] then a.team[cid] = nil MySQL.update('DELETE FROM rsg_arcade_team WHERE arcade = ? AND citizenid = ?', { a.key, cid }) end
    end
end)

---------------------------------------------------------------- the plushies as items
local function addItems()
    for _ = 1, 60 do
        if GetResourceState('rsg-inventory') == 'started' then
            local ok, have = pcall(function() return inv:Items() end)
            if ok and type(have) == 'table' and next(have) then
                for name, p in pairs(Config.Plushies) do
                    local old = have[name]
                    if not old or not old.use then -- new, or from before 1.2.0: without use it has no Use button. The rest stays as the owner set it
                        local new = {}
                        for k, v in pairs(old or p.item) do new[k] = v end
                        new.use = { consume = 0, serverEvent = 'rsg-arcade:server:hold' } -- server/plush.lua
                        local added, err = inv:AddItemDefinition(name, new)
                        if not added then print(('^1[rsg-arcade] item %s was not added: %s^0'):format(name, tostring(err))) end
                    end
                end
                return
            end
        end
        Wait(1000)
    end
    print('^1[rsg-arcade] rsg-inventory did not start: the plushies were not added^0')
end
CreateThread(addItems)

---------------------------------------------------------------- the start
MySQL.ready(function()
    local ok = W.guard(function()
        if Config.AutoDatabase then
            for statement in (LoadResourceFile(RES, 'sql/rsg-arcade.sql') or ''):gmatch('[^;]+') do
                if statement:find('CREATE') then MySQL.query.await(statement) end
            end
        end
        local rows = {}
        for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_arcade') or {}) do rows[r.id] = r end
        for _, key in ipairs(ArcadeOrder) do
            local r = rows[key]
            if not r then
                r = { owner = '', owner_name = '', price = 0, data = json.encode(fresh()) }
                MySQL.query.await('INSERT IGNORE INTO rsg_arcade (id, data) VALUES (?, ?)', { key, r.data })
            end
            local good, data = pcall(json.decode, r.data or '')
            local a = { key = key, owner = r.owner, ownerName = r.owner_name, price = r.price, team = {}, d = clean(good and data or nil), crowd = {}, toys = {}, use = {}, open = {} }
            W.fillToys(a, true)
            crowd(a)
            W.all[key] = a
        end
        for _, t in ipairs(MySQL.query.await('SELECT * FROM rsg_arcade_team') or {}) do if W.all[t.arcade] then W.all[t.arcade].team[t.citizenid] = t.name end end
        MySQL.update('DELETE FROM rsg_arcade_log WHERE created < ?', { os.time() - Config.LogKeepDays * 86400 })
    end)
    if not ok then return end
    W.ready = true
    for _, id in ipairs(GetPlayers()) do arrived(tonumber(id)) end
    local next = os.time() + Config.Trade.minutes * 60
    while true do
        Wait(5000)
        for _, a in pairs(W.all) do if W.fillToys(a) then W.show(a) end end
        if os.time() >= next then
            next = os.time() + Config.Trade.minutes * 60
            for _, a in pairs(W.all) do W.guard(trade, a) end
        end
    end
end)

---------------------------------------------------------------- staff and other resources
exports('GetTaken', function()
    local list = {}
    if not W.ready then return list end
    for _, key in ipairs(ArcadeOrder) do
        local a = W.all[key]
        if a.owner ~= '' then list[#list + 1] = { key = key, label = Arcades[key].label, owner = a.owner, name = a.ownerName, price = a.price, safe = a.d.safe } end
    end
    return list
end)
-- owner: who has it according to the caller. Nothing is paid back to the owner.
exports('TakeBack', function(key, owner)
    local a = W.ready and W.all[key]
    if not a or a.owner == '' or a.owner ~= owner then return false end
    local name = a.ownerName
    if not W.release(a) then return false end
    W.log(Config.LogOwner, 'released', nil, 'Arcade taken back by staff', 'admin', { { name = 'Arcade', value = Arcades[key].label }, { name = 'Owner', value = name } })
    return true
end)
exports('GetOwner', function(key) return W.all[key] and W.all[key].owner ~= '' and W.all[key].owner or nil end)
exports('GetRole', function(src, key) return W.all[key] and W.role(W.all[key], core:GetCitizenId(tonumber(src))) or nil end)

if Config.TestCommand then
    -- In an arcade or at its door: what happens there. From the server console the name of the arcade comes last.
    local function where(src, name)
        if src == 0 then return W.all[name or ''] end
        if W.inside[src] then return W.all[W.inside[src].key] end
        for key, a in pairs(W.all) do if W.atDoor(src, key, 5.0) then return a end end
    end
    RegisterCommand(Config.TestCommand, function(src, args)
        if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return W.notify(src, 'err_access', 'error') end
        if not W.ready then return end
        local what, n = args[1], tonumber(args[2])
        if what ~= 'toys' and what ~= 'break' and what ~= 'popular' and what ~= 'release' and what ~= 'doors' then return src == 0 and print('arcade [toys | break | popular <0-100> | release | doors] <' .. table.concat(ArcadeOrder, ' | ') .. '>') or W.notify(src, 'err_usage', 'info') end
        local a = where(src, args[#args])
        if not a then return src == 0 and print('Which arcade? ' .. table.concat(ArcadeOrder, ', ')) or W.notify(src, 'err_where', 'warn') end
        if what == 'doors' then return src ~= 0 and TriggerClientEvent('rsg-arcade:client:doors', src) end -- prints in the F8 console
        if what == 'release' then W.release(a)
        elseif what == 'toys' then W.fillToys(a, true, true)
        elseif what == 'break' then W.breakOne(a)
        else a.d.pop = math.max(0.0, math.min(100.0, (n or 100) + 0.0)) end
        crowd(a)
        W.save(a)
        W.show(a)
        W.log(Config.LogAdmin, 'admin', src ~= 0 and src or nil, 'Staff command', 'admin', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Command', value = table.concat(args, ' '):sub(1, 60) } })
        if src == 0 then print('Done.') else W.notify(src, 'saved', 'success') end
    end, false)
end
