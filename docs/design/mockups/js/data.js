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
  { id: 'build', title: 'Clear old build folders', short: 'Packages download again later', size: 18.2, risk: 'careful', why: 'Nine projects have not changed in 5 months. These folders hold downloaded packages and build output only.', lose: 'Time and internet: packages download again next time. Your own code is not touched.', items: [['demo-app', '6.4 GB'], ['sample-site', '3.1 GB'], ['old-experiment', '2.8 GB'], ['6 more folders', '5.9 GB']] },
  { id: 'backup', title: 'Delete an old phone backup', short: 'May be the only copy', size: 11.0, risk: 'risky', why: 'This backup is 14 months old.', lose: 'Messages and photos that exist only in this backup are lost once the Trash is emptied.', items: [['Backup made', 'October 2025'], ['Device', 'Phone']] },
  { id: 'xcode', title: 'Clear Xcode build data', short: 'Rebuilds by itself', size: 6.3, risk: 'safe', why: 'Temporary files made while building apps.', lose: 'The next build of each project is slower.', items: [['Derived data', '5.1 GB'], ['Old device logs', '1.2 GB']] },
  { id: 'installers', title: 'Remove used installers', short: 'Goes to the Trash', size: 4.1, risk: 'safe', why: 'These apps are already installed.', lose: 'You download the installer again if you ever need it.', items: [['editor-2.1.dmg', '2.2 GB'], ['player-setup.pkg', '1.9 GB']] },
];
