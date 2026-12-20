(() => {
  const fine = MS.health('ok', 'ok', 'ok', 'ok');
  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView(options);

  /* Startup */
  const starters = [
    { id: 'sync', name: 'Cloud sync', note: 'opens at login', on: true },
    { id: 'updater', name: 'Photo tool updater', note: 'runs in the background, part of Photo tool', on: true },
    { id: 'chat', name: 'Chat', note: 'opens at login', on: true },
    { id: 'helper', name: 'Printer helper', note: 'runs in the background, its program is not on this Mac', on: true },
    { id: 'driver', name: 'Disk driver service', note: 'starts with the Mac, for all users', on: true, fixed: true },
  ];
  const off = starters.map((s) => (s.id === 'updater' ? { ...s, on: false } : s));
  const updater = { title: 'Photo tool updater', risk: 'careful', why: 'Starts with your Mac and checks for updates, even when Photo tool is closed. It downloaded 640 MB today.', lose: 'Photo tool stops updating by itself. You can switch this back on any time.', items: [['Belongs to', 'Photo tool'], ['Memory', '80 MB']] };
  const driver = { title: 'Disk driver service', risk: 'careful', why: 'Starts with the Mac for every user.', lose: 'Open System Settings, then General, then Login Items. Changing it needs your password.', items: [['Belongs to', 'Disk driver tool'], ['Starts', 'for every user']] };
  const orphan = { title: 'Printer helper', risk: 'careful', why: 'I do not know this one.', lose: 'It will not start by itself next time. Anything that relies on it stops working until you switch it back on.', items: [['Belongs to', 'no app'], ['Starts', 'for you'], ['Memory', 'not running'], ['Program', 'it is not on this Mac']] };
  const unknown = { title: 'zzsyncd', risk: 'careful', why: 'I do not know this one.', lose: 'It will not start by itself next time. Anything that relies on it stops working until you switch it back on.', items: [['Belongs to', 'no app'], ['Starts', 'for you'], ['Memory', '12 MB']] };
  const hiddenNote = 'Login items added in System Settings by other apps are not shown here.';
  const bottom = (text, tone) => `<div class="split-bottom">${MS.notice(text, tone)}</div>`;
  const empty = (title, subtitle, mood, heading, text, buttons) => MS.window({ active: 'startup', title, subtitle, body: MS.empty({ mood, title: heading, text, buttons }) });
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
      { name: 'For all users', note: 'No switch: the panel says where to go.', render: () => startup({ active: 'driver', right: MS.detail(driver) }) },
      { name: 'Program is gone', note: 'Said as a fact about the program, not as a guess about the app.', render: () => startup({ active: 'helper', right: MS.detail(orphan, [MS.button('Switch off')]) }) },
      { name: 'Unknown item', note: 'The facts and "I do not know this one." No guess.', render: () => startup({ active: 'helper', right: MS.detail(unknown, [MS.button('Switch off')]) }) },
    ] },
    { id: 'states', name: 'Other states', views: [
      { name: 'Not read yet', render: () => empty('Startup', 'Not read yet.', 'content', 'I have not looked yet', 'Read the list and I will show you what starts on its own.', MS.button('Read the list')) },
      { name: 'Reading', render: () => empty('Startup', 'Reading the list.', 'attentive', 'Looking at what starts', 'This takes a couple of seconds.', MS.progress(55, 260)) },
      { name: 'Nothing found', note: 'The note about System Settings login items still shows.', render: () => view({ active: 'startup', title: 'Startup: nothing found', subtitle: 'Read just now.', left: `${MS.emptyList('I found nothing that starts on its own in the folders I look in.')}${bottom(hiddenNote)}`, right: bubble(fine, 'Nothing found', '<p>That covers only the folders I look in.</p>') }) },
      { name: 'Part of the list is hidden', note: 'The note sits at the bottom left and pushes nothing aside.', render: () => view({ active: 'startup', title: 'Startup: 5 things start with your Mac', subtitle: 'They use 610 MB of memory together.', left: `${MS.choices(starters, { control: 'toggle', active: '' })}${bottom(`2 files I could not read. ${hiddenNote}`, 'warn')}`, right: bubble(fine, 'What starts on its own', '<p>Each of these runs before you ask for it.</p>') }) },
      { name: 'No memory figures', note: 'The process list could not be read. Memory says "not shown", never 0.', render: () => startup({ right: bubble(fine, 'What starts on its own', '<p>I could not read what is running, so memory is not shown.</p>') }) },
      { name: 'Could not check (permission)', render: () => empty('Startup: could not check', 'Nothing was changed.', 'puzzled', 'I could not read the list', 'I am not allowed to read the folders that start things on their own. Allow access, then check again.', MS.button('Check again')) },
      { name: 'Could not check (not read)', render: () => empty('Startup: could not check', 'Nothing was changed.', 'puzzled', 'I could not read the list', 'I could not read what starts on its own. Try again.', MS.button('Check again')) },
      { name: 'Switch failed', note: 'The row keeps its real state.', render: () => view({ active: 'startup', title: 'Startup: 5 things start with your Mac', subtitle: 'They use 610 MB of memory together.', left: `${MS.choices(starters, { control: 'toggle', active: 'updater' })}${bottom('I could not switch it off. Nothing was changed.', 'warn')}`, right: bubble(fine, 'It is still on', '<p><b>Photo tool updater</b> will still start with your Mac.</p>') }) },
    ] },
  ]);
})();
