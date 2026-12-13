(() => {
  const fine = MS.health('ok', 'ok', 'ok', 'ok');
  const tight = MS.health('ok', 'ok', 'bad', 'ok');
  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const unsure = (title, text) => MS.advice({ mood: 'puzzled', title, text });
  const gb = (items) => items.reduce((sum, i) => sum + i.size, 0);

  const back = MS.button('Back to apps', 'ghost');

  const view = (options) => MS.splitView({ active: 'apps', subtitle: 'Checked 2 minutes ago.', ...options });
  const whole = (active, title, subtitle, content, action = '') => MS.window({ active, title, subtitle, action, body: content });
  const bottom = (label, figure, button) => `<div class="split-bottom">${MS.summary({ label, figure, button })}</div>`;

  /* Apps and uninstall */
  const apps = [
    { id: 'ide', title: 'Big IDE', short: 'last opened yesterday', size: 14.2, risk: 'careful' },
    { id: 'game', title: 'Racing game', short: 'not opened for 8 months', size: 11.8, risk: 'careful' },
    { id: 'docker', title: 'Docker', short: 'open now', size: 11.7, risk: 'risky', opens: true },
    { id: 'video', title: 'Video editor', short: 'not opened for 1 year', size: 6.4, risk: 'careful' },
    { id: 'design', title: 'Design tool', short: 'last opened last week', size: 3.1, risk: 'careful' },
    { id: 'vscode', title: 'VS Code', short: 'open now', size: 2.6, risk: 'careful', opens: true },
    { id: 'brave', title: 'Brave', short: 'open now', size: 2.8, risk: 'careful', opens: true },
    { id: 'call', title: 'Video call', short: 'open now', size: 0.6, risk: 'careful' },
    { id: 'driver', title: 'Disk driver tool', short: 'parts in system folders', size: 0.4, risk: 'careful' },
  ];
  const unused = apps.filter((a) => a.id === 'game' || a.id === 'video');
  const game = { title: 'Racing game', risk: 'careful', why: 'Not opened for 8 months. The app and what it left around the Mac, 11.8 GB together.', lose: 'Saved games go to the Trash with the settings. The cache is deleted and would be downloaded again.', items: [['App, to Trash', '9.1 GB'], ['Saved data and settings, to Trash', '1.9 GB'], ['Cache, deleted', '0.8 GB']] };
  const uninstall = MS.button('Uninstall');
  const appList = ({ section = 'All apps', selected = [], active = '', right, overlay } = {}) => {
    const rows = section === 'Unused' ? unused : apps;
    const size = gb(apps.filter((a) => selected.includes(a.id)));
    return view({
      title: `Apps: ${Math.round(gb(apps))} GB installed`,
      sections: ['All apps', 'Unused'],
      section,
      overlay,
      left: `${MS.findingList(rows, selected, active, true)}${bottom('Selected', `${size.toFixed(1)} GB`, MS.button('Uninstall', 'primary', !size))}`,
      right: right || (section === 'Unused'
        ? bubble(tight, 'Two apps gathering dust', '<p><b>18.2 GB</b> in apps you have not opened for months.</p><p>Look before you remove: a game may hold your saves.</p>')
        : bubble(tight, 'Where apps take room', '<p><b>Big IDE</b> is the largest, and you use it.</p><p>Two others you have not touched for months hold 18.2 GB.</p>')),
    });
  };
  const askUninstall = MS.dialog({ mood: 'overjoyed', title: 'Uninstall Racing game?', text: 'The app and its saved data go to the Trash. The cache is deleted.', extra: MS.lines(game.items), buttons: MS.buttons(MS.button('Uninstall'), MS.button('Not now', 'ghost')) });
  const stillOpen = MS.dialog({ mood: 'worried', title: 'Video call is open', text: 'Quit it first. Anything it has not saved is lost.', buttons: MS.buttons(MS.button('Quit and continue'), MS.button('Not now', 'ghost')) });
  const tool = { title: 'Disk driver tool', risk: 'careful', why: 'Parts of this app sit in system folders.', lose: 'MacStetho has no administrator rights, so it cannot remove them. Use the app\'s own uninstaller, or drag it to the Trash and enter your password.', items: [['App', '0.4 GB'], ['System parts', '2 items']] };

  /* Brave */
  const tabs = [
    { id: 't1', name: 'Recipe: lemon rice', note: 'open 3 times', value: '2 extra' },
    { id: 't2', name: 'demo-app documentation', note: 'open twice', value: '1 extra' },
    { id: 't3', name: 'Train times', note: 'open twice', value: '1 extra' },
  ];
  const picked = tabs.map((t) => ({ ...t, on: true }));
  const extensions = [
    { id: 'e1', name: 'Coupon finder', note: 'can read every page you visit', value: '84 MB' },
    { id: 'e2', name: 'Ad blocker', note: 'can read every page you visit', value: '41 MB' },
    { id: 'e3', name: 'Password filler', note: 'can read every page you visit', value: '22 MB' },
  ];
  const braveFacts = MS.tiles([{ label: 'Tabs open', value: '14', note: '4 are repeats' }, { label: 'Memory', value: '2.4 GB', note: 'all of Brave together', tone: 'warn' }, { label: 'Cache', value: '1.8 GB', note: 'rebuilds itself' }]);
  const brave = ({ section = 'Repeated tabs', left, right, overlay } = {}) => view({ action: back, title: 'Brave: 14 tabs, 2.4 GB', sections: ['Repeated tabs', 'Extensions and cache'], section, left, right, overlay });
  const braveNote = bubble(fine, 'Tidy up repeats', '<p>Four tabs are copies of a page you already have open.</p><p>macOS does not tell me how much memory one tab uses, so I only show the total.</p>');
  const closeTabs = MS.dialog({ mood: 'overjoyed', title: 'Close 4 repeated tabs?', text: 'One copy of each page stays open. Text typed into a closed copy is lost.', buttons: MS.buttons(MS.button('Close 4 tabs'), MS.button('Not now', 'ghost')) });

  /* VS Code */
  const code = [
    { id: 'x1', name: 'Language pack A', note: 'not used by any open project', value: '420 MB' },
    { id: 'x2', name: 'Java tools', note: 'for one project, last opened 5 months ago', value: '380 MB' },
    { id: 'x3', name: 'Python tools', note: 'used by demo-app', value: '260 MB' },
    { id: 'x4', name: 'Theme collection', note: '12 themes, one in use', value: '40 MB' },
  ];
  const javaTools = { title: 'Java tools', risk: 'careful', why: 'Only one project needs it, and you have not opened that project for 5 months.', lose: 'VS Code asks to install it again when you open that project.', items: [['Size on disk', '380 MB'], ['Memory per extension', 'not available']] };
  const vscode = ({ active = '', right } = {}) => view({
    action: back,
    title: 'VS Code: 2 windows, 1.6 GB',
    subtitle: '31 extensions, 2.1 GB on disk.',
    left: `${MS.facts([{ label: 'demo-app', value: '1.1 GB' }, { label: 'sample-site', value: '0.5 GB' }])}<h3>Largest extensions</h3>${MS.choices(code, { control: 'none', active })}`,
    right: right || bubble(fine, 'Heavy for 8 GB', '<p>Two windows and 31 extensions.</p><p>Closing a window you are not using gives back the most.</p><p>I cannot see memory per extension.</p>'),
  });

  /* Docker */
  const images = [
    { id: 'i1', title: 'old-api, 3 versions', short: 'not used for 4 months', size: 4.2, risk: 'careful' },
    { id: 'i2', title: 'database', short: 'used by a running container', size: 2.6, risk: 'careful' },
    { id: 'i3', title: 'build leftovers', short: 'layers nothing points to', size: 2.2, risk: 'safe' },
  ];
  const volumes = [
    { id: 'v1', title: 'old-api data', short: 'no container uses it, may hold a database', size: 1.8, risk: 'risky' },
    { id: 'v2', title: 'database data', short: 'used by a running container', size: 0.9, risk: 'risky' },
  ];
  const volume = { title: 'old-api data', risk: 'risky', noFinder: true, why: 'A volume is where a container keeps its data. No container uses this one now.', lose: 'Deleting a volume is for good. It does not go to the Trash.', items: [['Size', '1.8 GB'], ['Last written', '4 months ago']] };
  const docker = ({ section = 'Images', left, right, overlay } = {}) => view({ action: back, title: 'Docker: 11.7 GB on disk', subtitle: '2 containers running, 1.0 GB of memory.', sections: ['Images', 'Containers', 'Volumes'], section, left, right, overlay });
  const containers = [
    { id: 'c1', name: 'web', note: 'running for 3 days, from demo-app', value: '620 MB' },
    { id: 'c2', name: 'database', note: 'running for 3 days, from demo-app', value: '410 MB' },
    { id: 'c3', name: 'old-api test', note: 'stopped 4 months ago', value: '300 MB' },
  ];
  const imageList = `${MS.findingList(images, ['i3'], '')}${bottom('Selected', '2.2 GB', MS.button('Delete'))}`;
  const volumeList = (selected) => `${MS.findingList(volumes, selected, 'v1')}${bottom('Selected', `${gb(volumes.filter((v) => selected.includes(v.id))).toFixed(1)} GB`, MS.button('Delete', 'primary', !selected.length))}`;
  const askVolume = MS.dialog({ mood: 'attentive', tone: 'bad', title: 'Delete the old-api data volume?', text: 'This does not go to the Trash and cannot be undone. If it holds a database, that database is gone.', extra: `<label class="confirm-check">${MS.checkbox(false)}<span>I have another copy, or I do not need it</span></label>`, buttons: MS.buttons(MS.button('Keep it'), MS.button('Delete', 'danger', true)) });

  MS.page('apps', [
    { id: 'uninstall', name: 'Uninstall', views: [
      { name: 'All apps', note: 'Docker, VS Code and Brave open their own screen.', render: () => appList() },
      { name: 'Unused', note: 'Nothing is ticked for you.', render: () => appList({ section: 'Unused' }) },
      { name: 'App picked', note: 'Every part is listed with where it goes.', render: () => appList({ selected: ['game'], active: 'game', right: MS.detail(game, [uninstall]) }) },
      { name: 'Confirm', render: () => appList({ selected: ['game'], active: 'game', right: MS.detail(game, [uninstall]), overlay: askUninstall }) },
      { name: 'App is open', render: () => appList({ selected: ['call'], active: 'call', overlay: stillOpen }) },
      { name: 'Needs your password', note: 'Instructions, no button that cannot work.', render: () => appList({ active: 'driver', right: MS.detail(tool) }) },
      { name: 'Uninstalled', render: () => whole('apps', `Apps: ${Math.round(gb(apps) - 11.8)} GB installed`, 'Written to your record.', MS.empty({ mood: 'overjoyed', title: '0.8 GB freed. 11.0 GB waits in the Trash.', text: 'Empty the Trash to get the rest. Until then you can put Racing game back.', buttons: MS.buttons(MS.button('Empty Trash'), MS.button('Put it back', 'ghost')) })) },
    ] },
    { id: 'brave', name: 'Brave', views: [
      { name: 'Repeated tabs', render: () => brave({ left: `${braveFacts}${MS.choices(tabs)}${bottom('Selected', '0 tabs', MS.button('Close tabs', 'primary', true))}`, right: braveNote }) },
      { name: 'Repeats ticked', render: () => brave({ left: `${braveFacts}${MS.choices(picked)}${bottom('Selected', '4 tabs', MS.button('Close tabs'))}`, right: braveNote }) },
      { name: 'Confirm', render: () => brave({ left: `${braveFacts}${MS.choices(picked)}${bottom('Selected', '4 tabs', MS.button('Close tabs'))}`, right: braveNote, overlay: closeTabs }) },
      { name: 'Extensions and cache', render: () => brave({ section: 'Extensions and cache', left: `${MS.choices(extensions, { control: 'none' })}${bottom('Cache', '1.8 GB', MS.button('Clear cache'))}`, right: bubble(fine, 'What can read your pages', '<p>All three can see every page you visit.</p><p>Remove the ones you do not use from Brave\'s own extensions page.</p>') }) },
      { name: 'Permission needed', note: 'Without it only memory and disk are known.', render: () => whole('apps', 'Brave: I cannot see your tabs', '2.4 GB of memory.', MS.empty({ mood: 'puzzled', title: 'Allow MacStetho to control Brave', text: 'macOS asks once. I use it to list tabs and close the ones you choose. Addresses stay on this Mac.', buttons: MS.button('Allow') }), back) },
    ] },
    { id: 'vscode', name: 'VS Code', views: [
      { name: 'Windows and extensions', render: () => vscode() },
      { name: 'Extension picked', note: 'Removing happens inside VS Code.', render: () => vscode({ active: 'x2', right: MS.detail(javaTools, [MS.button('Open in VS Code')]) }) },
    ] },
    { id: 'docker', name: 'Docker', views: [
      { name: 'Images', render: () => docker({ left: imageList, right: bubble(tight, 'Room to get back', '<p><b>Build leftovers, 2.2 GB,</b> are safe to delete.</p><p>Old images download or build again when needed.</p>') }) },
      { name: 'Containers', note: 'Memory for running ones, disk for stopped ones.', render: () => docker({ section: 'Containers', left: `${MS.choices(containers, { control: 'none' })}${bottom('Stopped containers', '0.3 GB', MS.button('Delete'))}`, right: bubble(tight, 'Still running', '<p>Two containers have been up for three days.</p><p>Stop them from Docker when you are done for the day.</p>') }) },
      { name: 'Volumes, one picked', note: 'Volumes are Risky: they hold data.', render: () => docker({ section: 'Volumes', left: volumeList(['v1']), right: MS.detail(volume) }) },
      { name: 'Delete a volume', render: () => docker({ section: 'Volumes', left: volumeList(['v1']), right: MS.detail(volume), overlay: askVolume }) },
      { name: 'Docker not running', render: () => whole('apps', 'Docker: could not check', 'Docker is not running.', MS.empty({ mood: 'puzzled', title: 'Docker is closed', text: 'I can see it takes 11.7 GB, but not what is inside. Start it and I will look.', buttons: MS.button('Open Docker') }), back) },
    ] },
  ]);
})();
