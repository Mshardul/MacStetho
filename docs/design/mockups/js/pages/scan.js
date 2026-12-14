(() => {
  const blocked = MS.health('ok', 'ok', 'unknown', 'ok');
  blocked.disk = { ...blocked.disk, action: 'Allow access' };
  const treatButtons = MS.buttons(MS.button('See prescription', 'dark'), MS.button('Later', 'outline-dark'));
  const critical = MS.health('bad', 'warn', 'bad', 'ok');

  /* The first build: only the disk can be checked, and there is no history or treatment yet. */
  const later = { state: 'none', value: '' };
  const only = (disk) => ({ processor: later, memory: later, disk, battery: later });
  const first = ({ disk, title, say, text, notice }) => MS.homeScreen({ areas: only(disk), title, notice, card: '', say: MS.speech(say, text) });
  const alone = 'It is the only thing I can check so far.';
  const fineDisk = { disk: MS.area.disk.ok, title: 'Your disk is in good health', say: 'Your disk looks fine.', text: alone };

  MS.page('scan', [
    { id: 'first-build', name: 'First build', views: [
      { name: 'Disk fine', note: 'The other areas are greyed out and do not affect the doctor.', render: () => first(fineDisk) },
      { name: 'Disk needs attention', render: () => first({ disk: MS.area.disk.warn, title: 'Your disk needs care', say: 'Your disk is running low.', text: `Updates and large files need room. ${alone}` }) },
      { name: 'Disk serious', render: () => first({ disk: MS.area.disk.bad, title: 'Your disk needs care', say: 'Your disk is almost full.', text: `macOS may be unable to update, and apps may fail to save. ${alone}` }) },
      { name: 'No permission', render: () => first({ disk: { ...MS.area.disk.unknown, action: 'Allow access' }, title: 'I could not check your disk', say: 'I could not check your disk.', text: 'Allow access, then check again.' }) },
      { name: 'Could not read', note: 'Failed for another reason: no button on the picture.', render: () => first({ disk: { state: 'unknown', value: 'Not read' }, title: 'I could not check your disk', say: 'I could not check your disk.', text: 'Try again. Nothing was changed.' }) },
      { name: 'Disk check switched off', note: 'Turned off in the settings file.', render: () => first({ disk: { state: 'off', value: '' }, title: 'Nothing was checked', say: 'There is nothing to look at.', text: 'The disk check is switched off in your settings file.' }) },
      { name: 'Settings file problem', note: 'The message sits at the bottom left, in empty space.', render: () => first({ ...fineDisk, notice: MS.notice('Your settings file could not be read. The usual limits are in use.', 'warn') }) },
      { name: 'A page that is not built', render: () => MS.window({ active: 'processor', title: 'Processor', body: MS.empty({ title: 'Not built yet', text: 'I cannot look at this yet. It is coming.' }) }) },
    ] },
    { id: 'results', name: 'Health', views: [
      { id: 'well', name: 'All well', note: 'Nothing needs attention: content face.', render: () => MS.homeScreen({ areas: MS.health('ok', 'ok', 'ok', 'ok'), title: 'Your Mac is in good health', say: MS.speech('Nothing to treat today.', 'I looked at all four areas. I will tell you if something changes.') }) },
      { id: 'one', name: '1 area', note: 'One area needs attention: worried face.', render: () => MS.homeScreen({ areas: MS.health('ok', 'ok', 'bad', 'ok'), title: 'Your disk needs care', say: MS.speech('Your disk is the problem.', '15 GB left, and it has been shrinking for weeks. 28.6 GB can come back with little risk.', treatButtons) }) },
      { id: 'two', name: '2 areas', note: 'Two areas: still the worried face.', render: () => MS.homeScreen({ areas: MS.health('ok', 'warn', 'bad', 'ok'), title: 'Two parts need care', say: MS.speech('Disk and memory are struggling.', 'Start with the disk. A dev server idle for 3 days is also holding memory.', treatButtons) }) },
      { id: 'three', name: '3 areas', note: 'Three or more: pleading face.', render: () => MS.homeScreen({ areas: critical, title: 'Your Mac needs help', say: MS.speech('Please do not leave it like this.', 'A process is stuck, memory is nearly full and the disk is almost out of room.', treatButtons) }) },
      { id: 'off', name: 'Mood switch off', note: 'Same three problems, with "mood follows health" turned off: the doctor stays content, the words do not change.', render: () => MS.homeScreen({ areas: critical, follows: false, title: 'Your Mac needs help', say: MS.speech('Three parts need care.', 'A process is stuck, memory is nearly full and the disk is almost out of room.', treatButtons) }) },
      { id: 'blocked', name: 'Could not check', note: 'Permission refused: puzzled face, and the button to fix it sits on the picture, at the part that is missing.', render: () => MS.homeScreen({ areas: blocked, title: 'I could not check your disk', say: MS.speech('Three areas look fine.', 'I cannot say anything about the disk until you allow access.'), card: MS.chartCard({ title: 'Memory used', values: [56, 58, 55, 57, 56, 54, 55, 56], tone: 'ok', from: '1 hour ago', to: 'Now' }) }) },
    ] },
    { id: 'checkup', name: 'First run and checking', views: [
      { id: 'first', name: 'First run', note: 'Before any checkup.', render: () => MS.window({ active: 'home', title: 'Welcome', subtitle: 'Nothing has been checked yet.', body: MS.empty({ title: 'Shall I take a look?', text: 'A checkup only reads. Nothing is deleted, quit or paused unless you say so, and nothing about your files leaves this Mac.', buttons: MS.buttons(MS.button('Run first checkup'), MS.button('What gets checked?', 'ghost')) }) }) },
      { id: 'checking', name: 'Checking', note: 'While a checkup runs.', render: () => MS.window({ active: 'home', title: 'Checking your Mac', subtitle: 'You can keep working.', action: MS.button('Stop', 'ghost'), body: MS.empty({ title: 'Listening to your disk', text: 'Processor and memory are done. Looking through folders now.', buttons: MS.progress(62) }) }) },
      { id: 'reopen', name: 'TODO: next launch', note: 'What opens after the first checkup. To be completed by the author before it is planned or built.', render: () => MS.window({ active: 'home', title: 'TODO', subtitle: 'Not designed yet.', body: '<div class="card card-pad placeholder">TODO: what you see when you open the app after the first checkup.</div>' }) },
    ] },
  ]);
})();
