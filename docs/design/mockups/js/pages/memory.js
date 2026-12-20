(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const full = MS.health('ok', 'bad', 'ok', 'ok');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView({ subtitle: 'Updated just now.', ...options });
  const quit = MS.button('Quit');
  const force = MS.button('Force quit', 'ghost');

  /* Rows: names are the executable file names; notes say only what the app can know. */
  const serverNote = 'running for 3 days, port 3000';
  const calmRows = [
    { id: 'chrome', name: 'Google Chrome Helper (Renderer)', note: 'Google Chrome', percent: 22, value: '1.8 GB' },
    { id: 'code', name: 'Code Helper (Renderer)', note: 'Visual Studio Code', percent: 16, value: '1.3 GB' },
    { id: 'kernel', name: 'kernel_task', note: 'part of macOS', percent: 15, value: '1.2 GB' },
    { id: 'docker', name: 'com.docker.backend', note: 'Docker Desktop', percent: 11, value: '0.9 GB' },
    { id: 'slack', name: 'Slack Helper (Renderer)', note: 'Slack', percent: 6, value: '0.5 GB' },
  ];
  const swapRows = [
    { id: 'chrome', name: 'Google Chrome Helper (Renderer)', note: 'Google Chrome', percent: 30, value: '2.4 GB', tone: 'warn' },
    { id: 'code', name: 'Code Helper (Renderer)', note: 'Visual Studio Code', percent: 20, value: '1.6 GB' },
    { id: 'server', name: 'node', note: serverNote, percent: 14, value: '1.1 GB', tone: 'bad' },
    { id: 'docker', name: 'com.docker.backend', note: 'Docker Desktop', percent: 12, value: '1.0 GB' },
    { id: 'kernel', name: 'kernel_task', note: 'part of macOS', percent: 16, value: '1.3 GB' },
  ];
  const swapTitle = 'Memory: swapping heavily';
  const swapSubtitle = '7.4 of 8 GB used, 3.1 GB moved to disk.';
  const serverText = 'A <b>node</b> process is running for 3 days, holding 1.1 GB, on port 3000. Nothing here shows whether anything uses it.';

  /* First build: point in time only. No graph, no history, no growth, no Quit or Force quit. */
  const later = 'Later: not in the first build.';
  const serverFirst = { title: 'node', tag: 'Dev server', tone: 'warn', why: 'It is running for 3 days, holding 1.1 GB, on port 3000.', note: 'Nothing here shows whether anything uses it.', items: [['Memory now', '1.1 GB'], ['Running for', '3 days'], ['Port', '3000']], links: [MS.button('Show ports', 'quiet'), MS.button('Show in Processes', 'quiet')] };
  /* Axis: values top to bottom, and times along the bottom. About one time for every 90 px of chart width. */
  const memoryAxis = ['8 GB', '6 GB', '4 GB', '2 GB', '0'];
  const swapAxis = ['4 GB', '3 GB', '2 GB', '1 GB', '0'];
  const days = ['Mon 09:00', 'Mon 21:00', 'Tue 09:00', 'Tue 21:00', 'Wed 09:00', 'Now'];
  const noPoints = (have) => MS.emptyHistory({ title: 'Memory used, from saved checkups', have, yTicks: memoryAxis });
  const week = { range: '1 week', ranges: ['1 day', '1 week', 'All'] };
  const firstMemory = ({ title, subtitle = 'Updated just now.', rows, active = '', right }) => view({ active: 'memory', title, subtitle, left: `${noPoints(0)}${MS.usage(rows, active)}`, right });
  const notChecked = MS.window({ active: 'memory', title: 'Memory', subtitle: 'Not checked yet.', body: MS.empty({ mood: 'content', title: 'I have not looked yet', text: 'Run a checkup and I will tell you what is filling your memory.', buttons: MS.button('Run checkup') }) });
  const couldNot = MS.window({ active: 'memory', title: 'Memory: could not check', subtitle: 'Nothing was changed.', body: MS.empty({ mood: 'puzzled', title: 'I could not check the memory', text: 'I could not read how much memory is in use. Try again.', buttons: MS.button('Check again') }) });

  /* Later: history and Quit */
  const server = { title: 'node', risk: 'careful', why: serverText, lose: 'It stops serving. Start it again from the project when you need it.', items: [['Memory now', '1.1 GB'], ['Running for', '3 days'], ['Port', '3000']] };
  const memory = ({ active = '', right, overlay } = {}) => view({
    active: 'memory',
    title: swapTitle,
    subtitle: swapSubtitle,
    overlay,
    left: `${MS.history({ title: 'Memory pressure', values: [46, 50, 55, 58, 66, 70, 74, 82, 85, 88, 90, 92], tone: 'bad', from: '1 hour ago', to: 'Now' })}${MS.usage(swapRows, active)}`,
    right: right || bubble(full, 'Memory is full', `<p>Your Mac is using the disk as extra memory, which makes everything slow. The disk is already tight.</p><p>${serverText}</p>`),
  });

  const quitDialog = MS.dialog({ mood: 'overjoyed', title: 'Quit node?', text: 'This frees about 1.1 GB. Anything it has not saved is lost.', extra: MS.lines([['node', '1.1 GB']]), buttons: MS.buttons(MS.button('Quit'), MS.button('Not now', 'ghost')) });
  const forceDialog = MS.dialog({ mood: 'attentive', title: 'It did not quit. Force quit?', text: 'Force quit stops it at once, without a chance to save.', buttons: MS.buttons(MS.button('Force quit', 'danger'), MS.button('Leave it running', 'ghost')) });

  MS.page('memory', [
    { id: 'first', name: 'First build', views: [
      { name: 'Not checked yet', render: () => notChecked },
      { name: 'Calm', render: () => firstMemory({ title: 'Memory: 6.3 of 8 GB used', rows: calmRows, right: bubble(well, 'All quiet', '<p>Your Mac has enough memory for what is open.</p><p>Little has been moved to disk.</p>') }) },
      { name: 'Swapping heavily', render: () => firstMemory({ title: swapTitle, subtitle: swapSubtitle, rows: swapRows, right: bubble(full, 'Memory is full', `<p>Your Mac is using the disk as extra memory, which makes everything slow.</p><p>${serverText}</p><p>Click it to see more.</p>`) }) },
      { name: 'Forgotten server picked', note: 'No Quit buttons. The text never claims it is unused.', render: () => firstMemory({ title: swapTitle, subtitle: swapSubtitle, rows: swapRows, active: 'server', right: MS.processDetail(serverFirst) }) },
      { name: 'Could not check', note: 'Failed to read. Nothing was changed.', render: () => couldNot },
    ] },
    { id: 'trends', name: 'History', views: [
      { name: 'Graph', note: 'Memory used from saved checkups, with values on the left and times along the bottom. Drawn only with 3 or more points.', render: () => view({ active: 'memory', title: swapTitle, subtitle: swapSubtitle, left: `${MS.history({ title: 'Memory used, from saved checkups', values: [46, 50, 55, 58, 66, 70, 74, 82], tone: 'bad', yTicks: memoryAxis, xTicks: days, ...week })}${MS.usage(swapRows)}`, right: bubble(full, 'Memory is full', `<p>Your Mac is using the disk as extra memory, which makes everything slow.</p>`) }) },
      { name: 'Not enough points', note: 'The message sits over the empty chart and says how many more it needs.', render: () => view({ active: 'memory', title: 'Memory: 6.3 of 8 GB used', left: `${noPoints(2)}${MS.usage(calmRows)}`, right: bubble(well, 'All quiet', '<p>Your Mac has enough memory for what is open.</p>') }) },
      { name: 'Swap trend', note: 'A finding from stored points. Needs 5 points over at least 2 days. No actions.', render: () => view({ active: 'memory', title: swapTitle, subtitle: swapSubtitle, left: `${MS.history({ title: 'Swap used, from saved checkups', values: [35, 40, 50, 65, 72, 77], tone: 'bad', yTicks: swapAxis, xTicks: days, ...week })}${MS.usage(swapRows)}`, right: bubble(full, 'Swap is rising', '<p>Swap went from 1.4 to 3.1 GB over 3 days.</p><p>Your Mac is using the disk as extra memory.</p>') }) },
      { name: 'Growth finding', note: 'Names the process and its app. Never says idle. No Quit buttons.', render: () => view({ active: 'memory', title: swapTitle, subtitle: swapSubtitle, left: `${MS.history({ title: 'Memory used, from saved checkups', values: [46, 50, 55, 58, 66, 70, 74, 82], tone: 'bad', yTicks: memoryAxis, xTicks: days, ...week })}${MS.usage(swapRows, 'server')}`, right: MS.processDetail({ title: 'node', tag: 'Grown', tone: 'warn', why: 'It has grown from 400 MB to 1.1 GB over 3 days.', note: 'It is running on port 3000. Nothing here shows whether anything uses it.', items: [['Memory now', '1.1 GB'], ['Running for', '3 days'], ['Port', '3000']] }) }) },
    ] },
    { id: 'memory', name: 'Later: readings', views: [
      { name: 'Full', note: later, render: () => memory() },
      { name: 'Forgotten server picked', note: later, render: () => memory({ active: 'server', right: MS.detail(server, [quit, force]) }) },
    ] },
    { id: 'quitting', name: 'Later: quitting', views: [
      { name: 'Quit', note: `${later} Careful level: one confirmation.`, render: () => memory({ active: 'server', right: MS.detail(server, [quit, force]), overlay: quitDialog }) },
      { name: 'Would not quit', note: later, render: () => memory({ active: 'server', right: MS.detail(server, [quit, force]), overlay: forceDialog }) },
      { name: 'Quit done', note: later, render: () => MS.window({ active: 'memory', title: 'Memory: 6.3 of 8 GB used', subtitle: 'Written to your record.', body: MS.empty({ mood: 'overjoyed', title: '1.1 GB given back', text: 'node has stopped. Start it from the project when you need it again.', buttons: MS.buttons(MS.button('Done'), MS.button('See record', 'quiet')) }) }) },
    ] },
  ]);
})();
