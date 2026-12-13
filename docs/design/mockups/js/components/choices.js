/* Rows you can tick or switch. rows: { id, name, note, value, on, fixed } */
MS.choices = (rows, { control = 'check', active = '' } = {}) =>
  `<div class="card choices">${rows.map((r) => `<div class="choice-row ${r.id === active ? 'is-active' : ''}">${control === 'check' ? MS.checkbox(r.on) : ''}<div class="u-grow"><b>${r.name}</b><small>${r.note}</small></div>${r.value ? `<span class="finding-size">${r.value}</span>` : ''}${control === 'toggle' ? (r.fixed ? '<span class="tag u-unknown">Needs password</span>' : MS.toggle(r.on)) : ''}</div>`).join('')}</div>`;
