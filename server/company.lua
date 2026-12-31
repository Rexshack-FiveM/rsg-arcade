-- Running an arcade: buying and selling it, the safe, cabinets, decoration, repairs and the team. The page of the woman behind the bar, and at the door.
local core, fail = W.core, W.fail
local trading = {}

local function buyPrice(key) return math.floor(Economy.Price('shop', Arcades[key].price)) end
local function sellPrice(a) return math.floor(a.price * Config.SellBack) end
local function cabPrice(kind) return math.floor(Economy.Price('shop', Config.Cabinets[kind].price)) end
local function decorPrice() return math.floor(Economy.Price('service', Config.DecorPrice)) end

-- The arcade of the page: the one the player is in, or the one at whose door they stand (key).
local function here(src, key)
    local at = W.inside[src]
    if at then return W.near(src, Room.desk, Config.Reach + 2.5) and W.all[at.key] or nil end
    return type(key) == 'string' and W.all[key] and W.atDoor(src, key) and W.all[key] or nil
end
-- For requests of the page: by the owner (need = 'owner') or anybody of the team. Returns the arcade and the citizen id, or nil and an error.
local function mine(src, key, need)
    local cid, err = W.who(src)
    if not cid then return nil, err end
    local a = here(src, key)
    if not a then return nil, 'err_far' end
    local role = W.role(a, cid)
    if not role or need == 'owner' and role ~= 'owner' then return nil, 'err_access' end
    if W.blocked(src) then return nil, 'err_job' end
    return a, cid
end

