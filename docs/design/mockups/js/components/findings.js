/* Findings: the list, one finding's explanation, and the total. */
MS.findingRow = (f, { selected = false, active = false } = {}) =>
  `<div class="finding ${active ? 'is-active' : ''}">${MS.checkbox(selected)}<div><b>${f.title}${f.opens ? '<span class="finding-open">Look inside ›</span>' : ''}</b><small>${f.short}</small></div><span class="finding-size">${f.size.toFixed(1)} GB</span>${MS.riskTag(f.risk)}</div>`;

MS.findingList = (findings, selected, active, compact = false) =>
  `<div class="card finding-list ${compact ? 'is-compact' : ''}">${findings.map((f) => MS.findingRow(f, { selected: selected.includes(f.id), active: f.id === active })).join('')}</div>`;

/* Main actions share one line; the two helpers are plain links under a rule. */
MS.panelActions = (actions, finder = true) =>
  `<div class="acts">${actions.length ? `<div class="act-pair">${actions.join('')}</div>` : ''}<div class="act-links">${finder ? MS.button('Show in Finder', 'quiet') : ''}${MS.button('Ignore this', 'quiet')}</div></div>`;

MS.detail = (f, actions = []) => (!f
  ? ''
  : `<aside class="card detail"><h2>${f.title}</h2><div class="u-mt-2">${f.risk ? MS.riskTag(f.risk) : '<span class="tag u-unknown">Cannot be quit</span>'}</div><p class="u-mute">${f.why}</p><p>${f.lose}</p>${MS.lines(f.items)}${f.risk ? MS.panelActions(actions, !f.noFinder) : ''}</aside>`);

/* The doctor with a bubble above. The bubble takes the height left and scrolls when the words do not fit. */
MS.advice = ({ mood, title, text, buttons = '' }) =>
  `<aside class="advice"><div class="bubble"><div class="bubble-scroll" tabindex="0"><h2>${title}</h2>${text}</div>${buttons ? `<div class="bubble-actions">${buttons}</div>` : ''}</div>${MS.doctor(mood, 150)}</aside>`;

MS.summary = ({ label, figure, button }) =>
  `<div class="card summary"><div><div class="u-mute u-small">${label}</div><div class="summary-figure">${figure}</div></div>${button}</div>`;
