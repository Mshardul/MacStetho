(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const unsure = MS.health('ok', 'ok', 'ok', 'unknown');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const worried = (title, text) => MS.advice({ mood: 'worried', title, text });
  const puzzled = (title, text) => MS.advice({ mood: 'puzzled', title, text });
  const reread = MS.button('Read again', 'ghost');
  const view = (options) => MS.splitView({ action: reread, ...options });
  const show = [MS.button('Show in Processes', 'quiet')];
  const heading = '<h3>Using the network today</h3>';
  const privacy = '<p>I only count bytes and show addresses. I never look up who they belong to, and nothing leaves this Mac.</p>';
  const trafficAxis = ['4 MB/s', '3 MB/s', '2 MB/s', '1 MB/s', '0'];
  const days = ['Mon 09:00', 'Mon 21:00', 'Tue 09:00', 'Tue 21:00', 'Wed 09:00', 'Now'];
  const week = { range: '1 week', ranges: ['1 day', '1 week', 'All'] };
  const trafficLine = [8, 12, 40, 72, 35, 18, 22, 64, 58, 30, 24, 28];
  const graph = (empty) => empty
    ? MS.emptyHistory({ title: 'Traffic, from saved checkups', have: 1, yTicks: trafficAxis })
    : MS.history({ title: 'Traffic, from saved checkups', values: trafficLine, tone: 'ok', yTicks: trafficAxis, xTicks: days, ...week });
  const list = (rows, active = '') => `${heading}${MS.usage(rows, active)}`;

  const apps = [
    { id: 'browser', name: 'Browser', note: 'today', percent: 90, value: '1.8 GB' },
    { id: 'sync', name: 'Cloud sync', note: 'uploading now', percent: 60, value: '1.2 GB' },
    { id: 'call', name: 'Video call', note: 'today', percent: 20, value: '410 MB' },
    { id: 'chat', name: 'Chat', note: 'today', percent: 4, value: '60 MB' },
  ];
  const leftoverApps = [
    { id: 'browser', name: 'Browser', note: 'today', percent: 90, value: '1.8 GB' },
    { id: 'sync', name: 'Cloud sync', note: 'uploading now', percent: 60, value: '1.2 GB' },
    { id: 'photo', name: 'Photo tool', note: 'about 80 MB while open, about 560 MB while closed', percent: 32, value: '640 MB', tone: 'warn' },
    { id: 'call', name: 'Video call', note: 'today', percent: 20, value: '410 MB' },
    { id: 'chat', name: 'Chat', note: 'today', percent: 4, value: '60 MB' },
  ];
  const splitApps = leftoverApps.map((row) => (row.id === 'photo' ? { ...row, tone: undefined } : row));
  const incompleteApps = [
    { id: 'browser', name: 'Browser', note: 'today', percent: 90, value: '620 MB' },
    { id: 'sync', name: 'Cloud sync', note: 'uploading now', percent: 48, value: '330 MB' },
    { id: 'call', name: 'Video call', note: 'today', percent: 18, value: '120 MB' },
    { id: 'chat', name: 'Chat', note: 'today', percent: 6, value: '40 MB' },
  ];

  const browserDetail = {
    title: 'Browser',
    why: 'This app used the network today.',
    items: [
      ['Belongs to', 'Browser'],
      ['Bytes today', '1.8 GB'],
      ['Sent', '120 MB'],
      ['Received', '1.7 GB'],
      ['Connection 1', '203.0.113.24:443'],
      ['Connection 2', '198.51.100.7:443'],
    ],
    links: show,
  };
  const photoDetail = {
    title: 'Photo tool',
    tag: 'Left behind',
    tone: 'warn',
    why: 'Photo tool updater downloaded while Photo tool was closed.',
    note: 'About 560 MB of today\'s 640 MB was while the app was closed.',
    items: [
      ['Belongs to', 'Photo tool, closed'],
      ['Bytes today', '640 MB'],
      ['While open', 'about 80 MB'],
      ['While closed', 'about 560 MB'],
      ['Sent', '12 MB'],
      ['Received', '628 MB'],
      ['Connection 1', '203.0.113.24:443'],
    ],
    links: show,
  };
  const unreadDetail = {
    ...browserDetail,
    items: [
      ['Belongs to', 'Browser'],
      ['Bytes today', '1.8 GB'],
      ['Sent', '120 MB'],
      ['Received', '1.7 GB'],
      ['Connections', 'not shown'],
    ],
  };
  const quietDetail = {
    title: 'Chat',
    why: 'This app used the network today.',
    items: [
      ['Belongs to', 'Chat'],
      ['Bytes today', '60 MB'],
      ['Sent', '18 MB'],
      ['Received', '42 MB'],
      ['Connections', 'No connection right now.'],
    ],
    links: show,
  };

  const healthyAdvice = bubble(well, 'Who used the network', `<p><b>Browser</b> used the most today.</p>${privacy}`);
  const page = ({ title = 'Network: 2.4 MB/s down, 0.8 MB/s up', subtitle = '4.1 GB today.', rows = apps, active = '', right, emptyChart = false, extraLeft = '' } = {}) => view({
    active: 'network',
    title,
    subtitle,
    left: `${extraLeft}${graph(emptyChart)}${list(rows, active)}`,
    right: right || healthyAdvice,
  });
  const couldNot = (reason) => view({
    active: 'network',
    title: 'Network: could not check',
    subtitle: 'Nothing was changed.',
    left: `${MS.button('Check again')}${graph(false)}${heading}<p>Could not check. ${reason}</p>`,
    right: puzzled('I could not check the network', `<p>${reason}</p><p>Nothing was changed.</p>`),
  });

  MS.page('network', [
    { id: 'network', name: 'Network', views: [
      { name: 'Per app', note: 'Owning apps ranked by bytes today. No Quit.', render: () => page() },
      { name: 'App picked', note: 'Addresses only, no internet lookups. Show in Processes, no Quit.', render: () => page({ active: 'browser', right: MS.processDetail(browserDetail) }) },
      { name: 'Not checked yet', note: 'Live rate, day list and connections still show. Check now sits in the left column.', render: () => view({
        active: 'network',
        title: 'Network: 2.4 MB/s down, 0.8 MB/s up',
        subtitle: '4.1 GB today.',
        left: `${MS.button('Check now')}${graph(true)}${list(apps)}`,
        right: bubble(well, 'I have not checked the network yet', `<p>Run a checkup and I will judge what I see. I can already show who used the network today.</p>${privacy}`),
      }) },
      { name: 'Incomplete day', note: 'The subtitle says the day is incomplete. The list still ranks what was recorded.', render: () => page({
        subtitle: '1.2 GB today so far. This day\'s count is incomplete.', rows: incompleteApps,
        right: bubble(well, 'Who used the network', `<p><b>Browser</b> used the most of what I recorded today.</p><p>This day's count is incomplete.</p>${privacy}`),
      }) },
      { name: 'Leftover finding', note: 'The row uses the warn tone and shows about how much was while the app was closed.', render: () => page({
        rows: leftoverApps,
        right: worried('A helper kept using the network', '<p><b>Photo tool updater</b> downloaded 640 MB today. About 560 MB of that was while Photo tool was closed.</p><p>Click it to see more. You can quit it by hand in Activity Monitor.</p>'),
      }) },
      { name: 'Leftover picked', note: 'The open and closed split, with about on the closed portion. No Quit.', render: () => page({
        rows: leftoverApps, active: 'photo', right: MS.processDetail(photoDetail),
      }) },
      { name: 'Open and closed split', note: 'A row whose app was closed for part of the day, without a leftover finding.', render: () => page({ rows: splitApps }) },
      { name: 'No traffic today', note: 'The list heading stays. The empty sentence is the recorded fact.', render: () => view({
        active: 'network',
        title: 'Network: 0.0 MB/s down, 0.0 MB/s up',
        subtitle: '0 bytes today.',
        left: `${graph(false)}${heading}<p>I have recorded no network use today.</p>`,
        right: bubble(well, 'No network use today', `<p>I have recorded no network use today.</p>${privacy}`),
      }) },
      { name: 'Could not check (permission)', note: 'Split page stays. The list says so. Connections have no row to pick.', render: () => couldNot('I am not allowed to read network traffic. Allow access, then check again.') },
      { name: 'Could not check (not read)', note: 'The other reason from the fixed set.', render: () => couldNot('I could not read network traffic. Try again.') },
      { name: 'Connections unread', note: 'The detail panel says so. The rest of the page still shows.', render: () => page({ active: 'browser', right: MS.processDetail(unreadDetail) }) },
      { name: 'No connection right now', render: () => page({ active: 'chat', right: MS.processDetail(quietDetail) }) },
      { name: 'Graph with too few points', note: 'The empty chart says how many more points it needs.', render: () => page({ emptyChart: true }) },
      { name: 'Monitoring off', note: 'The incomplete-day page. The doctor also says monitoring is off.', render: () => page({
        subtitle: '1.2 GB today so far. This day\'s count is incomplete.', rows: incompleteApps,
        right: bubble(well, 'Who used the network', `<p><b>Browser</b> used the most of what I recorded today.</p><p>Monitoring is off, so this day's count may be incomplete.</p>${privacy}`),
      }) },
    ] },
  ]);
})();
