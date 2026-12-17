/* Parts for watching the Mac: history chart, per-app list, number tiles. */

/* values are 0 to 100 */
MS.history = ({ title, values, tone, from, to, range = '1 hour', ranges = ['1 hour', '1 day', '1 week'], height = 92 }) =>
  `<div class="card card-pad history"><div class="history-head"><h3>${title}</h3>${MS.segments(ranges, range)}</div>${MS.chart(values, tone, 606, height)}<div class="chart-foot"><span>${from}</span><span>${to}</span></div></div>`;

/* rows: { id, name, note, percent, value, tone } */
MS.usage = (rows, active = '') =>
  `<div class="card usage">${rows.map((r) => `<div class="usage-row ${r.id === active ? 'is-active' : ''}"><div><b>${r.name}</b><small>${r.note}</small></div>${MS.progress(r.percent, 170, r.tone || 'ok')}<span class="finding-size">${r.value}</span></div>`).join('')}</div>`;

/* short facts on one line: { label, value, tone } */
MS.facts = (facts) =>
  `<div class="card facts">${facts.map((f) => `<span><span class="u-mute">${f.label}</span> <b class="${f.tone ? `u-${f.tone}` : ''}">${f.value}</b></span>`).join('')}</div>`;

/* Stands in for the history chart while there is no history: one card, no graph. */
MS.trendsNote = () =>
  '<div class="card trends-note"><b>Trends need a few days of notes.</b><span class="u-mute">Until then I show what is happening now.</span></div>';

/* One process picked, point in time only, no actions. f: { title, tag, tone, why, note, items } */
MS.processDetail = (f) =>
  `<aside class="card detail"><h2>${f.title}</h2>${f.tag ? `<div class="u-mt-2"><span class="tag u-${f.tone || 'unknown'}">${f.tag}</span></div>` : ''}<p class="u-mute">${f.why}</p>${f.note ? `<p>${f.note}</p>` : ''}${MS.lines(f.items)}</aside>`;

/* tiles: { label, value, note, tone } */
MS.tiles = (tiles) =>
  `<div class="tiles">${tiles.map((t) => `<div class="card tile"><span class="u-mute u-small">${t.label}</span><b class="${t.tone ? `u-${t.tone}` : ''}">${t.value}</b><span class="u-mute u-small">${t.note}</span></div>`).join('')}</div>`;
