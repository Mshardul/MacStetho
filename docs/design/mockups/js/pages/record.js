(() => {
  const fine = MS.health('ok', 'ok', 'ok', 'ok');
  const bubble = (areas, title, text, follows = true) => MS.advice({ mood: MS.moodFor(areas, follows), title, text });

  const view = (options) => MS.splitView({ ...options });
  const toggles = (rows) => MS.choices(rows, { control: 'toggle' });
  const plain = (rows) => MS.choices(rows, { control: 'none' });
  const act = (label) => MS.button(label, 'ghost');
  const two = (main, other = 'Not now') => MS.buttons(MS.button(main), MS.button(other, 'ghost'));

  /* Record */
  const RECORD = ['History', 'Health report'];
  const record = ({ section = 'History', title = 'Medical record', subtitle = '41.2 GB freed since October.', left, right, overlay }) => view({ active: 'record', title, subtitle, sections: RECORD, section, left, right, overlay });

  const past = [
    { id: 'r1', name: 'Uninstalled Racing game', note: 'today, 11.0 GB in the Trash', value: act('Put back') },
    { id: 'r2', name: 'Cleared old build folders', note: 'last week, 18.2 GB deleted, rebuilds by itself', value: '' },
    { id: 'r3', name: 'Removed used installers', note: '3 weeks ago, 4.1 GB in the Trash', value: act('Put back') },
    { id: 'r4', name: 'Switched off Photo tool updater', note: '3 weeks ago', value: act('Switch on') },
    { id: 'r5', name: 'Cleared Xcode build data', note: 'October, 6.3 GB deleted, rebuilds by itself', value: '' },
  ];
  const freed = MS.history({ title: 'Free space', values: [12, 10, 9, 31, 29, 30, 34, 33, 52, 50, 46, 58], tone: 'ok', from: 'October', to: 'today', range: 'All', ranges: ['1 month', '3 months', 'All'], height: 90 });
  const historyList = (rows, active) => `${freed}${MS.choices(rows, { control: 'none', active })}`;
  const recordNote = bubble(fine, 'What I have done', '<p>Every action is written here.</p><p>Anything still in the Trash can go back where it was.</p>');

  /* Health report */
  const names = (extra) => [
    { name: 'App names', note: 'Big IDE, Brave, VS Code, Docker and 5 more', on: true },
    { name: 'System process names', note: 'WindowServer and others', on: true },
    { name: 'Disk driver tool', note: 'not seen before, so not ticked', on: extra },
  ];
  const report = (withNew, gap) => `MacStetho health report
Ask: rank the fixes, give risk and how to undo each.
Say "not sure" where data is missing.

Machine      Apple M1, 8 GB
Processor    23% now, 31% average this week
Memory       4.1 of 8 GB used
Disk         ${gap ? 'could not check' : '15 GB free of 256'}
Battery      88% capacity, 214 cycles

Storage      apps 54 GB, developer files 41 GB,
             files not opened for 1 year 22 GB
Startup      5 items, 610 MB of memory
Big IDE      14.2 GB, opened yesterday
Brave        14 tabs, 2.4 GB, 3 extensions
VS Code      2 windows, 31 extensions, 2.1 GB
Docker       11.7 GB, 2 volumes${withNew ? '\nDisk driver tool   0.4 GB, system parts' : ''}

Not checked  ${gap ? 'disk (no full disk access)' : 'nothing'}
Ignored      3 findings`;
  const shareable = ({ withNew = false, gap = false, overlay } = {}) => record({
    section: 'Health report',
    title: 'Health report to share',
    subtitle: 'This is the exact text. File, folder, project, tab and site names are never in it.',
    overlay,
    left: `<pre class="card preview" tabindex="0">${report(withNew, gap)}</pre>`,
    right: `<aside class="side">${MS.choices(names(withNew))}<div class="side-actions">${MS.button('Copy')}${act('Save as text')}${MS.button('Full report instead', 'quiet')}</div></aside>`,
  });

  const field = (label, value) => `<label class="field"><span>${label}</span><span class="field-box">${value}</span></label>`;
  const askPassword = MS.dialog({ mood: 'overjoyed', title: 'Save the full report', text: 'It holds file, folder, project and tab names, so it is locked with a password. If you forget the password, save a new report.', extra: `${field('Password', '••••••••••')}${field('Again', '••••••••••')}`, buttons: two('Save') });

  /* Saved checkups: the first part of History. Private, encrypted, only readable by the user. */
  const checkups = [
    { id: 'c1', name: 'Today, 00:06', note: 'Processor 18% busiest, memory 6.0 of 8 GB, swap 6.0 GB', value: '' },
    { id: 'c2', name: 'Yesterday, 18:40', note: 'Processor 22% busiest, memory 5.8 of 8 GB, swap 4.9 GB', value: '' },
    { id: 'c3', name: '2 days ago, 09:12', note: 'Processor 31% busiest, memory 5.1 of 8 GB, swap 3.1 GB', value: '' },
  ];
  /* The doctor speaks in the right panel. "Keep history" is a switch in Settings, General, not here. */
  const memoryAxis = ['8 GB', '6 GB', '4 GB', '2 GB', '0'];
  const days = ['Mon 09:00', 'Mon 21:00', 'Tue 09:00', 'Tue 21:00', 'Wed 09:00', 'Now'];
  const chartTitle = 'Memory used, from saved checkups';
  const graph = MS.history({ title: chartTitle, values: [64, 72, 75], tone: 'ok', yTicks: memoryAxis, xTicks: days, range: 'All', ranges: ['1 week', '1 month', 'All'] });
  const noGraph = (have) => MS.emptyHistory({ title: chartTitle, have, yTicks: memoryAxis, ranges: ['1 week', '1 month', 'All'], range: 'All' });
  const noGraphBecause = (text) => MS.history({ title: chartTitle, yTicks: memoryAxis, ranges: ['1 week', '1 month', 'All'], range: 'All', empty: `<b>${text}</b>` });
  const list = (rows) => MS.choices(rows, { control: 'none' });
  const clear = act('Clear history');
  const doctor = (mood, title, text, buttons = '') => MS.advice({ mood, title, text, buttons });
  const kept = '3 checkups over 3 days, 0.1 MB kept.';
  const savedRecord = (options) => record({ title: 'Medical record', subtitle: kept, ...options });
  const askClear = MS.dialog({ mood: 'attentive', title: 'Clear history?', text: 'This deletes all saved checkups on this Mac, including any set-aside history files. Nothing else is deleted.', buttons: two('Clear', 'Keep it') });

  MS.page('record', [
    { id: 'checkups', name: 'Saved checkups', views: [
      { name: 'List and graph', note: 'Values on the left, times along the bottom, one line of numbers per checkup. The doctor explains on the right.', render: () => savedRecord({ left: `${graph}${list(checkups)}`, right: doctor('content', 'What I keep', '<p>The numbers of each checkup, so I can show how things change.</p><p>Encrypted, readable only by you, left out of backups when macOS allows.</p>', clear) }) },
      { name: 'Not enough points', note: 'The message sits over the empty chart.', render: () => savedRecord({ subtitle: '2 checkups, 0.1 MB kept.', left: `${noGraph(2)}${list(checkups.slice(0, 2))}`, right: doctor('content', 'Just a start', '<p>Two checkups are saved.</p><p>Run one more and I will draw the line.</p>', clear) }) },
      { name: 'Nothing saved yet', note: 'History is on. No checkup yet.', render: () => savedRecord({ subtitle: 'Nothing has been saved yet.', left: noGraph(0), right: doctor('content', 'I have not saved anything yet', '<p>Run a checkup and I will keep its numbers here, so I can show how things change.</p>', MS.button('Run checkup')) }) },
      { name: 'History off', note: 'Different from nothing saved. Old checkups stay until cleared. The switch is in Settings.', render: () => savedRecord({ left: `${graph}${list(checkups)}`, right: doctor('content', 'History is off', '<p>I am not saving new checkups. What I saved before stays.</p><p>Turn it on in Settings, General.</p>', clear) }) },
      { name: 'Not available right now', note: 'Keychain locked or refused. Nothing was changed.', render: () => savedRecord({ subtitle: 'Nothing was changed.', left: noGraphBecause('I cannot draw this right now.'), right: doctor('puzzled', 'I cannot open my notes', '<p>The Keychain is locked. I will try again at the next checkup.</p><p>Nothing was changed.</p>') }) },
      { name: 'Older history could not be read', note: 'The old file was kept. A new history started.', render: () => savedRecord({ subtitle: '1 checkup, 0.1 MB kept.', left: `${noGraph(1)}${list(checkups.slice(0, 1))}`, right: doctor('puzzled', 'I could not read my older notes', '<p>I kept the old file and started a new history. Nothing was deleted.</p>', clear) }) },
      { name: 'Paused until cleared', note: 'Three older histories were already set aside. Nothing is deleted without a click.', render: () => savedRecord({ subtitle: 'Nothing is being saved.', left: noGraphBecause('I am not saving right now.'), right: doctor('puzzled', 'I paused my notes', '<p>I could not read my history again, and I already set three older ones aside.</p><p>I left this one alone. Clear history to start again.</p>', clear) }) },
      { name: 'Saving stopped', note: 'One checkup alone is bigger than the size limit.', render: () => savedRecord({ left: `${graph}${list(checkups)}`, right: doctor('puzzled', 'I stopped saving', '<p>One checkup is bigger than the size limit in the settings file, so I cannot save more.</p>', clear) }) },
      { name: 'Asking to clear', note: 'Says exactly what is deleted.', render: () => savedRecord({ left: `${graph}${list(checkups)}`, right: doctor('content', 'What I keep', '<p>The numbers of each checkup, so I can show how things change.</p>', clear), overlay: askClear }) },
      { name: 'Cleared', note: 'Back to nothing saved.', render: () => savedRecord({ subtitle: 'Cleared just now.', left: noGraph(0), right: doctor('content', 'History cleared', '<p>All saved checkups on this Mac are gone, including any set-aside files.</p><p>I will start again at the next checkup.</p>') }) },
    ] },
    { id: 'record', name: 'History: actions (later)', views: [
      { name: 'History', note: 'Later: needs the first cleanup.', render: () => record({ left: historyList(past), right: recordNote }) },
      { name: 'Put back', render: () => record({ left: historyList(past.map((r) => (r.id === 'r3' ? { ...r, note: '3 weeks ago, put back just now', value: '' } : r)), 'r3'), right: MS.advice({ mood: 'overjoyed', title: 'Back where it was', text: '<p>The two installers are in Downloads again.</p>' }) }) },
      { name: 'Trash already emptied', render: () => record({ left: historyList(past.map((r) => (r.id === 'r3' ? { ...r, note: '3 weeks ago, Trash emptied since', value: '' } : r)), 'r3'), right: bubble(fine, 'Gone for good', '<p>Those installers left the Trash, so I cannot put them back.</p>') }) },
      { name: 'Nothing yet', render: () => MS.window({ active: 'record', title: 'Medical record', subtitle: 'Nothing has been done yet.', body: `${MS.segments(RECORD, 'History')}${MS.empty({ title: 'A clean sheet', text: 'Whatever I clear, switch off or uninstall for you is written here.' })}` }) },
    ] },
    { id: 'report', name: 'Health report', views: [
      { name: 'Preview', note: 'Saved as plain text, for an AI or another person.', render: () => shareable() },
      { name: 'Name added', note: 'The choice is remembered.', render: () => shareable({ withNew: true }) },
      { name: 'With a gap', note: 'What could not be checked is said.', render: () => shareable({ gap: true }) },
      { name: 'Full report', note: 'Saved as a password-protected disk image.', render: () => shareable({ overlay: askPassword }) },
    ] },
  ]);
})();
