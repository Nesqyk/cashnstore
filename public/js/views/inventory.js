// CLASS PARTS ON THIS SCREEN (guide: docs/STORED_ROUTINES.md)
//   Sasutil | INVENTORY_ALERT: the "Stock alerts" features use an adapted version of all 4 routines
//   (db/05_inventory_alerts.sql). The rest of the screen has no class routine.
import { api } from '../api.js';
import { h, peso, num, fmtDay, fmtDateTime, toast, busy, confirmModal } from '../util.js';
import { icon } from '../icons.js';
import { can, isOwner } from '../state.js';
import { pageHead, card, kpi, chips, emptyState, redraw, stockBadge, csvLink } from '../components.js';
import { barChart, hbars, COLORS } from '../charts.js';
import { href } from '../router.js';

export default async function inventory() {
  const state = { status: '' };
  const load = () => Promise.all([api.get('/api/inventory/alerts'), api.get('/api/inventory/restocks'), api.get('/api/inventory/alert-records')]);
  let [first, restocks, records] = await load();
  let recordStatus = '';
  const page = h('div', { class: 'stack s24' });
  page.append(pageHead({ title: 'Inventory', subtitle: 'What to reorder, and how fast it is selling.',
    actions: can('inventory.restock') ? csvLink('/api/inventory/restock-order.csv', 'Restock order (CSV)') : null }));
  const kpis = h('div', { class: 'grid g4' });
  const paintKpis = ({ summary: s }) => kpis.replaceChildren(
    kpi('Out of stock', num(s.out), { sub: s.out ? 'Customers cannot buy these' : 'Nothing missing' }),
    kpi('Running low', num(s.low), { sub: 'At or below reorder level' }),
    kpi('Products tracked', num(s.total)),
    kpi('Stock value', peso(s.stock_value), { sub: 'at your cost price' }));
  paintKpis(first);
  page.append(kpis);

  const listBox = h('div');
  const alerts = () => (state.status === '' ? first : api.get('/api/inventory/alerts', { status: state.status }));
  async function paint() { paintList(await alerts()); }
  function paintList({ items }) {
    const open = new Set(records.alerts.filter((a) => a.status === 'OPEN').map((a) => a.product_id));
    redraw(listBox, !items.length
      ? emptyState({ art: 'stock', title: state.status ? 'Nothing here' : 'Everything is stocked', text: 'No products are at or below their reorder level.' })
      : h('div', { class: 'tbl-wrap' }, h('table', { class: 'tbl' },
        h('thead', null, h('tr', null, ['Product', 'Supplier', 'In stock', 'Selling', 'Lasts about', 'Suggested order', ''].map((t) => h('th', null, t)))),
        h('tbody', null, items.map((i) => h('tr', null,
          h('td', null, h('div', { class: 'bold' }, i.name), h('div', { class: 'small muted' }, i.description)),
          h('td', null, i.supplier || h('span', { class: 'muted' }, 'None set')),
          h('td', null, stockBadge(i.stock_status), h('div', { class: 'small num', style: { marginTop: '4px' } }, `${i.stock_qty} ${i.unit}`)),
          h('td', { class: 'num' }, i.per_day > 0 ? `${i.per_day} a day` : h('span', { class: 'muted' }, 'No recent sales')),
          h('td', { class: 'num' }, i.days_left === null || i.days_left === undefined ? '—' : i.days_left === 0 ? h('b', { style: { color: 'var(--bad)' } }, 'Out now') : `${i.days_left} day${i.days_left === 1 ? '' : 's'}`),
          h('td', { class: 'num bold' }, `${num(i.suggested_qty)} ${i.unit}`),
          h('td', { class: 'right' }, can('inventory.restock') ? h('div', { class: 'row s8', style: { justifyContent: 'flex-end' } },
            open.has(i.id) ? h('span', { class: 'badge warn' }, 'Alert open')
              : h('button', { type: 'button', class: 'btn sm', style: { whiteSpace: 'nowrap' }, onclick: (e) => act(e.currentTarget, () => api.post('/api/inventory/alert-records', { product_id: i.id }), 'Alert raised') }, 'Raise alert'),
            h('a', { class: 'btn sm primary', href: href(`/products/${i.id}/restock`) }, 'Restock')) : null)))))));
  }

  // CLASS PART: Sasutil | INVENTORY_ALERT (create, update, delete here; read is loaded above)
  // ---- stock alerts: raise, resolve and delete all go through the database routines ----
  async function act(btn, call, done) {
    await busy(btn, async () => {
      try { await call(); toast(done, 'ok'); } catch (ex) { toast(ex.message, 'err'); }
      try { records = await api.get('/api/inventory/alert-records'); await paint(); paintRecords(); } catch (ex) { toast(ex.message, 'err'); }
    });
  }
  async function resolve(btn, a) {
    const stillLow = a.stock_quantity <= a.min_threshold;
    if (stillLow && !(await confirmModal({ title: 'Close this alert anyway?', message: `${a.product_name} is still low (${a.stock_quantity} in stock, minimum ${a.min_threshold}). Only do this on purpose, for example for an item you no longer sell.`, confirmText: 'Close alert', danger: true }))) return;
    await act(btn, () => api.post(`/api/inventory/alert-records/${a.alert_id}/resolve`, { force: stillLow }), 'Alert resolved');
  }
  async function remove(btn, a) {
    if (!(await confirmModal({ title: 'Delete this alert?', message: `The resolved alert for ${a.product_name} will be removed for good.`, confirmText: 'Delete', danger: true }))) return;
    await act(btn, () => api.del(`/api/inventory/alert-records/${a.alert_id}`), 'Alert deleted');
  }
  function recordButton(a) {
    if (a.status === 'RESOLVED') {
      return isOwner() ? h('button', { type: 'button', class: 'btn sm danger', onclick: (e) => remove(e.currentTarget, a) }, 'Delete') : null;
    }
    // staff can resolve once restocked; only the owner may close one while stock is still low
    if (!can('inventory.restock') || (a.stock_quantity <= a.min_threshold && !isOwner())) return h('span', { class: 'small muted' }, 'Restock to resolve');
    return h('button', { type: 'button', class: 'btn sm', onclick: (e) => resolve(e.currentTarget, a) }, 'Resolve');
  }
  const recordBox = h('div');
  function paintRecords() {
    const shown = records.alerts.filter((a) => !recordStatus || a.status === recordStatus);
    redraw(recordBox, !shown.length
      ? emptyState({ art: 'stock', title: 'No alerts', text: 'Use "Raise alert" on a low item to start tracking it.' })
      : h('div', { class: 'tbl-wrap' }, h('table', { class: 'tbl' },
        h('thead', null, h('tr', null, ['Product', 'In stock', 'Minimum', 'Raised', 'Status', ''].map((t) => h('th', null, t)))),
        h('tbody', null, shown.map((a) => h('tr', null,
          h('td', { class: 'bold' }, a.product_name),
          h('td', { class: 'num' }, num(a.stock_quantity)),
          h('td', { class: 'num' }, num(a.min_threshold)),
          h('td', null, fmtDateTime(a.alert_date)),
          h('td', null, h('span', { class: `badge ${a.status === 'OPEN' ? 'warn' : 'ok'}` }, a.status === 'OPEN' ? 'Open' : 'Resolved')),
          h('td', { class: 'right' }, recordButton(a))))))));
  }
  page.append(card(h('div', { class: 'stack s12' }, chips([{ value: '', label: 'All low items' }, { value: 'out', label: 'Out of stock' }, { value: 'low', label: 'Low stock' }], state.status, (v) => { state.status = v; paint(); }), h('div', { class: 'card flush', style: { border: 0 } }, listBox)),
    { title: 'Needs attention', subtitle: 'Suggested order covers about a week of selling.' }));
  await paint();
  page.append(card(h('div', { class: 'stack s12' }, chips([{ value: '', label: 'All' }, { value: 'OPEN', label: 'Open' }, { value: 'RESOLVED', label: 'Resolved' }], recordStatus, (v) => { recordStatus = v; paintRecords(); }), h('div', { class: 'card flush', style: { border: 0 } }, recordBox)),
    { title: 'Stock alerts', subtitle: 'Alerts raised for low items, open ones first.' }));
  paintRecords();

  const lower = h('div', { class: 'grid g2' });
  const restockCard = () => card(restocks.restocks.length ? h('div', null, restocks.restocks.slice(0, 8).map((r) => h('div', { class: 'row between', style: { padding: '10px 0', borderBottom: '1px solid var(--line)' } },
    h('div', null, h('div', { class: 'bold' }, r.product), h('div', { class: 'small muted' }, `${fmtDay(r.received_on)} · ${r.supplier || 'No supplier'}${r.by ? ` · ${r.by}` : ''}`)),
    h('div', { class: 'right' }, h('div', { class: 'bold num' }, `+${num(r.quantity)}`), h('div', { class: 'small muted' }, peso(r.total_cost, 2)))))) : emptyState({ art: 'products', title: 'No restocks yet', text: 'Deliveries you record will be listed here.' }), { title: 'Recent restocks' });
  let recent = restockCard();
  lower.append(recent);
  page.append(lower);

  let lasting = null;
  function loadAnalytics() {
    if (!can('analytics.store')) return;
    api.get('/api/inventory/analytics').then((a) => {
      const next = card(h('div', { class: 'stack' },
        a.days_left.length ? hbars(a.days_left.map((d) => ({ label: d.name, value: d.days, text: d.days === 0 ? 'Out' : `${d.days} d`, color: d.days <= 1 ? 'var(--bad)' : d.days <= 3 ? 'var(--org)' : COLORS.teal })), { fmt: (v) => `${v} d`, max: Math.max(7, ...a.days_left.map((d) => d.days)), title: 'Days of stock left' }) : h('p', { class: 'muted' }, 'No items are close to running out.'),
        h('hr', { class: 'divider' }),
        h('div', { class: 'small muted' }, 'Stock-outs per week (last 8 weeks)'),
        barChart({ bars: a.stockouts_per_week.map((w) => ({ label: fmtDay(w.week_end), tip: `Week ending ${fmtDay(w.week_end)}`, value: w.count })), fmt: (v) => String(Math.round(v)), height: 170, color: COLORS.org, title: 'Stock-outs per week', name: 'Stock-outs' })),
      { title: 'How long stock will last', subtitle: 'At the current selling speed' });
      if (lasting) lasting.replaceWith(next); else lower.prepend(next);
      lasting = next;
    }).catch(() => {});
  }
  loadAnalytics();

  // new figures, same filter; everything is fetched before anything is redrawn so the page does not move
  page.refresh = async () => {
    const [all, latest, tracked] = await load();
    first = all; restocks = latest; records = tracked;
    const shown = await alerts();
    paintKpis(first); paintList(shown); paintRecords();
    const next = restockCard(); recent.replaceWith(next); recent = next;
    loadAnalytics();
  };
  return page;
}
