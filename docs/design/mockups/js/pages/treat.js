(() => {
  const all = MS.findings;
  const sickMood = 'worried';
  const report = `<p>Your disk is the problem: 15 GB free of 256, and it has been shrinking for weeks. Processor, memory and battery look fine.</p>
    <p>I found 39.6 GB you could get back, in four places.</p>
    <p><b>Safe, 10.4 GB.</b> Xcode build data rebuilds by itself. The used installers belong to apps you already have.</p>
    <p><b>Careful, 18.2 GB.</b> Old build folders come back when you download the packages again. That takes time and internet.</p>
    <p><b>Risky, 11.0 GB.</b> The phone backup may be your only copy. I will never pick it for you.</p>
    <p>If you are not sure where to start, pick the safe ones. Click any finding to see why it is listed and what you would lose.</p>`;

  function rx({ selected = ['build', 'xcode', 'installers'], active = 'build', overlay = '' } = {}) {
    const gain = all.filter((f) => selected.includes(f.id)).reduce((sum, f) => sum + f.size, 0);
    const after = (15 + gain).toFixed(1);
    const risky = all.some((f) => f.risk === 'risky' && selected.includes(f.id));
    return MS.window({
      active: 'treat',
      title: 'Prescription',
      subtitle: 'Pick what to treat. Nothing happens until you agree.',
      action: MS.button('Select all safe', 'ghost'),
      overlay,
      body: `<div class="split"><div class="split-left">${MS.findingList(all, selected, active)}<div class="split-bottom">${MS.summary({
        label: risky ? '<span class="u-bad">Includes a Risky item. You will be asked about it separately.</span>' : 'Free space after treatment, once the Trash is emptied',
        figure: gain ? `15 <span class="u-mute">to</span> <span class="u-ok">${after} GB</span>` : '15 GB',
        button: MS.button('Review and treat', 'primary', !gain),
      })}</div></div>${active ? MS.detail(all.find((f) => f.id === active)) : MS.advice({ mood: MS.moodFor(MS.health('ok', 'ok', 'bad', 'ok')), title: 'Here is what I found', text: report })}</div>`,
    });
  }

  const centred = (title, subtitle, content) => MS.window({ active: 'treat', title, subtitle, body: content });

  MS.page('treat', [
    { id: 'picking', name: 'Picking', views: [
      { id: 'picked', name: 'Safe ones picked', note: 'Usual start. Risky items are never picked for you.', render: () => rx() },
      { id: 'none', name: 'Nothing picked', note: 'Nothing is opened yet: the doctor sums up the report. The bubble scrolls when the words do not fit.', render: () => rx({ selected: [], active: null }) },
      { id: 'risky', name: 'Risky picked', note: 'The total box warns, without moving anything.', render: () => rx({ selected: ['build', 'backup'], active: 'backup' }) },
    ] },
    { id: 'consent', name: 'Consent', views: [
      { id: 'confirm', name: 'Confirm', note: 'One confirmation for Safe and Careful items.', render: () => rx({ overlay: MS.dialog({ mood: 'overjoyed', title: 'Treat 3 items, 28.6 GB?', text: 'Build folders and Xcode data are deleted for good and rebuild themselves. Installers go to the Trash.', extra: MS.lines([['Old build folders', '18.2 GB'], ['Xcode build data', '6.3 GB'], ['Used installers, to Trash', '4.1 GB']]), buttons: MS.buttons(MS.button('Treat 3 items'), MS.button('Not now', 'ghost')) }) }) },
      { id: 'confirm-risky', name: 'Second confirm', note: 'Risky items get their own second confirmation.', render: () => rx({ selected: ['backup'], active: 'backup', overlay: MS.dialog({ mood: 'attentive', tone: 'bad', title: 'Move the phone backup to the Trash?', text: 'This backup is from October 2025. Once you empty the Trash, it cannot be brought back.', extra: `<label class="confirm-check">${MS.checkbox(false)}<span>I have another copy, or I do not need it</span></label>`, buttons: MS.buttons(MS.button('Keep it'), MS.button('Move to Trash', 'danger')) }) }) },
    ] },
    { id: 'results', name: 'Treatment and results', views: [
      { id: 'treating', name: 'Treating', note: 'Work in progress.', render: () => centred('Treating', 'Please keep MacStetho open.', MS.empty({ mood: 'overjoyed', title: 'Clearing Xcode build data', text: '2 of 3 items. Stopping keeps what is already done.', buttons: `${MS.progress(64)}${MS.button('Stop after this item', 'ghost')}` })) },
      { id: 'done', name: 'Done', note: 'Everything worked.', render: () => centred('Treatment done', 'Written to your record.', MS.empty({ mood: 'overjoyed', title: '24.5 GB freed. 4.1 GB waits in the Trash.', text: 'Your disk now has 39.5 GB free. Empty the Trash to get the rest.', buttons: MS.buttons(MS.button('Empty Trash'), MS.button('Undo what is in Trash', 'ghost'), MS.button('See record', 'quiet')) })) },
      { id: 'partial', name: 'Partly failed', note: 'Says what was not done and why. No guessing.', render: () => centred('Treatment partly done', 'Written to your record.', MS.empty({ mood: sickMood, title: '2 of 3 items treated', text: 'Xcode build data was not cleared because Xcode is open. Nothing in it was touched.', buttons: MS.buttons(MS.button('Quit Xcode and retry'), MS.button('Leave it', 'ghost')) })) },
      { id: 'clear', name: 'Nothing to treat', note: 'Empty state.', render: () => centred('Prescription', 'Checked 2 minutes ago.', MS.empty({ title: 'Nothing to treat', text: 'I found nothing worth removing. 3 findings are ignored.', buttons: MS.buttons(MS.button('Check again'), MS.button('See ignored', 'ghost')) })) },
    ] },
  ]);
})();
