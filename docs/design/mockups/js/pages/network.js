(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView({ subtitle: 'Updated just now.', ...options });
  const quit = MS.button('Quit');
  const force = MS.button('Force quit', 'ghost');

  /* Network */
  const netApps = [
    { id: 'browser', name: 'Browser', note: 'today', percent: 90, value: '1.8 GB' },
    { id: 'sync', name: 'Cloud sync', note: 'uploading now', percent: 60, value: '1.2 GB' },
    { id: 'updater', name: 'Photo tool updater', note: 'downloaded while the app was closed', percent: 32, value: '640 MB', tone: 'warn' },
    { id: 'call', name: 'Video call', note: 'today', percent: 20, value: '410 MB' },
    { id: 'chat', name: 'Chat', note: 'today', percent: 4, value: '60 MB' },
  ];
  const updater = { title: 'Photo tool updater', risk: 'careful', why: 'It runs on its own and downloaded 640 MB today while Photo tool was closed.', lose: 'An update in progress stops and may start again later.', items: [['Connection 1', '203.0.113.24:443'], ['Connection 2', '198.51.100.7:443'], ['Sent', '12 MB'], ['Received', '628 MB']] };
  const network = ({ active = '', right } = {}) => view({
    active: 'network',
    title: 'Network: 2.4 MB/s down, 0.8 MB/s up',
    subtitle: '4.1 GB today.',
    left: `${MS.history({ title: 'Traffic', values: [8, 12, 40, 72, 35, 18, 22, 64, 58, 30, 24, 28], tone: 'ok', from: '1 hour ago', to: 'Now' })}${MS.usage(netApps, active)}`,
    right: right || bubble(well, 'Who used the network', '<p><b>Browser</b> used the most today.</p><p>I only count bytes and show addresses. I never look up who they belong to, and nothing leaves this Mac.</p>'),
  });

  MS.page('network', [
    { id: 'network', name: 'Network', views: [
      { name: 'Per app', render: () => network() },
      { name: 'App picked', note: 'Addresses only, no internet lookups.', render: () => network({ active: 'updater', right: MS.detail(updater, [quit, force]) }) },
    ] },
  ]);
})();
