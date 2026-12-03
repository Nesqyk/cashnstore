const express = require('express');
const bcrypt = require('bcryptjs');
const { query, tx } = require('../db');
const { wrap, bad, notFound, text, int, paging, oneOf, toCsv } = require('../lib/http');
const { can, hasPerm } = require('../middleware/auth');
const { audit } = require('../lib/audit');
const { routine } = require('../lib/routine');
const { loadReceipt } = require('../lib/receipt');

const router = express.Router();

// Build the sales list query. fn_view_sales picks the sales by date and cashier; the rest filters on top.
// Cashiers only ever see their own sales.
function salesFilter(req) {
  const where = []; const params = [];
  const add = (v) => { params.push(v); return `$${params.length}`; };
  const period = req.query.period || 'week';
  let from = 'NULL::date'; let to = 'NULL::date';
  if (period !== 'all') {
    oneOf(period, ['today', 'week', 'month', '30d'], { field: 'period' });
    const n = add(period);
    from = `(SELECT d_from FROM period_range(${n}))`; to = `(SELECT d_to FROM period_range(${n}))`;
  }
  const user = !hasPerm(req, 'sales.view_all') ? req.user.id : req.query.user ? parseInt(req.query.user, 10) || 0 : null;
  const source = `FROM fn_view_sales(${from}, ${to}, ${add(user)}::integer) f
    JOIN sales s ON s.id = f.sale_id JOIN users u ON u.id = s.user_id LEFT JOIN customers cu ON cu.id = s.customer_id`;

  if (req.query.method) where.push(`s.payment_method = ${add(oneOf(req.query.method, ['cash', 'gcash', 'utang'], { field: 'method' }))}`);
  if (req.query.status) where.push(`s.status = ${add(oneOf(req.query.status, ['completed', 'refunded'], { field: 'status' }))}`);
  if (req.query.q) {
    const like = `%${String(req.query.q).trim().toLowerCase().replace(/[%_]/g, '')}%`;
    const n = add(like);
    where.push(`(lower(s.sale_no) LIKE ${n} OR lower(COALESCE(cu.name, '')) LIKE ${n}
                 OR EXISTS (SELECT 1 FROM sale_items si WHERE si.sale_id = s.id AND lower(si.product_name) LIKE ${n}))`);
  }
  return { source, w: where.length ? `WHERE ${where.join(' AND ')}` : '', params };
}

// CLASS PART: Catat | SALE | READ
// CALLS: fn_view_sales  (app version in db/07_catat_routines.sql)
router.get('/', can('sales.view_own', 'sales.view_all'), wrap(async (req, res) => {
  const { size, page, offset } = paging(req.query, 10);
  const { source, w, params } = salesFilter(req);
  const [rows, sum] = await Promise.all([
    query(
      `SELECT s.id, s.sale_no, s.payment_method, s.total, s.discount, s.status, s.created_at,
              u.id AS cashier_id, u.full_name AS cashier, u.avatar_key AS cashier_avatar, cu.name AS customer,
              (SELECT count(*)::int FROM sale_items si WHERE si.sale_id = s.id) AS item_count,
              (SELECT string_agg(si.product_name, ', ' ORDER BY si.id) FROM (SELECT * FROM sale_items WHERE sale_id = s.id ORDER BY id LIMIT 2) si) AS preview
       ${source} ${w} ORDER BY s.created_at DESC, s.id DESC LIMIT ${size} OFFSET ${offset}`, params),
    query(
      `SELECT count(*)::int AS n,
              COALESCE(sum(s.total) FILTER (WHERE s.status = 'completed'), 0) AS total,
              count(*) FILTER (WHERE s.status = 'refunded')::int AS refunded
       ${source} ${w}`, params),
  ]);
  res.json({ sales: rows.rows, total: sum.rows[0].n, sum_total: sum.rows[0].total, refunded: sum.rows[0].refunded, page, size });
}));

