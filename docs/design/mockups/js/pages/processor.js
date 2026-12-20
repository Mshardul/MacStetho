(() => {
  const well = MS.health('ok', 'ok', 'ok', 'ok');
  const busy = MS.health('bad', 'ok', 'ok', 'ok');

  const bubble = (areas, title, text) => MS.advice({ mood: MS.moodFor(areas), title, text });
  const view = (options) => MS.splitView({ subtitle: 'Updated just now.', ...options });
  const quit = MS.button('Quit');
  const force = MS.button('Force quit', 'ghost');

  /* Rows: names are the executable file names; notes say only what the app can know. */
  const chrome = { id: 'chrome', name: 'Google Chrome Helper (Renderer)', note: 'Google Chrome', percent: 9, value: '9%' };
  const code = { id: 'code', name: 'Code Helper (Renderer)', note: 'Visual Studio Code', percent: 6, value: '6%' };
  const slack = { id: 'slack', name: 'Slack Helper (Renderer)', note: 'Slack', percent: 3, value: '3%' };
  const ws = { id: 'ws', name: 'WindowServer', note: 'part of macOS', percent: 3, value: '3%' };
  const dropbox = { id: 'dropbox', name: 'Dropbox', note: '', percent: 2, value: '2%' };
  const calmApps = [chrome, code, slack, ws, dropbox];
  const stuckChrome = { ...chrome, percent: 97, value: '97%', tone: 'warn' };
  const stuckApps = [stuckChrome, code, slack, ws];
  const leftover = { id: 'helper', name: 'Adobe Creative Cloud Helper', note: 'Adobe Creative Cloud is closed', percent: 97, value: '97%', tone: 'warn' };
  const leftoverApps = [leftover, code, slack, ws];

  /* Detail panels. Each has a link to the Processes page and nothing that changes anything. */
  const show = [MS.button('Show in Processes', 'quiet')];
  const chromeDetail = { title: 'Google Chrome Helper (Renderer)', why: 'A part of Google Chrome that runs web pages.', note: 'It is using a little now, and that is normal.', items: [['Belongs to', 'Google Chrome'], ['Running since', '08:40'], ['Processor now', '9%'], ['Average since start', '6%']], links: show };
  const stuckChromeDetail = { title: 'Google Chrome Helper (Renderer)', tag: 'Stuck', tone: 'warn', why: 'A part of Google Chrome that runs web pages.', note: 'It was at a full core in all five of my checks. That drains the battery and warms the Mac.', items: [['Belongs to', 'Google Chrome'], ['Running since', '08:40'], ['Processor now', '97%'], ['Average since start', '64%']], links: show };
  const systemDetail = { title: 'WindowServer', tag: 'Part of macOS', why: 'It draws everything on your screen.', note: 'I do not touch it. It gets busier with more windows and displays.', items: [['Belongs to', 'macOS'], ['Running since', '08:02'], ['Processor now', '3%'], ['Average since start', '3%']], links: show };
  const leftoverDetail = { title: 'Adobe Creative Cloud Helper', tag: 'Left behind', tone: 'warn', why: 'A part of Adobe Creative Cloud that kept running after you closed the app.', note: 'It was at a full core in all five of my checks. That drains the battery and warms the Mac.', items: [['Belongs to', 'Adobe Creative Cloud, closed'], ['Running since', '09:12'], ['Processor now', '97%'], ['Average since start', '71%']], links: show };

  /* Later: history and Quit */
  const calmLine = [22, 18, 30, 24, 20, 26, 21, 19, 28, 23, 22, 23];
  const stuckLine = [24, 22, 30, 62, 94, 97, 96, 98, 97, 96, 97, 97];
  const helper = { title: 'Adobe Creative Cloud Helper', risk: 'careful', why: 'A part of Adobe Creative Cloud that kept running after you closed the app. It has used a full core.', lose: 'Quitting is usually harmless here. If Adobe Creative Cloud was still saving something, that work may be lost.', items: [['Belongs to', 'Adobe Creative Cloud, closed'], ['Running since', '09:12'], ['Processor', '97%']] };
  const system = { title: 'WindowServer', why: 'Part of macOS. It draws everything on your screen.', lose: 'It cannot be quit from MacStetho. It gets busier with more windows and displays.', items: [['Belongs to', 'macOS'], ['Processor', '3%']] };
  const processor = ({ stuck, active = '', right, overlay } = {}) => view({
    active: 'processor',
    title: stuck ? 'Processor: stuck at 97%' : 'Processor: calm at 23%',
    overlay,
    left: `${MS.history({ title: 'Processor use', values: stuck ? stuckLine : calmLine, tone: stuck ? 'bad' : 'ok', from: '1 hour ago', to: 'Now' })}${MS.usage(stuck ? leftoverApps : calmApps, active)}`,
    right: right || (stuck
      ? bubble(busy, 'One thing is stuck', '<p><b>Adobe Creative Cloud Helper</b> has used a full core, though Adobe Creative Cloud is closed.</p><p>This drains the battery and warms the Mac.</p><p>Click it to see more.</p>')
      : bubble(well, 'All quiet', '<p>Nothing has stayed high in the last hour.</p><p>Short bursts are normal and I do not count them.</p>')),
  });

  /* First build: point in time only. No graph, no history, no Quit, Force quit or Pause. */
  const later = 'Later: not in the first build.';
  /* Axis: values top to bottom, and times along the bottom. About one time for every 90 px of chart width. */
  const percentAxis = ['100%', '75%', '50%', '25%', '0%'];
  const days = ['Mon 09:00', 'Mon 21:00', 'Tue 09:00', 'Tue 21:00', 'Wed 09:00', 'Now'];
  const noPoints = (have) => MS.emptyHistory({ title: 'Processor use, from saved checkups', have, yTicks: percentAxis });
  const first = ({ title, apps, active = '', right }) => view({ active: 'processor', title, left: `${noPoints(0)}${MS.usage(apps, active)}`, right });
  const notChecked = MS.window({ active: 'processor', title: 'Processor', subtitle: 'Not checked yet.', body: MS.empty({ mood: 'content', title: 'I have not looked yet', text: 'Run a checkup and I will tell you what is using the processor.', buttons: MS.button('Run checkup') }) });
  const couldNot = (text) => MS.window({ active: 'processor', title: 'Processor: could not check', subtitle: 'Nothing was changed.', body: MS.empty({ mood: 'puzzled', title: 'I could not check the processor', text, buttons: MS.button('Check again') }) });

  MS.page('processor', [
    { id: 'first', name: 'First build', views: [
      { name: 'Not checked yet', render: () => notChecked },
      { name: 'Calm', render: () => first({ title: 'Processor: calm at 23%', apps: calmApps, right: bubble(well, 'All quiet', '<p>Nothing stayed high in my checks.</p><p>Short bursts are normal and I do not count them.</p>') }) },
      { name: 'Something stuck', note: 'The offender is first, in the warning tone. Its app is open.', render: () => first({ title: 'Processor: one thing stuck', apps: stuckApps, right: bubble(busy, 'One thing is stuck', '<p><b>Google Chrome Helper (Renderer)</b> stayed at a full core in all five of my checks.</p><p>Click it to see more.</p>') }) },
      { name: 'App picked', note: 'No Quit buttons.', render: () => first({ title: 'Processor: calm at 23%', apps: calmApps, active: 'chrome', right: MS.processDetail(chromeDetail) }) },
      { name: 'Stuck app picked', note: 'Its app is open.', render: () => first({ title: 'Processor: one thing stuck', apps: stuckApps, active: 'chrome', right: MS.processDetail(stuckChromeDetail) }) },
      { name: 'Part of macOS picked', note: 'Same panel, saying it is part of macOS.', render: () => first({ title: 'Processor: calm at 23%', apps: calmApps, active: 'ws', right: MS.processDetail(systemDetail) }) },
      { name: 'Leftover helper picked', note: 'The app it belongs to is known to be closed.', render: () => first({ title: 'Processor: one thing stuck', apps: leftoverApps, active: 'helper', right: MS.processDetail(leftoverDetail) }) },
      { name: 'Could not check (permission)', note: 'One reason from the fixed set.', render: () => couldNot('I am not allowed to read the list of running apps. Allow access, then check again.') },
      { name: 'Could not check (not read)', note: 'Failed for another reason.', render: () => couldNot('I could not read the list of running apps. Try again.') },
    ] },
    { id: 'trends', name: 'History', views: [
      { name: 'Graph', note: 'Whole-Mac use from saved checkups, with values on the left and times along the bottom. Drawn only with 3 or more points.', render: () => view({ active: 'processor', title: 'Processor: calm at 23%', left: `${MS.history({ title: 'Processor use, from saved checkups', values: calmLine, tone: 'ok', yTicks: percentAxis, xTicks: days, range: '1 week', ranges: ['1 day', '1 week', 'All'] })}${MS.usage(calmApps)}`, right: bubble(well, 'All quiet', '<p>Nothing stayed high in my checks.</p><p>Short bursts are normal and I do not count them.</p>') }) },
      { name: 'Not enough points', note: 'The message sits over the empty chart and says how many more it needs.', render: () => view({ active: 'processor', title: 'Processor: calm at 23%', left: `${noPoints(1)}${MS.usage(calmApps)}`, right: bubble(well, 'All quiet', '<p>Nothing stayed high in my checks.</p>') }) },
    ] },
    { id: 'later', name: 'Later', views: [
      { name: 'Calm', note: later, render: () => processor() },
      { name: 'Something stuck', note: later, render: () => processor({ stuck: true }) },
      { name: 'App picked', note: `${later} Why it is high, what quitting costs, and the two ways to stop it.`, render: () => processor({ stuck: true, active: 'helper', right: MS.detail(helper, [quit, force]) }) },
      { name: 'Part of macOS picked', note: `${later} No quit buttons.`, render: () => processor({ active: 'ws', right: MS.detail(system) }) },
      { name: 'First day, no history', note: later, render: () => processor({ right: bubble(well, 'I have just started taking notes', '<p>Trends need a few days of notes.</p><p>Until then I show what is happening now.</p>') }) },
    ] },
  ]);
})();
