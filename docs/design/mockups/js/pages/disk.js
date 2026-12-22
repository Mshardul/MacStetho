(() => {
  const gb = (items) => items.reduce((sum, i) => sum + i.size, 0);

  const whole = [
    { name: 'Projects', size: 62, kind: 'own' }, { name: 'Apps', size: 48, kind: 'own' }, { name: 'System Data', size: 44, kind: 'system' },
    { name: 'Photos and videos', size: 39, kind: 'own' }, { name: 'Developer caches', size: 27, kind: 'safe' }, { name: 'Downloads', size: 13, kind: 'own' }, { name: 'Not recognised', size: 8, kind: 'unknown' },
  ];
  const projects = [
    { name: 'demo-app packages', size: 6.4, kind: 'careful' }, { name: 'demo-app files', size: 7.6, kind: 'own' },
    { name: 'sample-site packages', size: 3.1, kind: 'careful' }, { name: 'sample-site files', size: 7.9, kind: 'own' },
    { name: 'old-experiment packages', size: 2.8, kind: 'careful' }, { name: 'old-experiment files', size: 6.2, kind: 'own' },
    { name: '6 more, packages', size: 5.9, kind: 'careful' }, { name: '6 more, files', size: 22.1, kind: 'own' },
  ];
  const files = [
    { id: 'backup', title: 'Phone backup, October 2025', short: 'May be the only copy', size: 11.0, risk: 'risky' },
    { id: 'vm', title: 'test-machine.img', short: 'in Documents, last opened 9 months ago', size: 9.4, risk: 'careful' },
    { id: 'video', title: 'screen-recording.mov', short: 'in Movies, last opened 14 months ago', size: 7.8, risk: 'careful' },
    { id: 'zip', title: 'holiday-raw.zip', short: 'in Downloads, last opened 1 year ago', size: 6.2, risk: 'careful' },
    { id: 'model', title: 'local-model-7b.gguf', short: 'AI model, can be downloaded again', size: 4.4, risk: 'careful' },
    { id: 'dmg', title: 'editor-2.1.dmg', short: 'installer, the app is already installed', size: 2.2, risk: 'safe' },
  ];
  const video = { title: 'screen-recording.mov', risk: 'careful', why: 'A video you made. Not opened for 14 months.', lose: 'It is your own file. Once the Trash is emptied it is gone unless you have another copy.', items: [['Folder', 'Movies'], ['Made', 'September 2025'], ['Size', '7.8 GB']] };
  const packages = { title: 'demo-app packages', risk: 'careful', why: 'Downloaded packages and build output. The project has not changed in 5 months.', lose: 'They download again next time you work on it. Your code is not touched.', items: [['node_modules', '5.6 GB'], ['build output', '0.8 GB']] };

  const backup = { id: 'backup', title: 'Delete an old phone backup', short: 'May be the only copy', size: 11.0, risk: 'risky', why: 'This backup is 14 months old.', lose: 'Messages and photos that exist only in this backup are lost once the Trash is emptied.', items: [['Backup made', 'October 2025'], ['Device', 'Phone']] };
  const trash = MS.button('Move to Trash');
  const disk = MS.diskScreen;
  const areas = MS.health('ok', 'ok', 'bad', 'ok');
  const mood = MS.moodFor(areas);

  const summaryOfMap = `<p>15 GB free of 256. It was 78 GB six weeks ago.</p><p><b>Projects</b> are the biggest and grew the most.</p><p><b>Developer caches, 27 GB,</b> rebuild by themselves. Start there.</p><p><b>8 GB I do not recognise.</b> I will never call it safe to remove.</p><p>Click a block to look inside.</p>`;
  const advice = (title = 'Where your space went', text = summaryOfMap, face = mood) => MS.advice({ mood: face, title, text });

  const crumbs = (...names) => `<div class="crumbs">${names.map((n, i) => (i === names.length - 1 ? `<b>${n}</b>` : `<span class="u-mute">${n}</span>`)).join('<span class="u-mute">/</span>')}</div>`;
  const map = (items, path, opts = {}) => `${crumbs(...path)}${MS.treemap(items, opts)}<div class="split-bottom">${MS.legend([...new Set(items.map((i) => i.kind))])}</div>`;

  const list = (selected, active, label = 'Selected') => {
    const size = gb(files.filter((f) => selected.includes(f.id)));
    return `${MS.findingList(files, selected, active)}<div class="split-bottom">${MS.summary({ label, figure: `${size.toFixed(1)} GB`, button: MS.button('Move to Trash', 'primary', !size) })}</div>`;
  };

  const grew = [
    { name: 'Projects', from: 41, to: 62 }, { name: 'System Data', from: 30, to: 44 }, { name: 'Developer caches', from: 14.5, to: 27 },
    { name: 'Downloads', from: 3.5, to: 13 }, { name: 'Photos and videos', from: 33, to: 39 },
  ];
  const systemData = [
    { name: 'Local snapshots', size: 12, kind: 'system', text: 'macOS removes these by itself when space runs out' },
    { name: 'App data', size: 11.5, kind: 'own', text: 'Saved by your apps' },
    { name: 'App caches', size: 9, kind: 'safe', text: 'Rebuild by themselves' },
    { name: 'Simulators and device support', size: 5.2, kind: 'careful', text: 'Download again when needed' },
    { name: 'Logs', size: 3.1, kind: 'safe', text: 'Old notes written by apps' },
    { name: 'Not recognised', size: 3.2, kind: 'unknown', text: 'I do not know what this is' },
  ];

  const blocked = [
    { name: 'Apps', size: 48, kind: 'own' }, { name: 'System Data', size: 44, kind: 'system' }, { name: 'Could not check', size: 149, kind: 'unknown' },
  ];

  const confirm = MS.dialog({ mood: 'overjoyed', title: 'Move 1 file, 7.8 GB, to the Trash?', text: 'You can put it back until you empty the Trash. Space is freed only then.', extra: MS.lines([['screen-recording.mov', '7.8 GB']]), buttons: MS.buttons(MS.button('Move to Trash'), MS.button('Not now', 'ghost')) });
  const confirmRisky = MS.dialog({ mood: 'attentive', tone: 'bad', title: 'Move the phone backup to the Trash?', text: 'This may be your only copy. Once you empty the Trash, it cannot be brought back.', extra: `<label class="confirm-check">${MS.checkbox(false)}<span>I have another copy, or I do not need it</span></label>`, buttons: MS.buttons(MS.button('Keep it'), MS.button('Move to Trash', 'danger', true)) });

  MS.page('disk', [
    { id: 'map', name: 'Map', views: [
      { name: 'Whole disk', note: 'Bigger block, more space. Colour says what can be done with it.', render: () => disk({ left: map(whole, ['Macintosh HD']), right: advice() }) },
      { name: 'Inside a folder', note: 'Packages and your own files are shown apart.', render: () => disk({ left: map(projects, ['Macintosh HD', 'Projects']), right: advice('Inside Projects', '<p>62 GB in nine projects.</p><p><b>18.2 GB is packages</b> that can be downloaded again. The rest is your own work.</p><p>Click a block to see what it is.</p>') }) },
      { name: 'Block picked', note: 'The bubble gives way to the explanation and the action.', render: () => disk({ left: map(projects, ['Macintosh HD', 'Projects'], { active: 'demo-app packages' }), right: MS.detail(packages, [MS.button('Delete packages')]) }) },
    ] },
    { id: 'lists', name: 'Lists', views: [
      { name: 'Large and old', note: 'Your own files are never ticked for you.', render: () => disk({ section: 'Large and old', left: list(['video'], 'video'), right: MS.detail(video, [trash]) }) },
      { name: 'What grew', note: 'Since an earlier checkup.', render: () => disk({ section: 'What grew', left: `${MS.segments(['1 week', '6 weeks', '6 months'], '6 weeks')}${MS.growth(grew)}`, right: advice('63 GB more in 6 weeks', '<p><b>Projects grew by 21 GB.</b> Mostly new packages.</p><p><b>Developer caches grew by 12.5 GB.</b> These are safe to clear.</p><p>At this speed the disk is full in about 10 days.</p>') }) },
      { name: 'System Data', note: 'What macOS lumps together, taken apart.', render: () => disk({ section: 'System Data', left: MS.stack(systemData), right: advice('System Data, 44 GB', '<p>macOS shows this as one grey block. Here is what is in it.</p><p><b>12.1 GB</b> rebuilds by itself.</p><p><b>3.2 GB I do not recognise,</b> so I leave it alone.</p>') }) },
    ] },
    { id: 'problems', name: 'Scanning and problems', views: [
      { name: 'Scanning', note: 'The first scan takes a while.', render: () => MS.window({ active: 'disk', title: 'Disk: checking your files', subtitle: 'You can keep working.', action: MS.button('Stop', 'ghost'), body: MS.empty({ title: '184,000 files so far', text: 'Now in Projects. Names stay on this Mac.', buttons: `${MS.progress(48)}${MS.button('Show what I have so far', 'ghost')}` }) }) },
      { name: 'No access', note: 'The hidden part says so and asks, in the same spot.', render: () => disk({ subtitle: 'Only part of the disk could be read.', left: `${crumbs('Macintosh HD')}${MS.lockedMap(blocked)}<div class="split-bottom">${MS.legend(['own', 'system', 'unknown'])}</div>`, right: advice('I can only see part of it', '<p>Allow access to your files and I will map the rest.</p>', 'puzzled') }) },
      { name: 'Ignore list unreadable', note: 'Safety rule: if the ignore list cannot be read, nothing can be removed.', render: () => disk({ section: 'Large and old', left: list([], ''), right: advice('I will not remove anything', '<p><b>I could not read your ignore list,</b> so I cannot tell what you told me to leave alone.</p><p>You can still look around.</p><p>Open Settings to repair or reset the list.</p>', 'puzzled') }) },
    ] },
    { id: 'removing', name: 'Removing', views: [
      { name: 'Confirm', note: 'Preview before anything moves.', render: () => disk({ section: 'Large and old', left: list(['video'], 'video'), right: MS.detail(video, [trash]), overlay: confirm }) },
      { name: 'Risky confirm', note: 'Button stays off until the box is ticked.', render: () => disk({ section: 'Large and old', left: list(['backup'], 'backup'), right: MS.detail(backup, [trash]), overlay: confirmRisky }) },
      { name: 'Moved', note: 'Says plainly that space is not free yet.', render: () => MS.window({ active: 'disk', title: 'Disk: 15 GB free of 256', subtitle: 'Written to your record.', body: MS.empty({ mood: 'overjoyed', title: '7.8 GB waits in the Trash', text: 'Empty the Trash to get the space. Until then you can put the file back.', buttons: MS.buttons(MS.button('Empty Trash'), MS.button('Put it back', 'ghost')) }) }) },
    ] },
  ]);
})();