router.get('/analytics', can('sales.view_own', 'sales.view_all'), wrap(async (req, res) => {
  const forUser = hasPerm(req, 'sales.view_all') ? null : req.user.id;
  const { rows } = await query('SELECT analytics_sales_today($1) AS data', [forUser]);
  res.json({ ...rows[0].data, scope: forUser ? 'own' : 'store' });
}));

// CLASS PART: Catat | SALE | READ
// CALLS: fn_view_sales  (app version in db/07_catat_routines.sql)
// Downloads the sales list as CSV.
router.get('/export.csv', can('sales.view_all'), wrap(async (req, res) => {
  const { source, w, params } = salesFilter(req);
  const { rows } = await query(
    `SELECT s.sale_no, s.created_at, u.full_name AS cashier, s.payment_method, cu.name AS customer, s.subtotal, s.discount, s.total, s.status
     ${source} ${w} ORDER BY s.created_at DESC LIMIT 5000`, params);
  res.set({ 'Content-Type': 'text/csv; charset=utf-8', 'Content-Disposition': 'attachment; filename="sales.csv"' });
  res.send(toCsv(['Sale', 'Date', 'Cashier', 'Payment', 'Customer', 'Subtotal', 'Discount', 'Total', 'Status'],
    rows.map((r) => [r.sale_no, r.created_at, r.cashier, r.payment_method, r.customer, r.subtotal, r.discount, r.total, r.status])));
}));

// CLASS PART: Catat | SALE_ITEM | READ
// CALLS: fn_view_sale_items (through lib/receipt.js)  (app version in db/07_catat_routines.sql)
router.get('/:id(\\d+)', can('sales.view_own', 'sales.view_all'), wrap(async (req, res) => {
  const data = await loadReceipt(parseInt(req.params.id, 10));
  // A cashier asking for someone else's sale gets the same "not found" as a missing one.
  if (!data || (!hasPerm(req, 'sales.view_all') && data.sale.cashier_id !== req.user.id)) throw notFound('Sale not found');
  data.can_refund = hasPerm(req, 'sales.refund') && data.sale.status === 'completed';
  res.json(data);
}));

// RELATED TO CLASS PART: Catat | SALE (also changes Aredidon's PRODUCT stock). No exact class routine.
// A refund keeps the sale. This is NOT sp_void_sale, which deletes it.
// ---- changing a saved sale: Owner only, checked again inside each routine ------------------------
async function checkPin(pin) {
  const st = (await query('SELECT owner_pin_hash FROM store_settings WHERE id = 1')).rows[0];
  if (st.owner_pin_hash && (!/^\d{4}$/.test(pin) || !(await bcrypt.compare(pin, st.owner_pin_hash)))) {
    throw bad('Wrong owner PIN', { pin: 'Wrong PIN' });
  }
}
async function itemOfSale(client, saleId, itemId) {
  const r = await client.query('SELECT id FROM sale_items WHERE id = $1 AND sale_id = $2', [itemId, saleId]);
  if (!r.rows[0]) throw notFound('That item is not on this sale');
}

// CLASS PART: Catat | SALE | DELETE
// CALLS: sp_void_sale  (app version in db/07_catat_routines.sql)
// Void: removes the sale from history and returns its stock. Not the same as a refund.
router.post('/:id(\\d+)/void', can('sales.refund'), wrap(async (req, res) => {
  const id = parseInt(req.params.id, 10);
  await checkPin(typeof req.body.pin === 'string' ? req.body.pin : '');
  await tx(async (c) => {
    const s = (await c.query('SELECT sale_no, total FROM sales WHERE id = $1', [id])).rows[0];
    await routine('CALL sp_void_sale($1, $2)', [req.user.id, id], c);
    await audit(c, req.user.id, 'sale.void', 'sale', id, { sale_no: s.sale_no, total: s.total });
  });
  res.json({ ok: true });
}));

