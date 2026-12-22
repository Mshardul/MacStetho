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

  const general = ({ mood = true, grey = false, keep = true, watch = true, login = true } = {}) => `${toggles([
    { name: 'Doctor\'s mood follows my Mac', note: 'Off: the doctor stays content.', on: mood },
    { name: 'Keep a history of my checkups', note: 'Saved as numbers, encrypted.', on: keep },
    { name: 'Monitor in the background', note: 'Needed for history and alerts.', on: watch },
    { name: 'Open MacStetho at login', note: 'Starts the menu bar item.', on: login },
  ])}${plain([{ name: 'How often I check', note: 'Slower when idle or on battery.', value: 'Automatic' }])}${plain([{ name: 'Menu bar icon', note: 'The small dog at the top of the screen.', value: `<span class="pick">${MS.segments(['Colour', 'Grey'], grey ? 'Grey' : 'Colour')}</span>` }])}`;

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
  ]);

  const projectRows = (names) => names.length
    ? names.map((name) => ({ name, note: 'Searched for build folders.', value: act('Remove') }))
    : [{ name: 'No project folders', note: 'I will not look for build folders.', value: '' }];
  const projects = (names) => `${plain([{ name: 'Project folders', note: 'Where I look for build folders.', value: '' }])}${plain(projectRows(names))}${MS.buttons(MS.button('Add a folder'))}`;
  const projectsHelp = '<p>I look inside these folders, a few levels down, for build folders you can clear.</p><p>I never touch your own code.</p><p>If I look in Documents, macOS may ask you first. Say no and I just skip that folder.</p>';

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
    { id: 'general', name: 'General', views: [
      { name: 'General', render: () => settings({ section: 'General', left: general(), right: bubble(fine, 'Make me yours', '<p>Change how I look and when I speak up.</p><p>I check less often when your Mac is idle, on battery or in Low Power Mode, and more often when I see a problem.</p>') }) },
      { name: 'Mood off, grey icon', note: 'The disk is still bad; only the face stays content.', render: () => settings({ section: 'General', left: general({ mood: false, grey: true }), right: bubble(tight, 'A straight face', '<p>I will keep this expression. Your disk still needs care.</p><p>Findings and alerts do not change.</p>', false) }) },
      { name: 'History off', note: 'What is already saved stays.', render: () => settings({ section: 'General', left: general({ keep: false }), right: bubble(fine, 'No new notes', '<p>I will not save new checkups.</p><p>What I saved before stays until you clear it in the Medical record.</p>') }) },
      { name: 'Monitoring off', note: 'No history, no alerts. The login item is off too.', render: () => settings({ section: 'General', left: general({ watch: false, login: false }), right: bubble(fine, 'Not checking', '<p>I check only while my window or panel is open.</p><p>History and alerts are paused.</p>') }) },
      { name: 'Login blocked by macOS', note: 'The message sits at the bottom, in empty space.', render: () => settings({ section: 'General', left: `${general({ login: false })}${atBottom('warn', 'macOS is not letting MacStetho open at login.', MS.button('Open System Settings'))}`, right: unsure('I cannot start myself', '<p>Until you allow it, I check only while I am running.</p>') }) },
    ] },
    { id: 'checks', name: 'Checks', views: [
      { name: 'Checks', note: 'The default: GB.', render: () => settings({ section: 'Checks', left: limits('GB', 30, 10), right: bubble(fine, 'When to worry', limitsHelp) }) },
      { name: 'Checks, in percent', render: () => settings({ section: 'Checks', left: limits('%', 15, 5), right: bubble(fine, 'When to worry', limitsHelp) }) },
      { name: 'Checks, limits the wrong way round', note: 'The last working limits stay in use.', render: () => settings({ section: 'Checks', left: `${limits('GB', 10, 30)}${atBottom('warn', '"Serious" must be lower than "Needs attention". I am still using 30 GB and 10 GB.', MS.button('Use those again', 'ghost'))}`, right: unsure('That does not add up', '<p>Set the serious limit lower than the first one.</p>') }) },
    ] },
    { id: 'alerts', name: 'Alerts', views: [
      { name: 'Alerts', render: () => settings({ section: 'Alerts', left: toggles(alertRows(true)), right: bubble(fine, 'Only what matters', '<p>I speak up for serious problems that last.</p><p>Each kind has its own switch.</p>') }) },
      { name: 'A problem muted for today', note: 'Muted from the problem\'s page in the app. Ends tomorrow, or when you press Unmute.', render: () => settings({ section: 'Alerts', left: `${toggles(alertRows(true))}<h3>Muted for today</h3>${plain([{ name: 'Photo tool is stuck', note: 'Muted until tomorrow.', value: act('Unmute') }])}`, right: bubble(fine, 'Only what matters', '<p>A muted problem stays quiet until tomorrow.</p><p>It still shows in the menu bar and the app.</p>') }) },
      { name: 'Alerts blocked by macOS', note: 'The message sits at the bottom, in empty space.', render: () => settings({ section: 'Alerts', left: `${toggles(alertRows(true))}${atBottom('warn', 'macOS is not letting MacStetho show notifications.', MS.button('Open System Settings'))}`, right: unsure('I cannot reach you', '<p>For now, problems show only in the menu bar.</p>') }) },
    ] },
    { id: 'folders', name: 'Folders', views: [
      { name: 'Folders', note: 'Limits such as "idle for 3 days" live in a settings file.', render: () => settings({ section: 'Folders', left: `${folders}${MS.buttons(MS.button('Add folder'), act('Open settings file'))}`, right: bubble(fine, 'Where I search', '<p>I search these for files you can clear.</p><p>I never look inside your Photos library.</p>') }) },
      { name: 'Project folders', note: 'My first guesses. Entries show the folder name only.', render: () => settings({ section: 'Folders', left: projects(['Developer', 'Projects', 'Code', 'Sites']), right: bubble(fine, 'Where I look for builds', projectsHelp) }) },
      { name: 'No project folders', note: 'All removed.', render: () => settings({ section: 'Folders', left: projects([]), right: unsure('Nowhere to look', '<p>Without a folder I will not find build folders.</p><p>Add one when you are ready.</p>') }) },
    ] },
    { id: 'ignored', name: 'Ignored', views: [
      { name: 'Ignored', render: () => settings({ section: 'Ignored', left: ignoreList(ignored), right: bubble(fine, 'Left alone', ignoreHelp) }) },
      { name: 'Adding to the list', note: 'The file picker is the standard macOS one.', render: () => settings({ section: 'Ignored', left: ignoreList(ignored), right: bubble(fine, 'Left alone', ignoreHelp), overlay: askAdd }) },
      { name: 'Nothing ignored', render: () => settings({ section: 'Ignored', left: ignoreList([{ name: 'Nothing is ignored', note: 'I suggest everything I find.', value: '' }]), right: bubble(fine, 'Keep something safe', ignoreHelp) }) },
      { name: 'Ignore list unreadable', note: 'Cleanup does not run without it.', render: () => settings({ section: 'Ignored', left: `${plain([{ name: 'Ignore list', note: 'Could not be read.', value: '' }])}${atBottom('bad', 'Cleanup is off. Nothing has been deleted.', `${MS.button('Show the file', 'ghost')}${MS.button('Start a new list')}`)}`, right: unsure('Better safe', '<p>Without the list I might delete something you told me to keep.</p><p>A new list starts empty.</p>') }) },
    ] },
    { id: 'privacy', name: 'Privacy and updates', views: [
      { name: 'Privacy and updates', render: () => settings({ section: 'Privacy and updates', left: privacy(false), right: bubble(fine, 'What leaves this Mac', '<p>Nothing about you. The only internet use is listed here, with its own switch.</p><p>I only read numbers such as processor and memory use.</p><p>My history is encrypted, readable only by you, and left out of backups when macOS allows.</p>') }) },
    ] },
  ]);
})();
