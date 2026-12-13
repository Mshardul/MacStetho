(() => {
  const NAMES = { processor: 'Processor', memory: 'Memory', disk: 'Disk', battery: 'Battery' };
  const network = { name: 'Network', value: '2.1 MB/s', state: 'none' };
  const rowsOf = (areas) => [...Object.entries(areas).map(([key, a]) => ({ name: NAMES[key], value: a.value, state: a.state })), network];
  const open = MS.button('Open MacStetho');
  const check = MS.button('Run checkup', 'ghost');

  const fine = MS.health('ok', 'ok', 'ok', 'ok');
  const some = MS.health('ok', 'warn', 'bad', 'ok');
  const many = MS.health('bad', 'bad', 'bad', 'ok');
  const unknown = MS.health('ok', 'ok', 'unknown', 'ok');

  /* The panel only reports. Every decision is taken inside the app. */
  const buttons = open + check;

  function panel({ areas, title, text, extra, actions = buttons, follows = true, grey = false, theme = 'dark' }) {
    const mood = MS.moodFor(areas, follows);
    return MS.desk({
      bar: MS.menuBar({ theme, grey, mood, open: true }),
      drop: MS.menuPanel({ mood, title, text, rows: rowsOf(areas), extra, buttons: actions }),
    });
  }
  const problem = (title, text) => `<div class="menu-problem"><b>${title}</b><small>${text}</small></div>`;

  const care = { areas: some, title: 'Your disk needs care', text: 'Checked 2 minutes ago.', extra: problem('28.6 GB can be cleared', 'With little risk. Review it in MacStetho.') };

  function alert({ areas, theme = 'dark', ...note }) {
    const mood = MS.moodFor(areas);
    return MS.desk({ bar: MS.menuBar({ mood, theme }), drop: MS.notification({ mood, theme, ...note }) });
  }
  const full = { areas: MS.health('ok', 'ok', 'bad', 'ok'), title: 'Disk almost full', text: '4 GB left. Saving files may start to fail.' };
  const stuck = { areas: MS.health('bad', 'ok', 'ok', 'ok'), title: 'Photo tool is stuck', text: '97% of the processor for 20 minutes. Your battery is draining.' };

  const busy = [
    { id: 'photo', name: 'Photo tool', note: 'stuck for 20 minutes', percent: 97, value: '97%', tone: 'bad' },
    { id: 'brave', name: 'Brave', note: '14 tabs', percent: 18, value: '18%', tone: 'ok' },
    { id: 'code', name: 'VS Code', note: '2 windows', percent: 9, value: '9%', tone: 'ok' },
  ];
  const photo = { title: 'Photo tool', risk: 'careful', why: 'It has used 97% of the processor for 20 minutes.', lose: 'Anything it has not saved is lost.', items: [['Memory', '1.2 GB'], ['Running since', '9:10']] };
  const clicked = () => MS.window({ active: 'processor', title: 'Processor: stuck at 97%', subtitle: 'Opened from a notification.', body: `<div class="split"><div class="split-left">${MS.usage(busy, 'photo')}</div>${MS.detail(photo, [MS.button('Quit')])}</div>` });

  const iconRow = (mood, label) => `<div class="icon-row"><span>${label}</span>${['dark', 'light'].map((theme) => [false, true].map((grey) => `<div class="icon-cell is-${theme}">${MS.menuIcon({ grey, mood, size: 22 })}${MS.menuIcon({ grey, mood, size: 66 })}</div>`).join('')).join('')}</div>`;
  const iconSheet = `<div class="icon-sheet"><div class="icon-row icon-heads"><span></span><span>Colour, dark bar</span><span>Grey, dark bar</span><span>Colour, light bar</span><span>Grey, light bar</span></div>${iconRow('content', 'All well: no dot')}${iconRow('worried', 'One or two problems')}${iconRow('pleading', 'Three or four')}${iconRow('puzzled', 'Could not check')}</div>`;

  MS.page('menubar', [
    { id: 'icon', name: 'Icon', views: [
      { name: 'Every state', note: 'True size on the left of each cell, three times larger beside it.', render: () => iconSheet },
      { name: 'In the bar, grey on light', note: 'Grey is the second option in Settings.', render: () => MS.desk({ bar: MS.menuBar({ theme: 'light', grey: true, mood: 'worried' }) }) },
    ] },
    { id: 'panel', name: 'Panel', views: [
      { name: 'All fine', note: 'The same four actions in every state.', render: () => panel({ areas: fine, title: 'All is well', text: 'Checked 2 minutes ago.', extra: problem('Nothing needs treating', 'I will say if that changes.') }) },
      { name: 'Something to treat', render: () => panel(care) },
      { name: 'Several problems', render: () => panel({ areas: many, title: 'Three things hurt', text: 'Checked just now.', extra: problem('Photo tool is stuck', '97% processor for 20 minutes.') }) },
      { name: 'Could not check', render: () => panel({ areas: unknown, title: 'I could not check your disk', text: 'Everything else looks fine.', extra: problem('No full disk access', 'Allow it in MacStetho and I can look.') }) },
      { name: 'Checking', render: () => panel({ areas: fine, title: 'Listening', text: 'You can keep working.', extra: `<div class="menu-problem"><b>Looking through your folders</b>${MS.progress(62, 290)}</div>`, actions: open + MS.button('Run checkup', 'ghost', true) }) },
      { name: 'Background monitoring off', note: 'Readings are live only while the panel is open. No history, no alerts.', render: () => panel({ areas: fine, title: 'All is well', text: 'Checked 3 days ago.', extra: problem('Monitoring is off', 'Turn it on in MacStetho.') }) },
      { name: 'Mood preference off', note: 'The face stays content. Words, values and the dot do not change.', render: () => MS.desk({ bar: MS.menuBar({ mood: 'worried', open: true }), drop: MS.menuPanel({ mood: 'content', title: care.title, text: care.text, rows: rowsOf(some), extra: care.extra, buttons }) }) },
    ] },
    { id: 'alerts', name: 'Alerts', views: [
      { name: 'Disk nearly full', note: 'A macOS notification. Only serious, lasting problems.', render: () => alert(full) },
      { name: 'App stuck', render: () => alert(stuck) },
      { name: 'Clicked', note: 'MacStetho opens at the problem. The decision is taken here.', render: clicked },
      { name: 'New startup item', render: () => alert({ areas: fine, title: 'Something new starts with your Mac', text: 'Photo tool added an updater that runs in the background.' }) },
      { name: 'Update ready', note: 'Auto-update is off, so it asks.', render: () => alert({ areas: fine, title: 'A new MacStetho is ready', text: 'Version 1.1. Click to install.' }) },
      { name: 'Light appearance', note: 'macOS picks the colours from the system setting.', render: () => alert({ ...full, theme: 'light' }) },
    ] },
  ]);
})();
