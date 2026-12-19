(() => {
  const fine = MS.health('ok', 'ok', 'ok', 'ok');
  const tight = MS.health('ok', 'ok', 'bad', 'ok');
  const bubble = (areas, title, text, follows = true) => MS.advice({ mood: MS.moodFor(areas, follows), title, text });
  const unsure = (title, text) => MS.advice({ mood: 'puzzled', title, text });

  const view = (options) => MS.splitView({ ...options });
  const toggles = (rows) => MS.choices(rows, { control: 'toggle' });
  const plain = (rows) => MS.choices(rows, { control: 'none' });
  const act = (label) => MS.button(label, 'ghost');
  const two = (main, other = 'Not now') => MS.buttons(MS.button(main), MS.button(other, 'ghost'));

  /* Settings */
  const SECTIONS = ['General', 'Checks', 'Alerts', 'Folders', 'Ignored', 'Privacy and updates'];
  const atBottom = (tone, text, buttons) => `<div class="split-bottom">${MS.notice(`<span class="u-grow">${text}</span>${buttons}`, tone)}</div>`;
  const settings = ({ section, left, right, overlay }) => view({ active: 'preferences', title: 'Settings', subtitle: 'Changes apply at once.', sections: SECTIONS, section, left, right, overlay });

  const general = ({ mood = true, grey = false, keep = true } = {}) => `${toggles([
    { name: 'The doctor\'s mood follows your Mac', note: 'Off: the doctor stays content. Findings and alerts do not change.', on: mood },
    { name: 'Keep a history of my checkups', note: 'Saves the numbers of each checkup so I can show trends. Encrypted, readable only by you, left out of backups when macOS allows. Off: nothing new is saved, and what is saved stays until you clear it in the Medical record.', on: keep },
    { name: 'Monitor in the background', note: 'Needed for history and alerts.', on: true },
    { name: 'Open MacStetho at login', note: 'Starts the menu bar item.', on: true },
  ])}${plain([{ name: 'Menu bar icon', note: 'The small dog at the top of the screen.', value: `<span class="pick">${MS.segments(['Colour', 'Grey'], grey ? 'Grey' : 'Colour')}</span>` }])}`;

  /* Disk warning: one unit at a time, two levels */
  const amount = (value, unit) => `<span class="number-box">${value}</span><span class="number-unit">${unit}</span>`;
  const limits = (unit, attention, serious) => `<h3>Disk space warning</h3>${plain([
    { name: 'Measure free space in', note: 'Both limits use this unit.', value: `<span class="pick">${MS.segments(['GB', 'Percent'], unit === 'GB' ? 'GB' : 'Percent')}</span>` },
    { name: 'Needs attention below', note: 'I start to worry.', value: amount(attention, unit) },
    { name: 'Serious below', note: 'Saving files may soon fail.', value: amount(serious, unit) },
  ])}`;
  const limitsHelp = '<p>I warn you when free space drops below these.</p><p>The first limits are 30 GB and 10 GB.</p>';

  const alertRows = (on) => [
    { name: 'Disk almost full', note: 'Saving files may start to fail.', on },
    { name: 'An app is stuck', note: 'High processor use that does not stop.', on },
    { name: 'Something new starts with your Mac', note: 'A new login or background item.', on },
    { name: 'A new version is ready', note: 'When auto-update is off.', on },
  ];

  const folders = plain([
    { name: 'Downloads', note: 'Searched for large, old and duplicate files.', value: '' },
    { name: 'Desktop', note: 'Searched for large and old files.', value: '' },
    { name: 'Trash', note: 'Counted as room you can get back.', value: '' },
    { name: 'Code', note: 'Searched for old build folders.', value: act('Remove') },
  ]);

  const ignored = [
    { name: 'demo-app build folder', note: 'ignored 3 weeks ago', value: act('Stop ignoring') },
    { name: 'Video editor', note: 'ignored as an unused app, 2 months ago', value: act('Stop ignoring') },
    { name: 'Phone backup, October 2025', note: 'ignored 2 months ago', value: act('Stop ignoring') },
  ];

  const ignoreList = (rows) => `${plain(rows)}${MS.buttons(MS.button('Add to ignore list'))}`;
  const ignoreHelp = '<p>I never suggest or delete what is on this list.</p><p>Add something here, or press <b>Ignore this</b> on anything I find.</p>';
  const askAdd = MS.dialog({ mood: 'content', title: 'What should I leave alone?', text: 'A folder covers everything inside it.', buttons: MS.buttons(MS.button('File or folder'), MS.button('App'), MS.button('Cancel', 'ghost')) });

  const privacy = (auto) => `${toggles([
    { name: 'Update automatically', note: 'Installs after all current work has finished.', on: auto },
  ])}<h3>What uses the internet</h3>${toggles([
    { name: 'Checking for and downloading updates', note: 'From GitHub. Nothing about you or your Mac is sent.', on: true },
  ])}${plain([{ name: 'Version 1.0', note: 'Checked today.', value: act('Check now') }])}`;

  MS.page('settings', [
    { id: 'settings', name: 'Settings', views: [
      { name: 'General', render: () => settings({ section: 'General', left: general(), right: bubble(fine, 'Make me yours', '<p>Change how I look and when I speak up.</p>') }) },
      { name: 'Mood off, grey icon', note: 'The disk is still bad; only the face stays content.', render: () => settings({ section: 'General', left: general({ mood: false, grey: true }), right: bubble(tight, 'A straight face', '<p>I will keep this expression. Your disk still needs care.</p>', false) }) },
      { name: 'History off', note: 'Keep a history of my checkups is off. What is already saved stays.', render: () => settings({ section: 'General', left: general({ keep: false }), right: bubble(fine, 'No new notes', '<p>I will not save new checkups.</p><p>What I saved before stays until you clear it in the Medical record.</p>') }) },
      { name: 'Checks', note: 'The default: GB.', render: () => settings({ section: 'Checks', left: limits('GB', 30, 10), right: bubble(fine, 'When to worry', limitsHelp) }) },
      { name: 'Checks, in percent', render: () => settings({ section: 'Checks', left: limits('%', 15, 5), right: bubble(fine, 'When to worry', limitsHelp) }) },
      { name: 'Checks, limits the wrong way round', note: 'The last working limits stay in use.', render: () => settings({ section: 'Checks', left: `${limits('GB', 10, 30)}${atBottom('warn', '"Serious" must be lower than "Needs attention". I am still using 30 GB and 10 GB.', MS.button('Use those again', 'ghost'))}`, right: unsure('That does not add up', '<p>Set the serious limit lower than the first one.</p>') }) },
      { name: 'Alerts', render: () => settings({ section: 'Alerts', left: toggles(alertRows(true)), right: bubble(fine, 'Only what matters', '<p>I speak up for serious problems that last.</p><p>Each kind has its own switch.</p>') }) },
      { name: 'Alerts blocked by macOS', note: 'The message sits at the bottom, in empty space.', render: () => settings({ section: 'Alerts', left: `${toggles(alertRows(true))}${atBottom('warn', 'macOS is not letting MacStetho show notifications.', MS.button('Open System Settings'))}`, right: unsure('I cannot reach you', '<p>For now, problems show only in the menu bar.</p>') }) },
      { name: 'Folders', note: 'Limits such as "idle for 3 days" live in a settings file.', render: () => settings({ section: 'Folders', left: `${folders}${MS.buttons(MS.button('Add folder'), act('Open settings file'))}`, right: bubble(fine, 'Where I look', '<p>I search these for files you can clear.</p><p>I never look inside your Photos library.</p>') }) },
      { name: 'Ignored', render: () => settings({ section: 'Ignored', left: ignoreList(ignored), right: bubble(fine, 'Left alone', ignoreHelp) }) },
      { name: 'Adding to the list', note: 'The file picker is the standard macOS one.', render: () => settings({ section: 'Ignored', left: ignoreList(ignored), right: bubble(fine, 'Left alone', ignoreHelp), overlay: askAdd }) },
      { name: 'Nothing ignored', render: () => settings({ section: 'Ignored', left: ignoreList([{ name: 'Nothing is ignored', note: 'I suggest everything I find.', value: '' }]), right: bubble(fine, 'Keep something safe', ignoreHelp) }) },
      { name: 'Ignore list unreadable', note: 'Cleanup does not run without it.', render: () => settings({ section: 'Ignored', left: `${plain([{ name: 'Ignore list', note: 'Could not be read.', value: '' }])}${atBottom('bad', 'Cleanup is off. Nothing has been deleted.', `${MS.button('Show the file', 'ghost')}${MS.button('Start a new list')}`)}`, right: unsure('Better safe', '<p>Without the list I might delete something you told me to keep.</p><p>A new list starts empty.</p>') }) },
      { name: 'Privacy and updates', render: () => settings({ section: 'Privacy and updates', left: privacy(false), right: bubble(fine, 'What leaves this Mac', '<p>Nothing about you. The only internet use is listed here, with its own switch.</p>') }) },
    ] },
  ]);
})();
