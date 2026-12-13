(() => {
  const fine = MS.health('ok', 'ok', 'ok', 'ok');
  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView(options);

  /* Startup */
  const starters = [
    { id: 'sync', name: 'Cloud sync', note: 'opens at login', on: true },
    { id: 'updater', name: 'Photo tool updater', note: 'runs in the background, part of Photo tool', on: true },
    { id: 'chat', name: 'Chat', note: 'opens at login', on: true },
    { id: 'helper', name: 'Printer helper', note: 'runs in the background, its app was removed', on: true },
    { id: 'driver', name: 'Disk driver service', note: 'starts with the Mac, for all users', on: true, fixed: true },
  ];
  const off = starters.map((s) => (s.id === 'updater' ? { ...s, on: false } : s));
  const updater = { title: 'Photo tool updater', risk: 'careful', why: 'Starts with your Mac and checks for updates, even when Photo tool is closed. It downloaded 640 MB today.', lose: 'Photo tool stops updating by itself. You can switch this back on any time.', items: [['Belongs to', 'Photo tool'], ['Memory', '80 MB']] };
  const driver = { title: 'Disk driver service', risk: 'careful', why: 'Starts with the Mac for every user.', lose: 'Changing it needs your password. To switch it off, open System Settings, then General, then Login Items.', items: [['Belongs to', 'Disk driver tool'], ['Applies to', 'All users']] };
  const startup = ({ rows = starters, active = '', right, overlay } = {}) => view({
    active: 'startup',
    overlay,
    title: 'Startup: 5 things start with your Mac',
    subtitle: 'They use 610 MB of memory together.',
    left: MS.choices(rows, { control: 'toggle', active }),
    right: right || bubble(fine, 'What starts on its own', '<p>Each of these runs before you ask for it.</p><p><b>Printer helper</b> belongs to an app you removed.</p>'),
  });

  const askOff = MS.dialog({ mood: 'overjoyed', title: 'Switch off Photo tool updater?', text: updater.lose, buttons: MS.buttons(MS.button('Switch off'), MS.button('Keep it on', 'ghost')) });

  MS.page('startup', [
    { id: 'startup', name: 'Startup', views: [
      { name: 'What starts', render: () => startup() },
      { name: 'Flipped from the list', note: 'What is lost has not been seen yet, so it asks.', render: () => startup({ active: 'updater', overlay: askOff }) },
      { name: 'Item picked', render: () => startup({ active: 'updater', right: MS.detail(updater, [MS.button('Switch off')]) }) },
      { name: 'Switched off', note: 'Flipped after reading the panel: no dialog.', render: () => startup({ rows: off, active: 'updater', right: bubble(fine, 'Switched off', '<p><b>Photo tool updater</b> will not start again.</p><p>It is still running until you restart or quit it. Flip the switch to undo.</p>') }) },
      { name: 'For all users', render: () => startup({ active: 'driver', right: MS.detail(driver) }) },
    ] },
  ]);
})();
