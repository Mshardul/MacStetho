(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const full = MS.health('ok', 'bad', 'ok', 'ok');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView({ subtitle: 'Updated just now.', ...options });
  const quit = MS.button('Quit');
  const force = MS.button('Force quit', 'ghost');

  /* Memory */
  const memoryApps = [
    { id: 'browser', name: 'Browser', note: '14 tabs', percent: 30, value: '2.4 GB', tone: 'warn' },
    { id: 'editor', name: 'Editor', note: '2 windows, 31 extensions', percent: 20, value: '1.6 GB' },
    { id: 'server', name: 'Dev server, demo-app', note: 'idle for 3 days, still growing', percent: 14, value: '1.1 GB', tone: 'bad' },
    { id: 'docker', name: 'Docker', note: '2 containers running', percent: 12, value: '1.0 GB' },
    { id: 'mac', name: 'macOS', note: 'cannot be quit', percent: 16, value: '1.3 GB' },
  ];
  const server = { title: 'Dev server, demo-app', risk: 'careful', why: 'Started 3 days ago from a terminal. Nothing has asked it for anything since, and it grew by 700 MB.', lose: 'It stops serving. Start it again from the project when you need it.', items: [['Memory now', '1.1 GB'], ['3 days ago', '0.4 GB'], ['Port', '3000']] };
  const memory = ({ active = '', right, overlay } = {}) => view({
    active: 'memory',
    title: 'Memory: swapping heavily',
    subtitle: '7.4 of 8 GB used, 3.1 GB moved to disk.',
    overlay,
    left: `${MS.history({ title: 'Memory pressure', values: [46, 50, 55, 58, 66, 70, 74, 82, 85, 88, 90, 92], tone: 'bad', from: '1 hour ago', to: 'Now' })}${MS.usage(memoryApps, active)}`,
    right: right || bubble(full, 'Memory is full', '<p>Your Mac is using the disk as extra memory, which makes everything slow. The disk is already tight.</p><p><b>The dev server</b> idle for 3 days is the easiest 1.1 GB to get back.</p>'),
  });

  const quitDialog = MS.dialog({ mood: 'overjoyed', title: 'Quit the dev server?', text: 'This frees about 1.1 GB. Anything it has not saved is lost.', extra: MS.lines([['Dev server, demo-app', '1.1 GB']]), buttons: MS.buttons(MS.button('Quit'), MS.button('Not now', 'ghost')) });
  const forceDialog = MS.dialog({ mood: 'attentive', title: 'It did not quit. Force quit?', text: 'Force quit stops it at once, without a chance to save.', buttons: MS.buttons(MS.button('Force quit', 'danger'), MS.button('Leave it running', 'ghost')) });

  MS.page('memory', [
    { id: 'memory', name: 'Readings', views: [
      { name: 'Full', render: () => memory() },
      { name: 'Forgotten server picked', render: () => memory({ active: 'server', right: MS.detail(server, [quit, force]) }) },
    ] },
    { id: 'quitting', name: 'Quitting', views: [
      { name: 'Quit', note: 'Careful level: one confirmation.', render: () => memory({ active: 'server', right: MS.detail(server, [quit, force]), overlay: quitDialog }) },
      { name: 'Would not quit', render: () => memory({ active: 'server', right: MS.detail(server, [quit, force]), overlay: forceDialog }) },
      { name: 'Quit done', render: () => MS.window({ active: 'memory', title: 'Memory: 6.3 of 8 GB used', subtitle: 'Written to your record.', body: MS.empty({ mood: 'overjoyed', title: '1.1 GB given back', text: 'The dev server has stopped. Start it from the project when you need it again.', buttons: MS.buttons(MS.button('Done'), MS.button('See record', 'quiet')) }) }) },
    ] },
  ]);
})();
