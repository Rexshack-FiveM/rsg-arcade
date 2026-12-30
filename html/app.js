// The page of an arcade (at the door, and at the woman behind the bar), and the small panel of a machine.
// It only shows what the server sends and asks for changes.
const app = document.getElementById('app')
const hud = document.getElementById('hud')
const START = { tab: 'work', people: null, confirm: null, busy: false, fields: {} }
const S = { labels: {}, data: null, ...START }

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { stick: 'M12 13V8M12 3a2.5 2.5 0 1 0 0 5a2.5 2.5 0 0 0 0-5M4 13h16v7H4zM16 16.5h1', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace(/%[sd]/, () => a), S.labels[key] ?? key).replaceAll('%%', '%')
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4500)
}

// One request at a time; afterwards the page is read again. Returns the answer.
async function act(name, data) {
  if (S.busy) return
  S.busy = true
  S.confirm = null
  draw()
  const res = await post(name, data)
  if (!res.close) {
    const again = await post('page')
    if (again.ok) S.data = again
  }
  S.busy = false
  S.people = null
  if (res.ok) S.fields = {}
  draw()
  if (!res.ok || res.msg) toast(t(res.ok ? res.msg : res.err || 'err_generic', ...list(res.args)), res.ok)
  return res
}

const button = (cls, text, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy }, text)
// The first press asks, the second does it.
function sure(id, cls, text, question, go, disabled) {
  if (S.confirm === id) return button('stop', question, go, disabled)
  return button(cls, text, () => { S.confirm = id; draw() }, disabled)
}
function field(id, label) {
  return h('input', { class: 'field small', type: 'text', inputMode: 'numeric', maxLength: 9, value: S.fields[id] ?? '', placeholder: label, 'aria-label': label, 'data-field': id,
    oninput: (e) => { S.fields[id] = e.target.value; S.confirm = null } })
}
const number = (id) => { const n = Math.floor(Number(S.fields[id])); return Number.isFinite(n) && String(S.fields[id] ?? '').trim() !== '' ? n : -1 }

function bar(label, value, max, unit = String, hot = false) {
  const fill = h('i')
  fill.style.width = Math.max(0, Math.min(100, value / Math.max(1, max) * 100)) + '%'
  return h('div', {}, h('div', { class: 'fact' }, h('span', {}, label), h('b', {}, `${unit(value)} / ${unit(max)}`)), h('div', { class: hot ? 'bar hot' : 'bar' }, fill))
}
const card = (...kids) => h('div', { class: 'card' }, ...kids)
const heading = (title, small, ...right) => h('div', { class: 'top' }, h('div', { class: 'name' }, title, small ? h('small', {}, small) : null), ...right)

const NONE = (key) => h('p', { class: 'help' }, t(key))

/* an arcade for sale */
function saleCard(d) {
  return card(heading(d.name, t('ui_sale_help'), h('div', { class: 'price' }, money(d.sale.price))),
    h('ol', { class: 'steps' }, [t('ui_step1', d.sale.start), t('ui_step2'), t('ui_step3')].map((text) => h('li', {}, text))),
    h('div', { class: 'acts' }, sure('buy', 'go', t('ui_buy'), t('ui_buy_sure', money(d.sale.price)), () => act('buy', { price: d.sale.price }), d.sale.blocked)),
    d.sale.blocked ? h('small', {}, t('err_job')) : null)
}

const percent = (n) => n + '%'
const fact = (label, value) => h('div', { class: 'fact' }, h('span', {}, label), h('b', {}, value))

/* running an arcade */
function tabWork(d) {
  const broken = list(d.cabs).filter((c) => c.broken)
  return [card(bar(t('ui_pop'), d.pop, 100, percent), h('small', {}, t('ui_pop_help'))),
    card(h('div', { class: 'facts flush' }, fact(t('ui_hour'), money(d.hour)), fact(t('ui_safe'), `${money(d.safe)} / ${money(d.safeMax)}`)), d.safe >= d.safeMax ? h('small', { class: 'warn' }, t('ui_safe_full')) : null),
    h('h2', {}, t('ui_broken', broken.length)),
    card(h('small', {}, t('ui_repair_help', money(d.repairPay))), broken.length ? h('div', { class: 'facts' }, broken.map((c) => h('div', { class: 'warn' }, c.name))) : h('div', { class: 'facts' }, h('div', { class: 'fine' }, t('ui_none_broken'))))]
}

function tabCabinets(d) {
  const p = d.places
  const owner = d.role === 'owner'
  const own = list(d.cabs)
  return [card(bar(t('ui_places_small'), p.smallUsed, p.small), h('div', { class: 'gap' }, bar(t('ui_places_big'), p.bigUsed, p.big))),
    owner ? [h('h2', {}, t('ui_new_cabinet')), h('p', { class: 'help' }, t('ui_cabinet_help')), card(list(d.shop).map((k) => {
      const full = k.big ? p.bigUsed >= p.big : p.smallUsed >= p.small
      return h('div', { class: 'row' }, h('div', { class: 'name' }, k.name, h('small', {}, [t('ui_earns', money(k.hour)), t(k.big ? 'ui_big' : 'ui_small'), full ? t('ui_no_place') : ''].filter(Boolean).join(' · '))),
        sure('cab_' + k.kind, '', money(k.price), t('ui_buy_sure', money(k.price)), () => act('cabinet', { kind: k.kind, price: k.price }), full))
    }))] : null,
    h('h2', {}, t('ui_cabinets', own.length)),
    own.length ? card(own.map((c) => h('div', { class: 'row' }, h('div', { class: 'name' }, c.name, c.broken ? h('small', { class: 'warn' }, t('ui_is_broken')) : null),
      owner ? sure('rem_' + c.slot, '', t('ui_remove'), t('ui_sell_for', money(c.back)), () => act('remove', { slot: c.slot, price: c.back })) : null))) : NONE('ui_no_cabinets')]
}

