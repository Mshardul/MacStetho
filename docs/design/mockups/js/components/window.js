/* The app window: side rail, page title, body, optional dialog on top. */
MS.iconNames = { home: 'Scan', treat: 'Treat', processor: 'Processor', memory: 'Memory', processes: 'Processes', disk: 'Disk', battery: 'Battery', network: 'Network', apps: 'Apps', startup: 'Startup', record: 'Record', preferences: 'Settings', about: 'About', tick: 'Tick' };

/* Three groups from the top (check up, hardware, software); the app's own items stay at the bottom. */
MS.rail = (active) => {
  const item = (i) => `<span class="rail-item ${i === active ? 'is-on' : ''}">${MS.icon(i, 20)}${MS.iconNames[i]}</span>`;
  const group = (items) => items.map(item).join('');
  const top = [['home', 'treat'], ['processor', 'memory', 'processes', 'disk', 'battery', 'network'], ['apps', 'startup']];
  return `<nav class="rail">${top.map(group).join('<i class="rail-line"></i>')}<div class="rail-end">${group(['record', 'preferences', 'about'])}</div></nav>`;
};

MS.window = ({ active, title, subtitle = '', action = '', body, overlay = '' }) =>
  `<section class="window">${MS.rail(active)}<div class="window-main"><div class="window-head"><div><h1>MacStetho</h1><h2>${title}</h2><p class="u-mute">${subtitle}</p></div>${action}</div>${body}</div>${overlay}</section>`;

/* The window in two columns: the content on the left, the doctor or a detail panel on the right. */
MS.splitView = ({ sections, section, left, right, ...frame }) =>
  MS.window({ ...frame, body: `${sections ? MS.segments(sections, section) : ''}<div class="split"><div class="split-left">${left}</div>${right}</div>` });

MS.empty = ({ mood = 'content', title, text, buttons = '' }) =>
  `<div class="empty">${MS.doctor(mood, 220)}<h2>${title}</h2><p>${text}</p><div class="empty-actions">${buttons}</div></div>`;