W.on('page', function(src, key)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    local a = here(src, key)
    if not a then return fail('err_far') end
    local d, P, role = a.d, Arcades[a.key], W.role(a, cid)
    local out = { ok = true, name = P.label, area = P.area, role = role, owner = a.owner ~= '' and a.ownerName or nil }
    if a.owner == '' then
        out.sale = { price = buyPrice(a.key), blocked = W.blocked(src), start = #Config.StartCabinets }
        return out
    end
    if not role or W.blocked(src) then out.role = nil return out end -- others only read whose it is
    out.safe, out.safeMax, out.pop, out.hour = d.safe, Config.Trade.safe, math.floor(d.pop + 0.5), math.floor(W.earns(a) * 60 / Config.Trade.minutes + 0.5)
    out.repairPay = Config.Repair.pay
    local small, big = 0, 0
    for _, s in ipairs(Slots) do if s.big then big = big + 1 else small = small + 1 end end
    out.places = { small = small, big = big, smallUsed = 0, bigUsed = 0 }
    out.cabs = {}
    for i, c in ipairs(d.cabs) do
        local kind = Config.Cabinets[c.k]
        out.cabs[i] = { slot = c.s, name = kind.label, broken = c.b, back = math.floor(c.p * Config.SellBack) }
        local which = kind.big and 'bigUsed' or 'smallUsed'
        out.places[which] = out.places[which] + 1
    end
    out.log = MySQL.query.await('SELECT name, kind, amount, created FROM rsg_arcade_log WHERE arcade = ? ORDER BY id DESC LIMIT ?', { a.key, Config.LogRows }) or {}
    if role ~= 'owner' then return out end
    out.shop = {}
    for i, k in ipairs(Config.CabinetOrder) do
        local kind = Config.Cabinets[k]
        out.shop[i] = { kind = k, name = kind.label, big = kind.big == true, price = cabPrice(k), hour = math.floor(Economy.Price('fare', kind.earn * P.busy, 'cost') * 60 / Config.Trade.minutes + 0.5) }
    end
    out.decor = { price = decorPrice(), floor = d.floor, mural = d.mural, floors = Room.floors, murals = Room.murals }
    out.team, out.maxTeam, out.sale_price, out.sellBack = {}, Config.MaxTeam, sellPrice(a), math.floor(Config.SellBack * 100 + 0.5)
    for id, name in pairs(a.team) do out.team[#out.team + 1] = { cid = id, name = name } end
    table.sort(out.team, function(x, y) return x.name < y.name end)
    return out
end)

W.on('buy', function(src, key, shown)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if W.blocked(src) then return fail('err_job') end
    local a = here(src, key)
    if not a then return fail('err_far') end
    if a.owner ~= '' or trading[a.key] then return fail('err_sold') end
    local n = 0
    for k, other in pairs(W.all) do if other.owner == cid or trading[k] == cid then n = n + 1 end end
    if n >= Config.MaxPerPlayer then return fail('err_have') end
    local price = buyPrice(a.key)
    if price ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', price, 'shop:arcade') then return fail('err_bank') end
    trading[a.key] = cid
    local name, d = W.nameOf(src), W.fresh()
    d.scores = a.d.scores
    local ok, changed = pcall(MySQL.update.await, "UPDATE rsg_arcade SET owner = ?, owner_name = ?, price = ?, data = ? WHERE id = ? AND owner = ''", { cid, name, price, json.encode(d), a.key })
    trading[a.key] = nil
    if not ok or changed ~= 1 then
        core:PayCharacter(cid, 'bank', price, 'refund:arcade')
        return fail('err_generic')
    end
    a.owner, a.ownerName, a.price, a.team, a.d, a.open = cid, name, price, {}, d, {}
    Economy.Collect(price, 'sales tax: arcade')
    W.note(a, name, 'bought', price)
    W.log(Config.LogOwner, 'bought', src, 'Arcade bought', 'alert', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Price', value = '$' .. price } })
    W.crowdOf(a)
    W.sendAll()
    W.show(a)
    return { ok = true, msg = 'bought', args = { Arcades[a.key].label } }
end)

W.on('sell', function(src, key, shown)
    local a, cid = mine(src, key, 'owner')
    if not a then return fail(cid) end
    local back, safe = sellPrice(a), a.d.safe
    if back ~= shown then return fail('err_price') end
    if trading[a.key] then return fail('err_wait') end
    trading[a.key] = cid
    a.d.safe = 0
    local ok, done = pcall(W.release, a)
    trading[a.key] = nil
    if not ok or not done then
        a.d.safe = a.d.safe + safe
        return fail('err_generic')
    end
    if back > 0 then core:PayCharacter(cid, 'bank', back, 'refund:arcade') end
    if safe > 0 then core:PayCharacter(cid, 'bank', safe, 'business:arcade') end
    W.log(Config.LogOwner, 'sold', src, 'Arcade sold', 'alert', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Returned', value = '$' .. back }, { name = 'Safe', value = '$' .. safe } })
    return { ok = true, close = true, msg = 'sold', args = { back + safe } }
end)

W.on('withdraw', function(src, key, amount)
    local a, err = mine(src, key, 'owner')
    if not a then return fail(err) end
    if trading[a.key] then return fail('err_wait') end
    amount = W.int(amount, 1, a.d.safe)
    if not amount then return fail('err_safe') end
    a.d.safe = a.d.safe - amount
    if not core:AddMoney(src, 'bank', amount, 'business:arcade') then
        a.d.safe = a.d.safe + amount
        return fail('err_generic')
    end
    W.save(a)
    W.note(a, W.nameOf(src), 'withdraw', amount)
    W.log(Config.LogMoney, 'withdraw', src, 'Money taken out of the safe', 'success', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Amount', value = '$' .. amount } })
    return { ok = true, msg = 'withdrawn', args = { amount } }
end)

---------------------------------------------------------------- cabinets and decoration
W.on('cabinet', function(src, key, kind, shown)
    local a, err = mine(src, key, 'owner')
    if not a then return fail(err) end
    if type(kind) ~= 'string' or not Config.Cabinets[kind] then return fail('err_generic') end
    if trading[a.key] then return fail('err_wait') end
    local price, slot = cabPrice(kind), W.freeSlot(a.d, kind)
    if price ~= shown then return fail('err_price') end
    if not slot then return fail('err_full') end
    if not core:RemoveMoney(src, 'bank', price, 'shop:arcade') then return fail('err_bank') end
    Economy.Collect(price, 'sales tax: arcade cabinet')
    a.d.cabs[#a.d.cabs + 1] = { s = slot, k = kind, p = price, b = false }
    W.save(a)
    W.note(a, W.nameOf(src), 'cabinet', price)
    W.log(Config.LogOwner, 'cabinet', src, 'Cabinet bought', 'info', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Cabinet', value = Config.Cabinets[kind].label }, { name = 'Price', value = '$' .. price } })
    W.crowdOf(a)
    W.show(a)
    return { ok = true, msg = 'cabinet_in', args = { Config.Cabinets[kind].label } }
end)

W.on('remove', function(src, key, slot, shown)
    local a, cid = mine(src, key, 'owner')
    if not a then return fail(cid) end
    if trading[a.key] then return fail('err_wait') end
    for i, c in ipairs(a.d.cabs) do
        if c.s == slot then
            local back = math.floor(c.p * Config.SellBack)
            if back ~= shown then return fail('err_price') end
            table.remove(a.d.cabs, i)
            W.save(a)
            if back > 0 then core:PayCharacter(cid, 'bank', back, 'refund:arcade') end
            W.note(a, W.nameOf(src), 'removed', back)
            W.log(Config.LogOwner, 'removed', src, 'Cabinet sold', 'info', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Cabinet', value = Config.Cabinets[c.k].label }, { name = 'Returned', value = '$' .. back } })
            W.crowdOf(a)
            W.show(a)
            return { ok = true, msg = 'saved' }
        end
    end
    return fail('err_generic')
end)

W.on('decor', function(src, key, what, n, shown)
    local a, err = mine(src, key, 'owner')
    if not a then return fail(err) end
    if what ~= 'floor' and what ~= 'mural' then return fail('err_generic') end
    n = W.int(n, 1, what == 'floor' and Room.floors or Room.murals)
    if not n or a.d[what] == n then return fail('err_generic') end
    if trading[a.key] then return fail('err_wait') end
    local price = decorPrice()
    if price ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', price, 'service:arcade_decor') then return fail('err_bank') end
    Economy.Collect(price, 'sales tax: arcade decoration')
    a.d[what] = n
    W.save(a)
    W.note(a, W.nameOf(src), 'decor', price)
    W.log(Config.LogOwner, 'decor', src, 'Arcade decorated', 'info', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'What', value = what .. ' ' .. n }, { name = 'Price', value = '$' .. price } })
    W.show(a)
    return { ok = true, msg = 'saved' }
end)

---------------------------------------------------------------- repairs: at the cabinet itself, by the owner or a worker
local repairs = {} -- [src] = { key, slot, at }
local function atBroken(src, slot)
    local cid, err = W.who(src)
    if not cid then return nil, err end
    local at = W.inside[src]
    local a = at and W.all[at.key]
    if not a or not W.role(a, cid) or W.blocked(src) then return nil, 'err_access' end
    if not math.tointeger(slot) or not Slots[slot] or not W.near(src, Slots[slot].at, Config.Reach + (Slots[slot].big and 3.5 or 2.0)) then return nil, 'err_far' end
    for _, c in ipairs(a.d.cabs) do if c.s == slot and c.b then return a, cid, c end end
    return nil, 'err_repaired'
end
W.on('repair', function(src, slot)
    local a, err = atBroken(src, slot)
    if not a then return fail(err) end
    repairs[src] = { key = a.key, slot = slot, at = GetGameTimer() }
    return { ok = true, seconds = Config.Repair.seconds }
end)
W.on('repairDone', function(src, slot)
    local r = repairs[src]
    repairs[src] = nil
    local a, cid, cab = atBroken(src, slot)
    if not a then return fail(cid) end
    if not r or r.key ~= a.key or r.slot ~= slot or GetGameTimer() - r.at < Config.Repair.seconds * 1000 - 500 then return fail('err_generic') end
    cab.b = false
    W.addPop(a, Config.Popular.repair)
    local pay = W.role(a, cid) == 'team' and math.min(Config.Repair.pay, a.d.safe) or 0
    if pay > 0 then
        a.d.safe = a.d.safe - pay
        if core:AddMoney(src, 'cash', pay, 'business:arcade') then W.note(a, W.nameOf(src), 'repair', pay)
        else a.d.safe, pay = a.d.safe + pay, 0 end
    end
    W.save(a)
    W.crowdOf(a)
    W.show(a)
    if pay > 0 then return { ok = true, msg = 'repaired_paid', args = { pay } } end
    return { ok = true, msg = 'repaired' }
end)
AddEventHandler('playerDropped', function() repairs[source] = nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) repairs[src] = nil end)

---------------------------------------------------------------- the team
local function present(a, id)
    local at = W.inside[id]
    if at then return at.key == a.key end
    return W.atDoor(id, a.key, 12.0)
end
W.on('nearby', function(src, key)
    local a, err = mine(src, key, 'owner')
    if not a then return fail(err) end
    local list = {}
    for _, p in ipairs(GetPlayers()) do
        local id = tonumber(p)
        local cid = id ~= src and core:GetCitizenId(id)
        if cid and not W.role(a, cid) and present(a, id) then list[#list + 1] = { id = id, name = W.nameOf(id) } end
    end
    return { ok = true, people = list }
end)

W.on('hire', function(src, key, target)
    local a, err = mine(src, key, 'owner')
    if not a then return fail(err) end
    target = W.int(target, 1, 65535)
    local other = target and core:GetCitizenId(target)
    if not other or W.role(a, other) or not present(a, target) then return fail('err_nobody') end
    local n = 0
    for _ in pairs(a.team) do n = n + 1 end
    if n >= Config.MaxTeam then return fail('err_team') end
    a.team[other] = W.nameOf(target)
    MySQL.update('INSERT INTO rsg_arcade_team (arcade, citizenid, name) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)', { a.key, other, a.team[other] })
    W.notify(target, 'hired', 'success', Arcades[a.key].label)
    W.sendMine(target)
    W.show(a)
    W.log(Config.LogOwner, 'hire', src, 'Worker added', 'info', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Name', value = a.team[other] } })
    return { ok = true, msg = 'saved' }
end)

W.on('fire', function(src, key, other)
    local a, err = mine(src, key, 'owner')
    if not a then return fail(err) end
    local name = type(other) == 'string' and a.team[other]
    if not name then return fail('err_nobody') end
    a.team[other] = nil
    MySQL.update('DELETE FROM rsg_arcade_team WHERE arcade = ? AND citizenid = ?', { a.key, other })
    local target = W.srcOf[other]
    if target then
        W.notify(target, 'fired', 'warn', Arcades[a.key].label)
        W.sendMine(target)
    end
    W.show(a)
    W.log(Config.LogOwner, 'fire', src, 'Worker removed', 'info', { { name = 'Arcade', value = Arcades[a.key].label }, { name = 'Name', value = name } })
    return { ok = true, msg = 'saved' }
end)
