const db = require('../db');
const { HttpError, bad } = require('./http');

// Runs a stored routine and turns the errors it raises into API responses.
// Pass a transaction client as `runner` to make the call part of that transaction.
// Other errors (e.g. a duplicate key) are re-thrown unchanged for the route to handle.
async function routine(sql, params, runner = db) {
  try {
    return await runner.query(sql, params);
  } catch (err) {
    if (err.code === 'P0002') throw new HttpError(404, err.message);   // not found
    if (err.code === 'P0001') throw bad(err.message);                  // a rule said no
    if (err.code === '42501' && /^Access denied/.test(err.message)) throw new HttpError(403, err.message);
    throw err;
  }
}

module.exports = { routine };
