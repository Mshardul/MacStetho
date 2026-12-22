/* Made-up data only. Scenarios are built from these pieces. */
MS.area = {
  processor: { ok: { state: 'ok', value: 'Calm at 23%' }, warn: { state: 'warn', value: 'Busy at 81%' }, bad: { state: 'bad', value: 'Stuck at 97%' } },
  memory: { ok: { state: 'ok', value: '4.1 of 8 GB used' }, warn: { state: 'warn', value: 'Nearly full' }, bad: { state: 'bad', value: 'Swapping heavily' } },
  disk: { ok: { state: 'ok', value: '98 GB free of 256' }, warn: { state: 'warn', value: '31 GB free of 256' }, bad: { state: 'bad', value: '15 GB free of 256' }, unknown: { state: 'unknown', value: 'No disk access' } },
  battery: { ok: { state: 'ok', value: '88% capacity' }, warn: { state: 'warn', value: '74% capacity' }, bad: { state: 'bad', value: 'Service recommended' } },
};

MS.health = (processor, memory, disk, battery) => ({
  processor: MS.area.processor[processor],
  memory: MS.area.memory[memory],
  disk: MS.area.disk[disk],
  battery: MS.area.battery[battery],
});

MS.findings = [
  { id: 'build', title: 'Clear build folders', short: 'Rebuild by themselves', size: 9.8, risk: 'safe', why: 'Build output in projects that are not open. Each folder is named by its project and holds nothing you wrote.', lose: 'The next build of each project is slower. Your own code is not touched.', items: [['demo-app', '4.6 GB'], ['sample-site', '3.2 GB'], ['old-experiment', '2.0 GB']] },
  { id: 'xcode', title: 'Clear Xcode build data', short: 'Rebuilds by itself', size: 6.3, risk: 'safe', why: 'Temporary files made while building apps.', lose: 'The next build of each project is slower.', items: [['Derived data', '5.1 GB'], ['Old device logs', '1.2 GB']] },
  { id: 'npm', title: 'Clear the npm cache', short: 'Downloads again when needed', size: 2.4, risk: 'safe', why: 'Packages npm saved so it does not download them twice.', lose: 'Packages download again the next time a project needs them.', items: [['npm cache', '2.4 GB']] },
  { id: 'pnpm', title: 'Clear the pnpm store', short: 'Downloads again when needed', size: 1.9, risk: 'safe', why: 'Packages pnpm saved so it does not download them twice.', lose: 'Packages download again the next time a project needs them.', items: [['pnpm store', '1.9 GB']] },
  { id: 'other', title: 'Clear other build folders', short: 'Goes to the Trash', size: 3.2, risk: 'careful', why: 'These folders are named like build output, but I could not tell what made them.', lose: 'If they hold something you made, it is gone once the Trash is emptied. Look before you agree.', items: [['scratch-tool', '1.9 GB'], ['notes-app', '1.3 GB']] },
];
