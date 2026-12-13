/* Parts for looking at the disk: section switch, map, legend, growth rows, stacked bar.
   kind says what can be done with something: safe, careful, own, system, unknown. */
MS.kinds = { safe: 'Rebuilds itself', careful: 'Comes back with effort', own: 'Your files', system: 'macOS keeps this', unknown: 'Not recognised' };

MS.segments = (names, on) => `<div class="segments">${names.map((n) => `<span class="segment ${n === on ? 'is-on' : ''}">${n}</span>`).join('')}</div>`;

MS.legend = (kinds) => `<div class="legend">${kinds.map((k) => `<span class="legend-item">${MS.swatch(k)}${MS.kinds[k]}</span>`).join('')}</div>`;
MS.swatch = (kind) => `<svg width="12" height="12" viewBox="0 0 12 12"><rect class="tm-${kind}" x="1" y="1" width="10" height="10" rx="3"/></svg>`;

/* Squarified layout: tiles stay close to square so they can be read and clicked. */
MS.squarify = (items, width, height) => {
  const scale = (width * height) / items.reduce((sum, i) => sum + i.size, 0);
  const queue = [...items].sort((a, b) => b.size - a.size).map((i) => ({ ...i, area: i.size * scale }));
  const out = [];
  let x = 0; let y = 0; let w = width; let h = height;
  const worst = (row, side) => {
    const total = row.reduce((s, i) => s + i.area, 0);
    return Math.max(...row.map((i) => Math.max((side * side * i.area) / (total * total), (total * total) / (side * side * i.area))));
  };
  while (queue.length) {
    const side = Math.min(w, h);
    const row = [queue.shift()];
    while (queue.length && worst([...row, queue[0]], side) <= worst(row, side)) row.push(queue.shift());
    const thick = row.reduce((s, i) => s + i.area, 0) / side;
    let offset = 0;
    row.forEach((i) => {
      const length = i.area / thick;
      out.push(w >= h ? { ...i, x, y: y + offset, w: thick, h: length } : { ...i, x: x + offset, y, w: length, h: thick });
      offset += length;
    });
    if (w >= h) { x += thick; w -= thick; } else { y += thick; h -= thick; }
  }
  return out;
};

MS.treemap = (items, { width = 650, height = 460, active = '' } = {}) => {
  const tiles = MS.squarify(items, width, height).map((t) => {
    const roomy = t.w > 84 && t.h > 46;
    const fits = Math.floor((t.w - 20) / 7.2);
    const name = t.name.length > fits ? `${t.name.slice(0, fits - 1).trim()}…` : t.name;
    const label = roomy
      ? `<text class="tm-name" x="${t.x + 11}" y="${t.y + 23}">${name}</text><text class="tm-size" x="${t.x + 11}" y="${t.y + 41}">${t.size.toFixed(1)} GB</text>`
      : '';
    return `<g class="tm-tile ${t.name === active ? 'is-active' : ''}"><title>${t.name}, ${t.size.toFixed(1)} GB</title><rect class="tm-${t.kind}" x="${t.x + 2}" y="${t.y + 2}" width="${Math.max(t.w - 4, 1)}" height="${Math.max(t.h - 4, 1)}" rx="8"/>${label}</g>`;
  }).join('');
  return `<svg class="treemap" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">${tiles}</svg>`;
};

/* A map with a part that could not be read: that block says so and asks. */
MS.lockedMap = (items, { width = 650, height = 460 } = {}) => {
  const tile = MS.squarify(items, width, height).find((t) => t.kind === 'unknown');
  const x = tile.x + tile.w / 2; const y = tile.y + tile.h / 2;
  const ask = `<rect class="gap-cover" x="${tile.x + 3}" y="${tile.y + 3}" width="${tile.w - 6}" height="${tile.h - 6}" rx="8"/><path class="gap-icon" d="M${x - 15} ${y - 62}h30v24h-30zM${x - 9} ${y - 62}v-8a9 9 0 0 1 18 0v8"/><text class="gap-title" x="${x}" y="${y - 8}" text-anchor="middle">${tile.size} GB I cannot see</text><text class="tm-size" x="${x}" y="${y + 16}" text-anchor="middle">Your files are closed to me.</text><g class="map-action"><rect x="${x - 66}" y="${y + 34}" width="132" height="36" rx="9"/><text x="${x}" y="${y + 57}" text-anchor="middle">Allow access</text></g>`;
  return MS.treemap(items, { width, height }).replace('</svg>', `${ask}</svg>`);
};

/* rows: { name, from, to } in GB, largest growth first */
MS.growth = (rows) => {
  const most = Math.max(...rows.map((r) => r.to - r.from));
  return `<div class="card growth">${rows.map((r) => `<div class="growth-row"><b>${r.name}</b><span class="u-mute u-small">${r.from} to ${r.to} GB</span>${MS.progress(((r.to - r.from) / most) * 100, 220, 'warn')}<span class="finding-size">+${(r.to - r.from).toFixed(1)} GB</span></div>`).join('')}</div>`;
};

/* parts: { name, size, kind, text } */
MS.stack = (parts, width = 610) => {
  const total = parts.reduce((sum, p) => sum + p.size, 0);
  let x = 0;
  const bars = parts.map((p) => {
    const w = (p.size / total) * width;
    const bar = `<rect class="tm-${p.kind}" x="${x + 1}" y="1" width="${w - 2}" height="26" rx="5"><title>${p.name}</title></rect>`;
    x += w;
    return bar;
  }).join('');
  const rows = parts.map((p) => `<div class="stack-row">${MS.swatch(p.kind)}<div><b>${p.name}</b><small>${p.text}</small></div><span class="finding-size">${p.size.toFixed(1)} GB</span></div>`).join('');
  return `<div class="card card-pad stack"><svg width="${width}" height="28" viewBox="0 0 ${width} 28">${bars}</svg><div class="u-mt-3">${rows}</div></div>`;
};

MS.diskScreen = ({ section = 'Map', left, right, overlay = '', title = 'Disk: 15 GB free of 256', subtitle = 'Checked 2 minutes ago.', action = MS.button('Check again', 'ghost') }) =>
  MS.window({ active: 'disk', title, subtitle, action, overlay, body: `${MS.segments(['Map', 'Large and old', 'What grew', 'System Data'], section)}<div class="split"><div class="split-left">${left}</div>${right}</div>` });
