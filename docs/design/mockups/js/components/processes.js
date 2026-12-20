/* Parts for the Processes page: search box, grouped list, flat table, port rows. Each returns markup; none styles anything. */

/* text is what was typed. An empty box shows the hint. */
MS.searchBox = (text = '', hint = 'Search by name or app') =>
  `<div class="search"><svg class="icon" width="16" height="16" viewBox="0 0 24 24"><path d="M10 4a6 6 0 1 0 0 12 6 6 0 0 0 0-12zM15 15l5 5"/></svg>${text ? `<span>${text}</span>` : `<span class="u-mute">${hint}</span>`}</div>`;

/* The list with nothing in it, and why. */
MS.emptyList = (text) => `<div class="card plist plist-empty"><span class="u-mute">${text}</span></div>`;

/* A header row for a list. cols are the column names; sorted is the one it is sorted by. */
MS.listHead = (cols, sorted) =>
  `<div class="plist-head">${cols.map((c) => `<span class="${c === sorted ? 'is-sorted' : ''}">${c}${c === sorted ? ' ↓' : ''}</span>`).join('')}</div>`;

/* groups: { id, name, note, count, processor, memory, open, children: rows, more }
   rows: { id, name, note, processor, memory }. A missing figure is the text 'not shown', never 0. */
MS.processGroups = (groups, active = '') => {
  const child = (r) => `<div class="prow is-child ${r.id === active ? 'is-active' : ''}"><div><b>${r.name}</b><small>${r.note}</small></div><span>${r.processor}</span><span>${r.memory}</span></div>`;
  const group = (g) => `<div class="prow is-group ${g.id === active ? 'is-active' : ''}"><div><b><span class="caret">${g.open ? '▾' : '▸'}</span>${g.name}</b><small>${g.note}</small></div><span>${g.processor}</span><span>${g.memory}</span></div>${g.open ? g.children.map(child).join('') : ''}${g.open && g.more ? `<div class="prow is-child is-more"><span class="u-mute u-small">${g.more}</span></div>` : ''}`;
  return `<div class="card plist plist-groups">${MS.listHead(['Name', 'Processor', 'Memory'], 'Memory')}${groups.map(group).join('')}</div>`;
};

/* rows: { id, name, note, processor, memory, since } */
MS.processTable = (rows, active = '', sorted = 'Name') =>
  `<div class="card plist plist-table">${MS.listHead(['Name', 'Processor', 'Memory', 'Running since'], sorted)}${rows.map((r) => `<div class="prow ${r.id === active ? 'is-active' : ''}"><div><b>${r.name}</b><small>${r.note}</small></div><span>${r.processor}</span><span>${r.memory}</span><span class="u-mute">${r.since}</span></div>`).join('')}</div>`;

/* rows: { id, port, name, note, since } */
MS.portRows = (rows, active = '') =>
  `<div class="card plist plist-ports">${MS.listHead(['Port', 'Process', 'Running since'], 'Port')}${rows.map((r) => `<div class="prow ${r.id === active ? 'is-active' : ''}"><b class="port">${r.port}</b><div><b>${r.name}</b><small>${r.note}</small></div><span class="u-mute">${r.since}</span></div>`).join('')}</div>`;
