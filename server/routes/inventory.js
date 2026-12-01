const express = require('express');
const { query } = require('../db');
const { HttpError, wrap, bad, int, oneOf, toCsv } = require('../lib/http');
const { can } = require('../middleware/auth');
const { audit } = require('../lib/audit');

const router = express.Router();

// Items at or below their reorder level, with how fast they sell and a suggested order size.
const ALERTS_SQL = `
  WITH sold AS (
    SELECT si.product_id, sum(si.qty)::numeric / 14 AS per_day
    FROM sale_items si JOIN sales s ON s.id = si.sale_id
    WHERE s.status = 'completed' AND s.created_at >= now() - interval '14 days'
    GROUP BY si.product_id
  ), last_restock AS (
    SELECT DISTINCT ON (product_id) product_id, received_on, quantity, unit_cost
    FROM restocks ORDER BY product_id, received_on DESC, id DESC
  )
  SELECT p.id, p.name, p.description, p.stock_qty, p.reorder_level, p.unit, p.cost, p.price,
         c.name AS category, s.id AS supplier_id, s.name AS supplier,
         CASE WHEN p.stock_qty = 0 THEN 'out' ELSE 'low' END AS stock_status,
         round(COALESCE(sold.per_day, 0), 1) AS per_day,
         CASE WHEN COALESCE(sold.per_day, 0) > 0 THEN floor(p.stock_qty / sold.per_day)::int END AS days_left,
         -- order enough for about a week of selling, and never less than twice the reorder level
         GREATEST(ceil(COALESCE(sold.per_day, 0) * 7)::int - p.stock_qty, p.reorder_level * 2 - p.stock_qty, 1) AS suggested_qty,
         lr.received_on AS last_restocked, lr.unit_cost AS last_unit_cost
  FROM products p
  LEFT JOIN categories c ON c.id = p.category_id
  LEFT JOIN suppliers s ON s.id = p.supplier_id
  LEFT JOIN sold ON sold.product_id = p.id
  LEFT JOIN last_restock lr ON lr.product_id = p.id
  WHERE p.is_active AND p.stock_qty <= p.reorder_level`;

// No exact class routine: this "needs attention" list is worked out from product stock.
// It is NOT fn_view_inventory_alerts (see /alert-records below).
router.get('/alerts', can('inventory.view'), wrap(async (req, res) => {
  const status = req.query.status;
  const filter = status === 'out' ? `AND p.stock_qty = 0` : status === 'low' ? `AND p.stock_qty > 0` : '';
  const { rows } = await query(`${ALERTS_SQL} ${filter} ORDER BY (p.stock_qty = 0) DESC, days_left NULLS LAST, lower(p.name)`);
  const sum = await query(
    `SELECT count(*) FILTER (WHERE stock_qty = 0)::int AS out,
            count(*) FILTER (WHERE stock_qty > 0 AND stock_qty <= reorder_level)::int AS low,
            count(*)::int AS total,
            COALESCE(sum(stock_qty * cost), 0) AS stock_value
     FROM products WHERE is_active`);
  res.json({ items: rows, summary: sum.rows[0] });
}));

router.get('/analytics', can('analytics.store'), wrap(async (req, res) => {
  const { rows } = await query('SELECT analytics_inventory() AS data');
  res.json(rows[0].data);
}));

// Restock order grouped by supplier, as CSV the owner can send or print.
router.get('/restock-order.csv', can('inventory.restock'), wrap(async (req, res) => {
  const { rows } = await query(`${ALERTS_SQL} ORDER BY s.name NULLS LAST, lower(p.name)`);
  const csv = toCsv(
    ['Supplier', 'Product', 'Description', 'In stock', 'Reorder level', 'Suggested qty', 'Last unit cost'],
    rows.map((r) => [r.supplier || 'No supplier', r.name, r.description, r.stock_qty, r.reorder_level, r.suggested_qty, r.last_unit_cost ?? r.cost])
  );
  res.set({ 'Content-Type': 'text/csv; charset=utf-8', 'Content-Disposition': 'attachment; filename="restock-order.csv"' });
  res.send(csv);
}));

