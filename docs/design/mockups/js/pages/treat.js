(() => {
  const all = MS.findings;
  const sickMood = 'worried';
  const report = `<p>Your disk is the problem: 15 GB free of 256, and it has been shrinking for weeks. Processor, memory and battery look fine.</p>
    <p>I found 23.6 GB you could get back, in five places.</p>
    <p><b>Safe, 20.4 GB.</b> Build folders, Xcode build data and the npm and pnpm caches come back by themselves. The next build or download is slower.</p>
    <p><b>Careful, 3.2 GB.</b> Other build folders go to the Trash. I could not tell what made them, so look before you agree.</p>
    <p>If you are not sure where to start, pick the safe ones. Click any finding to see why it is listed and what you would lose.</p>`;

  function rx({ selected = ['build', 'xcode', 'npm', 'pnpm'], active = 'build', overlay = '' } = {}) {
    const gain = all.filter((f) => selected.includes(f.id)).reduce((sum, f) => sum + f.size, 0);
    const after = (15 + gain).toFixed(1);
    const risky = all.some((f) => f.risk === 'risky' && selected.includes(f.id));
    const careful = all.some((f) => f.risk === 'careful' && selected.includes(f.id));
    const label = risky
      ? '<span class="u-bad">Includes a Risky item. You will be asked about it separately.</span>'
      : careful
        ? 'Includes a Careful item. It goes to the Trash. Free space after treatment, once the Trash is emptied'
        : 'Free space after treatment, once the Trash is emptied';
    return MS.window({
      active: 'treat',
      title: 'Prescription',
      subtitle: 'Pick what to treat. Nothing happens until you agree.',
      action: MS.button('Select all safe', 'ghost'),
      overlay,
      body: `<div class="split"><div class="split-left">${MS.findingList(all, selected, active)}<div class="split-bottom">${MS.summary({
        label,
        figure: gain ? `15 <span class="u-mute">to</span> <span class="u-ok">${after} GB</span>` : '15 GB',
        button: MS.button('Review and treat', 'primary', !gain),
      })}</div></div>${active ? MS.detail(all.find((f) => f.id === active)) : MS.advice({ mood: MS.moodFor(MS.health('ok', 'ok', 'bad', 'ok')), title: 'Here is what I found', text: report })}</div>`,
    });
  }

  const centred = (title, subtitle, content, overlay = '') => MS.window({ active: 'treat', title, subtitle, body: content, overlay });
  const partialPage = (overlay = '') => centred('Treatment partly done', 'Written to your record.', MS.empty({ mood: sickMood, title: '2 of 4 items treated', text: 'Xcode build data could not be removed. Nothing in it was changed.', buttons: MS.buttons(MS.button('Try again'), MS.button('Leave it', 'ghost'), MS.button('See what happened', 'quiet')) }), overlay);
  const happened = [['Build folders', 'Deleted'], ['npm cache', 'Deleted'], ['Xcode build data', 'Not removed. Nothing in it was changed.'], ['pnpm store', 'Already gone, nothing to do.']];

  MS.page('treat', [
    { id: 'picking', name: 'Picking', views: [
      { id: 'picked', name: 'Safe ones picked', note: 'Usual start. Careful items are never picked for you.', render: () => rx() },
      { id: 'none', name: 'Nothing picked', note: 'Nothing is opened yet: the doctor sums up the report. The bubble scrolls when the words do not fit.', render: () => rx({ selected: [], active: null }) },
      { id: 'careful', name: 'Careful picked', note: 'The total box says it goes to the Trash, without moving anything.', render: () => rx({ selected: ['build', 'other'], active: 'other' }) },
    ] },
    { id: 'consent', name: 'Consent', views: [
      { id: 'confirm', name: 'Confirm', note: 'One confirmation for Safe items. They are deleted for good.', render: () => rx({ overlay: MS.dialog({ mood: 'overjoyed', title: 'Delete 4 items, 20.4 GB?', text: 'These are deleted for good. They rebuild or download again by themselves.', extra: MS.lines([['Build folders', '9.8 GB'], ['Xcode build data', '6.3 GB'], ['npm cache', '2.4 GB'], ['pnpm store', '1.9 GB']]), buttons: MS.buttons(MS.button('Delete 4 items'), MS.button('Not now', 'ghost')) }) }) },
      { id: 'confirm-careful', name: 'Confirm, Careful', note: 'Careful items go to the Trash. The dialog says what can be lost.', render: () => rx({ selected: ['other'], active: 'other', overlay: MS.dialog({ mood: 'attentive', title: 'Move 2 folders to the Trash?', text: 'I could not tell what made these folders. If they hold something you made, it is gone once you empty the Trash.', extra: MS.lines([['scratch-tool', '1.9 GB'], ['notes-app', '1.3 GB']]), buttons: MS.buttons(MS.button('Move to Trash'), MS.button('Keep them', 'ghost')) }) }) },
    ] },
    { id: 'results', name: 'Treatment and results', views: [
      { id: 'treating', name: 'Treating', note: 'Work in progress.', render: () => centred('Treating', 'Please keep MacStetho open.', MS.empty({ mood: 'overjoyed', title: 'Clearing Xcode build data', text: '2 of 4 items. Stopping keeps what is already done.', buttons: `${MS.progress(50)}${MS.button('Stop after this item', 'ghost')}` })) },
      { id: 'done', name: 'Done', note: 'Everything worked.', render: () => centred('Treatment done', 'Written to your record.', MS.empty({ mood: 'overjoyed', title: '20.4 GB freed. 3.2 GB waits in the Trash.', text: 'Your disk should now have about 35.4 GB free. Empty the Trash yourself to get the rest.', buttons: MS.buttons(MS.button('Done')) })) },
      { id: 'after-done', name: 'After treatment', note: 'What the page shows once Done is pressed. The old list is not shown, so nothing stale can be picked again. A new checkup brings the list back.', render: () => centred('Prescription', 'Treated just now.', MS.empty({ title: 'Run a checkup to see what is left', text: 'What I showed you was from before the treatment, so I will not list it again.', buttons: MS.buttons(MS.button('Run checkup')) })) },
      { id: 'partial', name: 'Partly failed', note: 'A short summary and what to do next. The item by item list is not on the page, so it can never overflow: "See what happened" opens it.', render: partialPage },
      { id: 'partial-details', name: 'Partly failed, details', note: 'The item by item list in a dialog. The list scrolls inside the dialog when there are many items, and the Close button stays put. An item already gone is a line, not a failure.', render: () => partialPage(MS.dialog({ mood: sickMood, title: 'What happened', text: 'Written to your record. Nothing outside this list was changed.', extra: `<div class="dialog-scroll">${MS.lines(happened)}</div>`, buttons: MS.buttons(MS.button('Close')) })) },
      { id: 'refused-list', name: 'Ignore list unreadable', note: 'Cleanup is off. Nothing was changed.', render: () => centred('Prescription', 'Nothing was changed.', MS.empty({ mood: sickMood, title: 'I cannot treat anything right now', text: 'I cannot read your ignore list, so I will not remove anything.', buttons: MS.buttons(MS.button('Try again'), MS.button('Start a new list', 'ghost')) })) },
      { id: 'refused-record', name: 'Record not writable', note: 'Cleanup is off. Nothing was changed.', render: () => centred('Prescription', 'Nothing was changed.', MS.empty({ mood: sickMood, title: 'I cannot write to your record', text: 'I will not remove anything I cannot write down.', buttons: MS.buttons(MS.button('Try again')) })) },
      { id: 'clear', name: 'Nothing to treat', note: 'Empty state.', render: () => centred('Prescription', 'Checked 2 minutes ago.', MS.empty({ title: 'Nothing to treat', text: 'I found nothing worth removing. 3 findings are ignored.', buttons: MS.buttons(MS.button('Check again'), MS.button('See ignored', 'ghost')) })) },
    ] },
  ]);
})();