function tabDecor(d) {
  const x = d.decor
  const choice = (what, count, now, label) => [h('h2', {}, t(label)), card(h('div', { class: 'grid' }, Array.from({ length: count }, (_, i) => i + 1).map((n) => (n === now
    ? h('div', { class: 'have' }, t('ui_number', n))
    : sure(what + n, '', t('ui_number', n), t('ui_buy_sure', money(x.price)), () => act('decor', { what, n, price: x.price }))))))]
  return [h('p', { class: 'help' }, t('ui_decor_help', money(x.price))), choice('floor', x.floors, x.floor, 'ui_floor'), choice('mural', x.murals, x.mural, 'ui_mural')]
}

function tabMoney(d) {
  const row = (l) => h('div', { class: 'row' }, h('div', { class: 'name' }, t('log_' + l.kind), h('small', {}, [l.name, new Date(l.created * 1000).toLocaleString()].filter(Boolean).join(' · '))),
    l.amount ? h('b', {}, money(l.amount)) : null)
  return [card(heading(t('ui_safe'), t('ui_safe_help'), h('div', { class: 'price' }, money(d.safe))),
    d.role === 'owner' ? h('div', { class: 'acts' }, field('amount', t('ui_amount')), button('', t('ui_all'), () => { S.fields.amount = String(d.safe); S.confirm = null; draw() }, d.safe < 1), button('go', t('ui_withdraw'), () => act('withdraw', { amount: number('amount') }), d.safe < 1)) : null),
  h('h2', {}, t('ui_history')), list(d.log).length ? card(list(d.log).map(row)) : NONE('ui_no_history')]
}

async function findPeople() {
  const res = await post('nearby')
  S.people = res.ok ? list(res.people) : []
  draw()
}
function tabManage(d) {
  const team = list(d.team)
  return [h('h2', {}, t('ui_team', team.length, d.maxTeam)),
    card(h('small', {}, t('ui_team_help')),
      team.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), sure('fire_' + p.cid, '', t('ui_fire'), t('ui_sure'), () => act('fire', { cid: p.cid })))),
      S.people ? h('div', { class: 'people' }, S.people.length ? S.people.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), button('go', t('ui_hire'), () => act('hire', { target: p.id })))) : h('small', {}, t('ui_nobody')))
        : team.length < d.maxTeam ? h('div', { class: 'acts' }, button('', t('ui_find'), findPeople)) : null),
    h('h2', {}, t('ui_sell')),
    card(heading(t('ui_sell'), t('ui_sell_help', d.sellBack), sure('sell', '', money(d.sale_price), t('ui_sell_sure'), () => act('sell', { price: d.sale_price }))))]
}

const TABS = { work: tabWork, cabinets: tabCabinets, decor: tabDecor, money: tabMoney, manage: tabManage }

function body(d) {
  if (d.sale) return saleCard(d)
  if (!d.role) return card(heading(d.name, t('ui_open_help')))
  return (TABS[S.tab] || tabWork)(d)
}

function draw() {
  const d = S.data
  if (!d) return
  const close = t('ui_close')
  const scroll = app.querySelector('.view')?.scrollTop || 0
  const label = document.activeElement?.getAttribute?.('aria-label')
  const tabs = d.role ? Object.keys(TABS).filter((k) => (k !== 'manage' && k !== 'decor') || d.role === 'owner') : null
  const view = body(d)
  app.replaceChildren(
    h('div', { class: 'head' }, h('div', { class: 'logo' }, icon('stick')), h('h1', {}, d.name, h('small', {}, `${d.area} · ${d.owner ? t('ui_owned_by', d.owner) : t('ui_for_sale')}`)), h('button', { class: 'x', title: close, 'aria-label': close, onclick: () => post('close') }, icon('close'))),
    tabs ? h('div', { class: 'tabs', role: 'tablist' }, tabs.map((k) => h('button', { class: 'btn', role: 'tab', 'aria-selected': String(S.tab === k), onclick: () => { S.tab = k; S.confirm = null; draw(); app.querySelector('.view').scrollTop = 0 } }, t('tab_' + k)))) : '',
    h('div', { class: 'view' }, ...[view].flat(Infinity).filter(Boolean)))
  app.querySelector('.view').scrollTop = scroll
  if (label) [...app.querySelectorAll('[aria-label]')].find((el) => el.getAttribute('aria-label') === label)?.focus()
}

function drawHud(d) {
  if (!d) return hud.replaceChildren()
  const fill = h('i')
  fill.style.width = Math.max(0, Math.min(1, d.bar || 0)) * 100 + '%'
  hud.replaceChildren(h('div', { class: 'box' }, h('div', { class: 'fact big' }, h('b', {}, d.title), d.value ? h('b', { class: d.good ? 'fine' : '' }, d.value) : null),
    h('p', {}, d.text), d.bar === undefined ? null : h('div', { class: 'bar' }, fill),
    list(d.list).length ? h('ol', { class: 'orders' }, list(d.list).map((s) => h('li', {}, h('b', {}, s.n), h('span', {}, s.text), h('span', {}, s.value)))) : null))
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'close') app.hidden = true
  if (data.action === 'open') {
    Object.assign(S, START, { labels: data.labels, data: data.data, fields: {} })
    app.hidden = false
    draw()
    app.querySelector('.view').scrollTop = 0
  }
  if (data.action === 'hud') {
    drawHud(data.data)
  }
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