// CLASS PART: Catat | SALE_ITEM | UPDATE
// CALLS: sp_update_sale_item_qty (which calls sp_recalculate_sale_total)  (app version in db/07_catat_routines.sql)
router.put('/:id(\\d+)/items/:itemId(\\d+)', can('sales.refund'), wrap(async (req, res) => {
  const id = parseInt(req.params.id, 10);
  const itemId = parseInt(req.params.itemId, 10);
  const qty = int(req.body.qty, { min: 1, max: 1000, field: 'qty' });
  await tx(async (c) => {
    await itemOfSale(c, id, itemId);
    await routine('CALL sp_update_sale_item_qty($1, $2, 0, $3)', [itemId, qty, req.user.id], c);
    await audit(c, req.user.id, 'sale.item_qty', 'sale', id, { item: itemId, qty });
  });
  res.json({ ok: true });
}));

// CLASS PART: Catat | SALE_ITEM | DELETE
// CALLS: sp_remove_sale_item (which calls sp_recalculate_sale_total)  (app version in db/07_catat_routines.sql)
router.delete('/:id(\\d+)/items/:itemId(\\d+)', can('sales.refund'), wrap(async (req, res) => {
  const id = parseInt(req.params.id, 10);
  const itemId = parseInt(req.params.itemId, 10);
  await tx(async (c) => {
    await itemOfSale(c, id, itemId);
    await routine('CALL sp_remove_sale_item($1, 0, $2)', [itemId, req.user.id], c);
    await audit(c, req.user.id, 'sale.item_remove', 'sale', id, { item: itemId });
  });
  res.json({ ok: true });
}));

// Refund a whole sale: needs the permission, and the owner PIN when one is set.
router.post('/:id(\\d+)/refund', can('sales.refund'), wrap(async (req, res) => {
  const id = parseInt(req.params.id, 10);
  const reason = text(req.body.reason, { max: 200, required: true, field: 'reason' });
  const pin = typeof req.body.pin === 'string' ? req.body.pin : '';

  const st = (await query('SELECT owner_pin_hash FROM store_settings WHERE id = 1')).rows[0];
  if (st.owner_pin_hash) {
    if (!/^\d{4}$/.test(pin) || !(await bcrypt.compare(pin, st.owner_pin_hash))) {
      throw bad('Wrong owner PIN', { pin: 'Wrong PIN' });
    }
  }

  await tx(async (c) => {
    const s = (await c.query('SELECT id, sale_no, status, payment_method, total, customer_id FROM sales WHERE id = $1 FOR UPDATE', [id])).rows[0];
    if (!s) throw notFound('Sale not found');
    if (s.status === 'refunded') throw bad('This sale was already refunded');

    await c.query(
      `UPDATE sales SET status = 'refunded', refunded_by = $1, refunded_at = now(), refund_reason = $2 WHERE id = $3`,
      [req.user.id, reason, id]);

    const items = (await c.query('SELECT product_id, qty FROM sale_items WHERE sale_id = $1 AND product_id IS NOT NULL ORDER BY product_id', [id])).rows;
    for (const it of items) {
      await c.query('UPDATE products SET stock_qty = stock_qty + $1, updated_at = now() WHERE id = $2', [it.qty, it.product_id]);
      await c.query(
        `INSERT INTO stock_movements (product_id, user_id, kind, qty_change, ref_type, ref_id, note) VALUES ($1,$2,'refund',$3,'sale',$4,$5)`,
        [it.product_id, req.user.id, it.qty, id, `Refund of ${s.sale_no}`]);
    }
    // A refunded utang sale no longer counts as money the customer owes.
    if (s.payment_method === 'utang' && s.customer_id) {
      await c.query('UPDATE customers SET balance = GREATEST(balance - $1, 0) WHERE id = $2', [s.total, s.customer_id]);
    }
    await audit(c, req.user.id, 'sale.refund', 'sale', id, { sale_no: s.sale_no, total: s.total, reason });
  });
  res.json({ ok: true });
}));

module.exports = router;
