/* The menu bar: the small front-facing dog, the bar it sits in, the panel under it and the notifications.
   The small dog is drawn on a 64 x 52 grid, separately from the large doctor. */
(() => {
  const EAR = 'M22 9C13 8 9 18 9 28C9 33 6 36 9 39C11 39 12 38 13 36C13 40 16 42 19 40C22 36 24 18 22 9Z';
  const BODY = 'M19 30C13 34 11 44 13 49Q16 52 20 50Q23 53 27 50H37Q41 53 44 50Q48 52 51 49C53 44 51 34 45 30Z';
  const HEAD = 'M32 7C43 7 48 15 48 23C48 28 46 31 49 33C45 36 41 34 40 33C38 37 34 38 32 36C30 38 26 37 24 33C23 34 19 36 15 33C18 31 16 28 16 23C16 15 21 7 32 7Z';
  const KNOT = 'M28 9C24 6 24 2 28 2C29 -1 35 -1 36 2C40 2 40 6 36 9Z';
  const BOW = 'M32 9C29 5 23 4 23 8C23 12 25 14 32 11C39 14 41 12 41 8C41 4 35 5 32 9Z';
  const TUBE = ['M20 34C18 48 28 49 32 49C38 49 40 45 42 40', 'M44 34C45 37 44 39 42 40', 'M42 40C45 40 45 42 45 44'];

  const path = (d, cls) => `<path class="${cls}" d="${d}"/>`;
  const circle = (x, y, r, cls) => `<circle class="${cls}" cx="${x}" cy="${y}" r="${r}"/>`;
  const mirrored = (shape) => `<g transform="matrix(-1 0 0 1 64 0)">${shape}</g>`;

  /* One drawing. The grey version is the same shapes, recoloured in the stylesheet. */
  const drawing = () => {
    const eye = (x) => circle(x, 22, 3.4, 'mi-ink') + circle(x - 1.2, 20.8, 1.2, 'mi-glint');
    return path(BODY, 'mi-coat') + path('M26 43v8M38 43v8', 'mi-line') + path(HEAD, 'mi-coat')
      + path(EAR, 'mi-fur') + mirrored(path(EAR, 'mi-fur')) + path(KNOT, 'mi-coat') + path(BOW, 'mi-bow')
      + eye(25.5) + eye(38.5) + `<ellipse class="mi-ink" cx="32" cy="28" rx="3.6" ry="2.7"/>`
      + path('M32 30v2M26 33.5q3 1 6-1.5q3 2.5 6 1.5', 'mi-line')
      + TUBE.map((d) => path(d, 'mi-tube-edge')).join('') + TUBE.map((d) => path(d, 'mi-tube')).join('')
      + circle(45, 45, 5, 'mi-disc') + circle(45, 45, 2.2, 'mi-glint') + circle(32, 49, 2, 'mi-disc');
  };

  /* No dot when all is well. */
  const DOTS = { worried: 'is-warn', pleading: 'is-bad', puzzled: 'is-unknown' };

  MS.menuIcon = ({ grey = false, mood = 'content', size = 22 } = {}) => {
    const dot = DOTS[mood] ? circle(9, 48, 7, `mi-dot ${DOTS[mood]}`) : '';
    return `<svg class="menu-icon ${grey ? 'is-grey' : ''}" width="${(size * 62) / 58}" height="${size}" viewBox="1 -2 62 58" role="img" aria-label="MacStetho, ${MS.moodNames[mood]}">${drawing()}${dot}</svg>`;
  };

  MS.menuBar = ({ theme = 'dark', grey = false, mood = 'content', open = false } = {}) =>
    `<div class="menubar is-${theme}"><b>Finder</b><span>File</span><span>Edit</span><span>View</span><span class="u-grow"></span><span class="menubar-item ${open ? 'is-open' : ''}">${MS.menuIcon({ grey, mood })}</span><span>82%</span><span>Sat 1:45</span></div>`;

  MS.desk = ({ bar, drop = '', overlay = '' }) => `<section class="desk">${bar}<div class="desk-drop">${drop}</div>${overlay}</section>`;

  /* rows: { name, value, state } where state is ok, warn, bad, unknown or none (a reading with no verdict). */
  MS.menuPanel = ({ mood, title, text, rows, extra = '', buttons }) =>
    `<div class="menu-panel"><div class="menu-head">${MS.doctor(mood, 84)}<div><h2>${title}</h2><p>${text}</p></div></div><div class="menu-rows">${rows.map((r) => `<div class="menu-row"><i class="state-dot is-${r.state}"></i><span class="u-grow">${r.name}</span><b>${r.value}</b></div>`).join('')}</div>${extra}<div class="menu-actions">${buttons}</div><div class="menu-links">${MS.button('Settings', 'quiet')}${MS.button('Quit MacStetho', 'quiet')}</div></div>`;

  /* A macOS notification. The system draws it; the app gives the words and the doctor's picture. */
  MS.notification = ({ mood, title, text, theme = 'dark' }) =>
    `<div class="notif is-${theme}" role="alert"><span class="notif-icon">${MS.doctor('content', 34)}</span><div class="u-grow"><div class="notif-top"><b>${title}</b><span>now</span></div><p>${text}</p></div><span class="notif-thumb">${MS.doctor(mood, 44)}</span></div>`;
})();
