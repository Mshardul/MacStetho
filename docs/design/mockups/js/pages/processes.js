(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const bubble = (title, text, mood = MS.moodFor(well)) => MS.advice({ mood, title, text });
  const unsure = (title, text) => MS.advice({ mood: 'puzzled', title, text });

  const SECTIONS = ['By app', 'All', 'Ports'];
  const reread = MS.button('Read again', 'ghost');
  const view = ({ section, title = 'Processes: 312 running', subtitle = 'Read just now.', left, right, action = reread }) =>
    MS.splitView({ active: 'processes', title, subtitle, action, sections: SECTIONS, section, left, right });

  /* Made-up data. Names are executable file names; notes say only what the app can know. */
  const groups = [
    { id: 'g-chrome', name: 'Google Chrome', note: '9 helpers', processor: '12%', memory: '2.9 GB', open: true,
      children: [
        { id: 'chrome', name: 'Google Chrome Helper (Renderer)', note: 'started by Google Chrome', processor: '9%', memory: '1.8 GB' },
        { id: 'chrome-main', name: 'Google Chrome', note: 'started by launchd', processor: '2%', memory: '0.6 GB' },
        { id: 'chrome-gpu', name: 'Google Chrome Helper (GPU)', note: 'started by Google Chrome', processor: '1%', memory: '0.3 GB' },
      ], more: '6 more helpers' },
    { id: 'g-code', name: 'Visual Studio Code', note: '6 helpers', processor: '7%', memory: '1.9 GB' },
    { id: 'g-docker', name: 'Docker Desktop', note: '4 helpers', processor: '2%', memory: '1.3 GB' },
    { id: 'g-slack', name: 'Slack', note: '3 helpers', processor: '3%', memory: '0.7 GB' },
    { id: 'g-macos', name: 'macOS', note: '119 processes, part of macOS', processor: '9%', memory: '2.2 GB' },
    { id: 'g-none', name: 'Not part of an app', note: '22 processes', processor: '1%', memory: '1.4 GB' },
  ];
  const groupsMore = { id: 'g-more', name: '20 more apps', note: 'each under 0.2 GB', processor: '1%', memory: '0.8 GB' };

  const rows = [
    { id: 'chrome', name: 'Google Chrome Helper (Renderer)', note: 'Google Chrome', processor: '9%', memory: '1.8 GB', since: 'Today 08:40' },
    { id: 'code', name: 'Code Helper (Renderer)', note: 'Visual Studio Code', processor: '6%', memory: '1.3 GB', since: 'Today 09:02' },
    { id: 'kernel', name: 'kernel_task', note: 'part of macOS', processor: '4%', memory: '1.2 GB', since: 'Today 08:02' },
    { id: 'node', name: 'node', note: 'no app', processor: '1%', memory: '1.1 GB', since: '3 days ago' },
    { id: 'docker', name: 'com.docker.backend', note: 'Docker Desktop', processor: '2%', memory: '0.9 GB', since: 'Today 08:55' },
    { id: 'slack', name: 'Slack Helper (Renderer)', note: 'Slack', processor: '3%', memory: '0.5 GB', since: 'Today 09:10' },
    { id: 'ws', name: 'WindowServer', note: 'part of macOS', processor: '3%', memory: '0.4 GB', since: 'Today 08:02' },
    { id: 'adobe', name: 'Adobe Creative Cloud Helper', note: 'Adobe Creative Cloud, closed', processor: '97%', memory: '0.2 GB', since: 'Today 09:12' },
    { id: 'zz', name: 'zzcloudsync', note: 'no app', processor: '0%', memory: '48 MB', since: '12 days ago' },
    { id: 'fake', name: 'launchd', note: 'no app', processor: '0%', memory: '9 MB', since: 'Yesterday 22:14' },
    { id: 'other', name: 'backupd-helper', note: 'part of macOS', processor: 'not shown', memory: 'not shown', since: 'not shown' },
  ];
  const portRows = [
    { id: 'p3000', port: 3000, name: 'node', note: 'no app', since: '3 days ago' },
    { id: 'p5432', port: 5432, name: 'postgres', note: 'no app', since: '12 days ago' },
    { id: 'p8080', port: 8080, name: 'com.docker.backend', note: 'Docker Desktop', since: 'Today 08:55' },
    { id: 'p49152', port: 49152, name: 'rapportd', note: 'part of macOS', since: 'Today 08:02' },
    { id: 'p49153', port: 49153, name: 'ControlCenter', note: 'part of macOS', since: 'Today 08:02' },
    { id: 'p49170', port: 49170, name: 'zzcloudsync', note: 'no app', since: '12 days ago' },
  ];

  const summary = bubble('312 processes', '<p>171 belong to 24 apps, 119 are part of macOS, and 22 belong to no app.</p><p>6 listen on a port. Pick one and I will tell you what I can.</p>');
  const portsSummary = bubble('6 listen on a port', '<p>Most are parts of macOS or Docker.</p><p><b>node</b> on port 3000 has run for 3 days. Nothing here shows whether anything uses it.</p>');

  /* Detail panels. Lines are in the order of the design: belongs to, started by, running since, now, ports. */
  const chromeDetail = { title: 'Google Chrome Helper (Renderer)', why: 'A part of Google Chrome that runs web pages.', note: 'It uses more while tabs are busy. Closing tabs gives some of it back.', items: [['Belongs to', 'Google Chrome'], ['Started by', 'Google Chrome'], ['Running since', 'Today 08:40'], ['Processor now', '9%'], ['Memory now', '1.8 GB'], ['Ports', 'none']] };
  const chromeWithNotes = { ...chromeDetail, extra: `<div class="u-mt-4">${MS.chart([30, 38, 52, 60, 66, 70, 72, 78], 'ok', 300, 56, 2)}<div class="chart-foot"><span>Memory, from my notes</span><span>Now</span></div></div>` };
  const wsDetail = { title: 'WindowServer', tag: 'Part of macOS', why: 'It draws everything on your screen.', note: 'I do not touch it. It gets busier with more windows and displays.', items: [['Belongs to', 'macOS'], ['Started by', 'launchd'], ['Running since', 'Today 08:02'], ['Processor now', '3%'], ['Memory now', '0.4 GB'], ['Ports', 'none']] };
  const nodeDetail = { title: 'node', why: 'The program that runs JavaScript outside a browser. Developers use it for local servers.', note: 'It listens on port 3000 and has run for 3 days. Nothing here shows whether anything uses it.', items: [['Belongs to', 'no app'], ['Started by', 'zsh'], ['Running since', '3 days ago'], ['Processor now', '1%'], ['Memory now', '1.1 GB'], ['Ports', '3000']] };
  const unknownDetail = { title: 'zzcloudsync', tag: 'Not recognised', why: 'I do not know this one.', note: 'It belongs to no app, and it has been running for 12 days. That is all I can say.', items: [['Belongs to', 'no app'], ['Started by', 'launchd'], ['Running since', '12 days ago'], ['Processor now', '0%'], ['Memory now', '48 MB'], ['Ports', '49170']] };
  const lookalikeDetail = { title: 'launchd', tag: 'Not recognised', tone: 'warn', why: 'I do not know this one.', note: 'Its name is the same as a part of macOS, but this one is not part of macOS. It belongs to no app.', items: [['Belongs to', 'no app'], ['Started by', 'I could not tell'], ['Running since', 'Yesterday 22:14'], ['Processor now', '0%'], ['Memory now', '9 MB'], ['Ports', 'none']] };
  const leftoverDetail = { title: 'Adobe Creative Cloud Helper', tag: 'Left behind', tone: 'warn', why: 'A part of Adobe Creative Cloud that kept running after you closed the app.', note: 'My last checkup found it at a full core in every check. That drains the battery and warms the Mac.', items: [['Belongs to', 'Adobe Creative Cloud, closed'], ['Started by', 'launchd'], ['Running since', 'Today 09:12'], ['Processor now', '97%'], ['Memory now', '0.2 GB'], ['Ports', 'none']] };
  const hiddenDetail = { title: 'backupd-helper', tag: 'Part of macOS', why: 'Part of macOS, and a part that apps like me are not allowed to look into.', note: 'I can see that it exists. I cannot see its use or when it started.', items: [['Belongs to', 'macOS'], ['Started by', 'launchd'], ['Running since', 'not shown'], ['Processor now', 'not shown'], ['Memory now', 'not shown'], ['Ports', 'not shown']] };

  const left = (section, { active = '', groupsList = [...groups, groupsMore], query = '' } = {}) => {
    if (section === 'Ports') return MS.portRows(portRows, active);
    if (section === 'All') return `${MS.searchBox(query)}${MS.processTable(rows, active)}`;
    return MS.processGroups(groupsList, active);
  };
  const screen = (section, { active = '', right, query, ...rest } = {}) =>
    view({ section, left: left(section, { active, query }), right: right || (section === 'Ports' ? portsSummary : summary), ...rest });

  /* States without the list */
  const notRead = MS.window({ active: 'processes', title: 'Processes', subtitle: 'Not read yet.', body: MS.empty({ mood: 'content', title: 'I have not looked yet', text: 'Read the list and I will show you every process, who owns it and what it listens on.', buttons: MS.button('Read the list') }) });
  const reading = MS.window({ active: 'processes', title: 'Processes', subtitle: 'Reading the list.', body: MS.empty({ mood: 'attentive', title: 'Looking at every process', text: 'This takes a couple of seconds.', buttons: MS.progress(55, 260) }) });
  const couldNot = (text) => MS.window({ active: 'processes', title: 'Processes: could not check', subtitle: 'Nothing was changed.', body: MS.empty({ mood: 'puzzled', title: 'I could not read the list', text, buttons: MS.button('Check again') }) });

  MS.page('processes', [
    { id: 'views', name: 'Views', views: [
      { name: 'By app', note: 'Helpers sit under their app. One app is open. Apps with no app of their own are under "Not part of an app".', render: () => screen('By app') },
      { name: 'All', note: 'Every process, sorted by name. Search by name or app. A figure that could not be read says "not shown", never 0.', render: () => screen('All') },
      { name: 'All, searched', note: 'Search matches the name or the owning app.', render: () => screen('All', { query: 'chrome', title: 'Processes: 9 match "chrome"' }) },
      { name: 'Ports', note: 'Every process that listens on a port, by port. Opened by "Show ports" on the Memory page.', render: () => screen('Ports') },
    ] },
    { id: 'picked', name: 'Picked', views: [
      { name: 'Known process', note: 'A fixed explanation from the app. "Show in Processes" is not shown here: the panel is already on the page.', render: () => screen('All', { active: 'chrome', right: MS.processDetail(chromeDetail) }) },
      { name: 'Known process with notes', note: 'Only a process that was among the busiest in my notes has a line.', render: () => screen('All', { active: 'chrome', right: MS.processDetail(chromeWithNotes) }) },
      { name: 'Part of macOS', note: 'Same panel, saying it is part of macOS.', render: () => screen('All', { active: 'ws', right: MS.processDetail(wsDetail) }) },
      { name: 'Dev server', note: 'No app owns it. The text never says idle or unused.', render: () => screen('Ports', { active: 'p3000', right: MS.processDetail(nodeDetail) }) },
      { name: 'Unknown process', note: 'The facts and "I do not know this one." No guess.', render: () => screen('All', { active: 'zz', right: MS.processDetail(unknownDetail) }) },
      { name: 'Name of a macOS process, but not macOS', note: 'It never borrows the real one\'s explanation.', render: () => screen('All', { active: 'fake', right: MS.processDetail(lookalikeDetail) }) },
      { name: 'Left behind', note: 'Said only because the last checkup flagged it. The page makes no judgement of its own.', render: () => screen('All', { active: 'adobe', right: MS.processDetail(leftoverDetail) }) },
      { name: 'Could not look inside', note: 'Values the app is not allowed to read say "not shown".', render: () => screen('All', { active: 'other', right: MS.processDetail(hiddenDetail) }) },
      { name: 'Picked from another page, now gone', note: 'Opened with "Show in Processes", but the process has stopped.', render: () => screen('All', { right: unsure('That one has stopped', '<p>It was running when you looked on the other page.</p><p>Pick another one from the list.</p>') }) },
    ] },
    { id: 'states', name: 'Other states', views: [
      { name: 'Not read yet', render: () => notRead },
      { name: 'Reading', render: () => reading },
      { name: 'Search finds nothing', render: () => view({ section: 'All', title: 'Processes: none match "zzzz"', left: `${MS.searchBox('zzzz')}${MS.emptyList('Nothing matches that.')}`, right: summary }) },
      { name: 'Nothing listens', note: 'Ports view when nothing listens on a port.', render: () => view({ section: 'Ports', title: 'Processes: 312 running', left: MS.emptyList('Nothing listens on a port.'), right: bubble('Nothing listens', '<p>No process is waiting for a connection right now.</p>') }) },
      { name: 'Part of the list is hidden', note: 'The note sits at the bottom left and pushes nothing aside. The cap is a limit in the settings file.', render: () => view({ section: 'All', title: 'Processes: 1,340 running', left: `${MS.processTable(rows)}<div class="split-bottom">${MS.notice('Showing the 1,000 busiest of 1,340. Some processes are not shown to apps like me.', 'warn')}</div>`, right: summary }) },
      { name: 'Could not check (permission)', note: 'One reason from the fixed set.', render: () => couldNot('I am not allowed to read the list of running processes. Allow access, then check again.') },
      { name: 'Could not check (not read)', note: 'Failed for another reason.', render: () => couldNot('I could not read the list of running processes. Try again.') },
    ] },
  ]);
})();
