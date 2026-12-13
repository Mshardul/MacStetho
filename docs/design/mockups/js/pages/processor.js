(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const busy = MS.health('bad', 'ok', 'ok', 'ok');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView({ subtitle: 'Updated just now.', ...options });
  const quit = MS.button('Quit');
  const force = MS.button('Force quit', 'ghost');

  /* Processor */
  const calmLine = [22, 18, 30, 24, 20, 26, 21, 19, 28, 23, 22, 23];
  const stuckLine = [24, 22, 30, 62, 94, 97, 96, 98, 97, 96, 97, 97];
  const calmApps = [
    { id: 'browser', name: 'Browser', note: '14 tabs', percent: 9, value: '9%' },
    { id: 'editor', name: 'Editor', note: '2 windows', percent: 6, value: '6%' },
    { id: 'chat', name: 'Chat', note: 'in the background', percent: 3, value: '3%' },
    { id: 'ws', name: 'WindowServer', note: 'part of macOS', percent: 3, value: '3%' },
    { id: 'sync', name: 'Cloud sync', note: 'up to date', percent: 2, value: '2%' },
  ];
  const stuckApps = [{ id: 'helper', name: 'Photo tool helper', note: 'high for 40 minutes, app is closed', percent: 97, value: '97%', tone: 'bad' }, ...calmApps.slice(0, 4)];
  const helper = { title: 'Photo tool helper', risk: 'careful', why: 'A part of Photo tool that kept running after you closed the app. It has used a full core for 40 minutes.', lose: 'Quitting is usually harmless here. If Photo tool was still saving something, that work may be lost.', items: [['Belongs to', 'Photo tool'], ['Running since', '09:12'], ['Processor', '97%']] };
  const system = { title: 'WindowServer', why: 'Part of macOS. It draws everything on your screen.', lose: 'It cannot be quit from MacStetho. It gets busier with more windows and displays.', items: [['Belongs to', 'macOS'], ['Processor', '3%']] };
  const processor = ({ stuck, active = '', right, overlay } = {}) => view({
    active: 'processor',
    title: stuck ? 'Processor: stuck at 97%' : 'Processor: calm at 23%',
    overlay,
    left: `${MS.history({ title: 'Processor use', values: stuck ? stuckLine : calmLine, tone: stuck ? 'bad' : 'ok', from: '1 hour ago', to: 'Now' })}${MS.usage(stuck ? stuckApps : calmApps, active)}`,
    right: right || (stuck
      ? bubble(busy, 'One thing is stuck', '<p><b>Photo tool helper</b> has used a full core for 40 minutes, though Photo tool is closed.</p><p>This drains the battery and warms the Mac.</p><p>Click it to see more.</p>')
      : bubble(well, 'All quiet', '<p>Nothing has stayed high in the last hour.</p><p>Short bursts are normal and I do not count them.</p>')),
  });

  MS.page('processor', [
    { id: 'processor', name: 'Processor', views: [
      { name: 'Calm', render: () => processor() },
      { name: 'Something stuck', render: () => processor({ stuck: true }) },
      { name: 'App picked', note: 'Why it is high, what quitting costs, and the two ways to stop it.', render: () => processor({ stuck: true, active: 'helper', right: MS.detail(helper, [quit, force]) }) },
      { name: 'Part of macOS picked', note: 'No quit buttons.', render: () => processor({ active: 'ws', right: MS.detail(system) }) },
      { name: 'First day, no history', render: () => processor({ right: bubble(well, 'I have just started watching', '<p>Trends need a few days of notes.</p><p>Until then I show what is happening now.</p>') }) },
    ] },
  ]);
})();
