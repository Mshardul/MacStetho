/* Small parts used everywhere. Each returns markup; none of them styles anything. */
MS.iconPaths = {
  home: 'M3 12h4l2.5-6 5 12 2.5-6h4',
  treat: 'M7 3h10v18H7zM10 8h4M10 12h4M10 16h2',
  processor: 'M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4',
  memory: 'M3 7h18v10H3zM7 11v2M12 11v2M17 11v2',
  processes: 'M4 6h16M4 12h16M4 18h10M18 16l2 2-2 2',
  disk: 'M4 6c0-4 16-4 16 0s-16 4-16 0v12c0 4 16 4 16 0V6',
  battery: 'M3 8h15v8H3zM21 11v2',
  network: 'M8 5v14M4 9l4-4 4 4M16 19V5M12 15l4 4 4-4',
  apps: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z',
  startup: 'M12 3v9M7 7a8 8 0 1 0 10 0',
  record: 'M12 4a8 8 0 1 1-8 8M4 4v5h5M12 8v4l3 2',
  about: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 11v5.5M12 7.5v.5',
  preferences: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4v6M9 14v6',
  tick: 'M5 12l5 5 9-10',
};

MS.icon = (name, size = 21) => `<svg class="icon" width="${size}" height="${size}" viewBox="0 0 24 24"><path d="${MS.iconPaths[name]}"/></svg>`;

MS.button = (label, kind = 'primary', disabled = false) => `<button class="btn btn-${kind}" ${disabled ? 'disabled' : ''}>${label}</button>`;
MS.buttons = (...items) => `<div class="btn-row">${items.join('')}</div>`;

MS.risk = {
  safe: { label: 'Safe', tone: 'ok' },
  careful: { label: 'Careful', tone: 'warn' },
  risky: { label: 'Risky', tone: 'bad' },
};
MS.riskTag = (risk) => `<span class="tag u-${MS.risk[risk].tone}">${MS.risk[risk].label}</span>`;

MS.checkbox = (on) => `<span class="check ${on ? 'is-on' : ''}">${on ? MS.icon('tick', 13) : ''}</span>`;
MS.toggle = (on) => `<span class="toggle ${on ? 'is-on' : ''}"></span>`;

MS.speech = (title, text, buttons = '') => `<div class="speech"><h3>${title}</h3><p>${text}</p>${buttons}</div>`;
MS.notice = (text, tone = '') => `<div class="notice ${tone ? `is-${tone}` : ''}">${text}</div>`;
MS.lines = (rows) => `<div class="lines">${rows.map(([a, b]) => `<div class="line"><span>${a}</span><span>${b}</span></div>`).join('')}</div>`;

/* values are 0 to 100, higher is drawn higher */
MS.chart = (values, tone, width = 300, height = 96, lines = 3) => {
  const step = values.length > 1 ? width / (values.length - 1) : 0;
  const points = values.map((v, i) => `${(i * step).toFixed(1)},${(height - 4 - (v / 100) * (height - 8)).toFixed(1)}`).join(' ');
  const grid = Array.from({ length: lines }, (_, i) => `M0 ${(1 + (i * (height - 2)) / (lines - 1)).toFixed(1)}H${width}`).join('');
  const line = values.length ? `<polyline class="chart-line is-${tone}" points="${points}"/>` : '';
  return `<svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}"><path class="chart-grid" d="${grid}"/>${line}</svg>`;
};
MS.chartCard = ({ title, values, tone, from, to }) => `<div class="card card-pad"><h3>${title}</h3><div class="u-mt-3">${MS.chart(values, tone)}</div><div class="chart-foot"><span>${from}</span><span>${to}</span></div></div>`;

MS.progress = (percent, width = 450, tone = 'ok') => `<svg width="${width}" height="10" viewBox="0 0 ${width} 10"><rect class="bar-track" width="${width}" height="10" rx="5"/><rect class="bar-fill is-${tone}" width="${(width * percent) / 100}" height="10" rx="5"/></svg>`;
