(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const worn = MS.health('ok', 'ok', 'ok', 'bad');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView({ subtitle: 'Updated just now.', ...options });
  /* Battery */
  const energy = [
    { id: 'call', name: 'Video call', note: 'keeping the Mac awake now', percent: 72, value: 'High', tone: 'warn' },
    { id: 'browser', name: 'Browser', note: 'last 24 hours', percent: 41, value: 'Medium' },
    { id: 'editor', name: 'Editor', note: 'last 24 hours', percent: 22, value: 'Low' },
  ];
  const devices = `<h3>Bluetooth devices</h3>${MS.facts([{ label: 'Mouse', value: '42%' }, { label: 'Keyboard', value: '78%' }, { label: 'Headphones', value: '15%, charge soon', tone: 'warn' }])}`;
  const batteryChart = (sick, today) => MS.history({
    title: today ? 'Charge today' : 'Capacity',
    ranges: ['Capacity', "Today's charge"],
    range: today ? "Today's charge" : 'Capacity',
    height: 60,
    tone: !today && sick ? 'bad' : 'ok',
    values: today ? [100, 96, 90, 84, 72, 66, 80, 80, 78, 72, 68, 64] : sick ? [88, 86, 84, 82, 80, 78, 77, 76, 74, 73, 72, 71] : [94, 94, 93, 92, 92, 91, 90, 90, 89, 89, 88, 88],
    from: today ? '07:00, 100%' : `A year ago, ${sick ? 88 : 94}%`,
    to: today ? 'Now, 64%' : `Now, ${sick ? 71 : 88}%`,
  });
  const battery = ({ sick, today, right } = {}) => view({
    active: 'battery',
    title: sick ? 'Battery: service recommended' : 'Battery: healthy',
    subtitle: 'On battery, 64% charged.',
    left: `${MS.tiles([
      { label: 'Capacity', value: sick ? '71%' : '88%', note: 'of when new', tone: sick ? 'bad' : 'ok' },
      { label: 'Charge cycles', value: sick ? '1040' : '214', note: 'so far', tone: sick ? 'warn' : '' },
      { label: 'Charge limit', value: '80%', note: 'set in macOS' },
    ])}${batteryChart(sick, today)}<h3>Using the most energy</h3>${MS.usage(energy)}${devices}`,
    right: right || (sick
      ? bubble(worn, 'Your battery is worn', '<p>It holds <b>71%</b> of what it did when new, and macOS recommends service.</p><p>Nothing in MacStetho can repair a battery. A repair shop can replace it.</p>')
      : bubble(well, 'Battery is fine', '<p>It holds 88% of what it did when new.</p><p><b>Video call</b> is keeping your Mac from sleeping right now.</p>')),
  });
  const limiters = bubble(well, 'Two charge limiters', '<p><b>macOS and another app are both limiting the charge.</b> They can fight, and the battery may behave oddly.</p><p>Keep one and turn the other off.</p>');

  MS.page('battery', [
    { id: 'battery', name: 'Battery', views: [
      { name: 'Healthy', render: () => battery() },
      { name: 'Today\'s charge', note: 'The other side of the switch.', render: () => battery({ today: true }) },
      { name: 'Worn', note: 'No button: nothing in the app can fix this.', render: () => battery({ sick: true }) },
      { name: 'Two charge limiters', render: () => battery({ right: limiters }) },
    ] },
  ]);
})();
