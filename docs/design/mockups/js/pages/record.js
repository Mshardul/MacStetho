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

  MS.page('record', [
    { id: 'record', name: 'History', views: [
      { name: 'History', render: () => record({ left: historyList(past), right: recordNote }) },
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