router.get('/restocks', can('inventory.view'), wrap(async (req, res) => {
  const { rows } = await query(
    `SELECT r.id, r.quantity, r.unit_cost, r.quantity * r.unit_cost AS total_cost, r.invoice_no, r.received_on,
            p.id AS product_id, p.name AS product, s.name AS supplier, u.full_name AS by
     FROM restocks r JOIN products p ON p.id = r.product_id
     LEFT JOIN suppliers s ON s.id = r.supplier_id LEFT JOIN users u ON u.id = r.user_id
     ORDER BY r.received_on DESC, r.id DESC LIMIT 20`);
  res.json({ restocks: rows });
}));

// ---- low-stock alert records ---------------------------------------------------------------
// inventory_alert is only reached through the stored routines in db/05_inventory_alerts.sql,
// which hold the rules. These routes pass the request on and turn their errors into responses.
async function routine(sql, params) {
  try {
    return await query(sql, params);
  } catch (err) {
    if (err.code === 'P0002') throw new HttpError(404, err.message);   // not found
    if (err.code === 'P0001') throw bad(err.message);                  // a rule said no
    if (err.code === '42501' && /^Access denied/.test(err.message)) throw new HttpError(403, err.message);
    throw err;
  }
}
const alertId = (req) => int(req.params.id, { min: 1, max: 2147483647, field: 'alert_id' });

// CLASS PART: Sasutil | INVENTORY_ALERT | READ
// CALLED (adapted version): fn_view_inventory_alerts  (db/05_inventory_alerts.sql)
router.get('/alert-records', can('inventory.view'), wrap(async (req, res) => {
  const status = oneOf(req.query.status, ['OPEN', 'RESOLVED'], { field: 'status', fallback: null });
  const { rows } = await routine('SELECT * FROM fn_view_inventory_alerts($1)', [status]);
  res.json({ alerts: rows });
}));

// CLASS PART: Sasutil | INVENTORY_ALERT | CREATE
// CALLED (adapted version): sp_raise_inventory_alert  (db/05_inventory_alerts.sql)
router.post('/alert-records', can('inventory.restock'), wrap(async (req, res) => {
  const productId = int(req.body.product_id, { min: 1, max: 2147483647, field: 'product_id' });
  const { rows } = await routine('CALL sp_raise_inventory_alert($1, NULL)', [productId]);
  const id = rows[0].p_alert_id;
  await audit(null, req.user.id, 'alert.raise', 'inventory_alert', id, { product_id: productId });
  res.status(201).json({ alert_id: id });
}));

// CLASS PART: Sasutil | INVENTORY_ALERT | UPDATE
// CALLED (adapted version): sp_resolve_inventory_alert  (db/05_inventory_alerts.sql)
router.post('/alert-records/:id(\\d+)/resolve', can('inventory.restock'), wrap(async (req, res) => {
  const id = alertId(req);
  const force = req.body.force === true;
  if (force && req.user.role !== 'owner') throw new HttpError(403, 'Only the owner can close an alert while stock is still low');
  await routine('CALL sp_resolve_inventory_alert($1, $2)', [id, force]);
  await audit(null, req.user.id, 'alert.resolve', 'inventory_alert', id, { force });
  res.json({ ok: true });
}));

// CLASS PART: Sasutil | INVENTORY_ALERT | DELETE
// CALLED (adapted version): sp_delete_inventory_alert  (db/05_inventory_alerts.sql)
// The routine itself checks that the person is an active Owner.
router.delete('/alert-records/:id(\\d+)', can('inventory.view'), wrap(async (req, res) => {
  const id = alertId(req);
  await routine('CALL sp_delete_inventory_alert($1, $2)', [req.user.id, id]);
  await audit(null, req.user.id, 'alert.delete', 'inventory_alert', id);
  res.json({ ok: true });
}));

module.exports = router;
