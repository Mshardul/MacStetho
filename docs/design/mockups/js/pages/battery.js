(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const worn = MS.health('ok', 'ok', 'ok', 'bad');
  const unsure = MS.health('ok', 'ok', 'ok', 'unknown');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView({ subtitle: 'Updated just now.', ...options });
  const energy = [
    { id: 'call', name: 'Video call', note: 'keeping the Mac awake now', percent: 72, value: 'High', tone: 'warn' },
    { id: 'browser', name: 'Browser', note: 'using energy now', percent: 41, value: 'Medium' },
    { id: 'editor', name: 'Editor', note: 'using energy now', percent: 22, value: 'Low' },
  ];
  const sleep = `<h3>Keeping the Mac awake</h3>${MS.facts([{ label: 'Video call', value: 'Mac and screen', tone: 'warn' }])}`;
  const devices = `<h3>Bluetooth devices</h3>${MS.facts([{ label: 'Mouse', value: '42%' }, { label: 'Keyboard', value: '78%' }, { label: 'Headphones', value: '15%, charge soon', tone: 'warn' }])}`;
  const tiles = (sick, limit) => MS.tiles([
    { label: 'Capacity', value: sick ? '71%' : '88%', note: 'of when new', tone: sick ? 'bad' : 'ok' },
    { label: 'Charge cycles', value: sick ? '1040' : '214', note: 'so far' },
    { label: 'Charge limit', value: limit.value, note: limit.note, tone: limit.tone || '' },
  ]);
  const batteryChart = (sick, today, empty) => empty
    ? MS.emptyHistory({ title: today ? 'Charge today' : 'Capacity', have: 1, yTicks: ['100%', '75%', '50%', '25%', '0%'] })
    : MS.history({
      title: today ? 'Charge today' : 'Capacity',
      ranges: ['Capacity', "Today's charge"],
      range: today ? "Today's charge" : 'Capacity',
      height: 60,
      tone: !today && sick ? 'bad' : 'ok',
      values: today ? [100, 96, 90, 84, 72, 66, 80, 80, 78, 72, 68, 64] : sick ? [88, 86, 84, 82, 80, 78, 77, 76, 74, 73, 72, 71] : [94, 94, 93, 92, 92, 91, 90, 90, 89, 89, 88, 88],
      from: today ? '07:00, 100%' : `A year ago, ${sick ? 88 : 94}%`,
      to: today ? 'Now, 64%' : `Now, ${sick ? 71 : 88}%`,
    });
  const lists = `${'<h3>Using the most energy</h3>'}${MS.usage(energy)}${sleep}${devices}`;
  const battery = ({ sick, today, right, limit, emptyChart, listsHtml } = {}) => view({
    active: 'battery',
    title: sick ? 'Battery: service recommended' : 'Battery: healthy',
    subtitle: 'On battery, 64% charged.',
    left: `${tiles(sick, limit || { value: '80%', note: 'set in macOS' })}${batteryChart(sick, today, emptyChart)}${listsHtml || lists}`,
    right: right || (sick
      ? bubble(worn, 'Your battery is worn', '<p>It holds <b>71%</b> of what it did when new, and macOS recommends service.</p><p>Nothing in MacStetho can repair a battery. A repair shop can replace it.</p>')
      : bubble(well, 'Battery is fine', '<p>It holds 88% of what it did when new.</p><p><b>Video call</b> is keeping your Mac from sleeping right now.</p>')),
  });
  const limiters = bubble(well, 'Two charge limiters', '<p><b>macOS and another app are both limiting the charge.</b> They can fight, and the battery may behave oddly.</p><p>Keep one and turn the other off.</p>');
  const healthFailed = (text) => view({
    active: 'battery',
    title: 'Battery: could not check',
    subtitle: 'Nothing was changed.',
    left: `${MS.tiles([{ label: 'Capacity', value: 'Could not check', note: 'of when new' }, { label: 'Charge cycles', value: 'Could not check', note: 'so far' }, { label: 'Charge limit', value: 'Could not check', note: '' }])}${lists}`,
    right: bubble(unsure, 'I could not check the battery', `<p>${text}</p><p>Nothing was changed.</p>`),
  });

  MS.page('battery', [
    { id: 'battery', name: 'Battery', views: [
      { name: 'Healthy', render: () => battery() },
      { name: 'Today\'s charge', note: 'The other side of the switch.', render: () => battery({ today: true }) },
      { name: 'Worn', note: 'No button: nothing in the app can fix this.', render: () => battery({ sick: true }) },
      { name: 'Two charge limiters', render: () => battery({ right: limiters }) },
      { name: 'Not checked yet', note: 'Live lists still show. Tiles wait for a checkup.', render: () => view({
        active: 'battery', title: 'Battery', subtitle: 'Not checked yet.',
        left: `${MS.tiles([{ label: 'Capacity', value: '—', note: 'Run a checkup' }, { label: 'Charge cycles', value: '—', note: 'Run a checkup' }, { label: 'Charge limit', value: '—', note: 'Run a checkup' }])}${lists}`,
        right: bubble(well, 'I have not checked the battery yet', '<p>Run a checkup and I will tell you how healthy it is. I can already see what is using energy now.</p>'),
      }) },
      { name: 'Could not check (permission)', render: () => healthFailed('I am not allowed to read the battery. Allow access, then check again.') },
      { name: 'Could not check (not read)', render: () => healthFailed('I could not read the battery. Try again.') },
      { name: 'No battery', render: () => view({
        active: 'battery', title: 'Battery: no built-in battery', subtitle: 'This Mac has no battery.',
        left: lists,
        right: bubble(well, 'This Mac has no battery', '<p>I can still see what is using energy, what is keeping it awake, and Bluetooth devices.</p>'),
      }) },
      { name: 'Charge limit unread', render: () => battery({ limit: { value: 'Could not check', note: '' } }) },
      { name: 'Optimized Battery Charging', render: () => battery({ limit: { value: 'Held', note: 'Held by Optimized Battery Charging' } }) },
      { name: 'No Bluetooth devices', render: () => battery({ listsHtml: `<h3>Using the most energy</h3>${MS.usage(energy)}${sleep}<h3>Bluetooth devices</h3><p>I found no Bluetooth device that reports a battery.</p>` }) },
      { name: 'Device percent not shown', render: () => battery({ listsHtml: `<h3>Using the most energy</h3>${MS.usage(energy)}${sleep}<h3>Bluetooth devices</h3>${MS.facts([{ label: 'Mouse', value: 'not shown' }])}` }) },
      { name: 'Two sleep holders', render: () => battery({ listsHtml: `<h3>Using the most energy</h3>${MS.usage(energy)}<h3>Keeping the Mac awake</h3>${MS.facts([{ label: 'Video call', value: 'Mac and screen', tone: 'warn' }, { label: 'Music', value: 'screen' }])}${devices}` }) },
      { name: 'Sleep finding', note: 'After 30 minutes the doctor treats Battery as needing attention.', render: () => battery({
        right: bubble(MS.health('ok', 'ok', 'ok', 'warn'), 'Something is keeping your Mac awake', '<p><b>Video call</b> has kept your Mac from sleeping for 30 minutes.</p>'),
      }) },
      { name: 'Too few graph points', render: () => battery({ emptyChart: true }) },
      { name: 'Live list unread', render: () => battery({ listsHtml: `<h3>Using the most energy</h3><p>I could not read which apps are using energy. Try again.</p>${sleep}${devices}` }) },
    ] },
  ]);
})();
