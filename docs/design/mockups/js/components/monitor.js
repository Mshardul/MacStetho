/* Parts for watching the Mac: history chart, per-app list, number tiles. */

/* values are 0 to 100 of the top value. With yTicks (top to bottom) the chart gets a value axis and one grid line
   for each. xTicks are the times along the bottom: the app shows about one for every 90 px of width, so a wide
   window shows more. empty is a message drawn over a chart that has no line. */
MS.history = ({ title, values = [], tone = 'ok', from, to, yTicks, xTicks, empty = '', range = '1 hour', ranges = ['1 hour', '1 day', '1 week'], height = 92 }) => {
  const head = `<div class="history-head"><h3>${title}</h3>${MS.segments(ranges, range)}</div>`;
  if (!yTicks) {
    return `<div class="card card-pad history">${head}${MS.chart(values, tone, 606, height)}<div class="chart-foot"><span>${from}</span><span>${to}</span></div></div>`;
  }
  const span = (t) => `<span>${t}</span>`;
  const foot = (xTicks || []).length ? `<div class="chart-foot">${xTicks.map(span).join('')}</div>` : '';
  const over = empty ? `<div class="chart-empty">${empty}</div>` : '';
  return `<div class="card card-pad history">${head}<div class="chart-plot"><div class="chart-y${empty ? ' is-empty' : ''}">${yTicks.map(span).join('')}</div><div class="chart-body${empty ? ' is-empty' : ''}">${MS.chart(values, tone, 520, height, yTicks.length)}${over}</div>${foot}</div></div>`;
};

/* The same chart with nothing drawn yet, and why. */
MS.emptyHistory = ({ title, have, yTicks, need = 3, ranges = ['1 day', '1 week', 'All'], range = '1 week' }) =>
  MS.history({ title, yTicks, ranges, range, empty: `<b>I need at least ${need} checkups to draw this.</b><span class="u-mute">I have ${have}.</span>` });

/* rows: { id, name, note, percent, value, tone } */
MS.usage = (rows, active = '') =>
  `<div class="card usage">${rows.map((r) => `<div class="usage-row ${r.id === active ? 'is-active' : ''}"><div><b>${r.name}</b><small>${r.note}</small></div>${MS.progress(r.percent, 170, r.tone || 'ok')}<span class="finding-size">${r.value}</span></div>`).join('')}</div>`;

/* short facts on one line: { label, value, tone } */
MS.facts = (facts) =>
  `<div class="card facts">${facts.map((f) => `<span><span class="u-mute">${f.label}</span> <b class="${f.tone ? `u-${f.tone}` : ''}">${f.value}</b></span>`).join('')}</div>`;

/* Stands in for the history chart while there is no history: one card, no graph. */
MS.trendsNote = (head = 'Trends need a few days of notes.', rest = 'Until then I show what is happening now.') =>
  `<div class="card trends-note"><b>${head}</b><span class="u-mute">${rest}</span></div>`;

/* One process picked, point in time only, no actions that change anything. f: { title, tag, tone, why, note, items,
   extra, links }. extra is more markup under the lines. links are quiet buttons that only move to another page. */
MS.processDetail = (f) =>
  `<aside class="card detail"><h2>${f.title}</h2>${f.tag ? `<div class="u-mt-2"><span class="tag u-${f.tone || 'unknown'}">${f.tag}</span></div>` : ''}<p class="u-mute">${f.why}</p>${f.note ? `<p>${f.note}</p>` : ''}${MS.lines(f.items)}${f.extra || ''}${f.links ? `<div class="acts"><div class="act-links is-end">${f.links.join('')}</div></div>` : ''}</aside>`;

/* tiles: { label, value, note, tone } */
MS.tiles = (tiles) =>
  `<div class="tiles">${tiles.map((t) => `<div class="card tile"><span class="u-mute u-small">${t.label}</span><b class="${t.tone ? `u-${t.tone}` : ''}">${t.value}</b><span class="u-mute u-small">${t.note}</span></div>`).join('')}</div>`;
