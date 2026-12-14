/* The inside of the Mac. areas: { processor, memory, disk, battery }, each { state, value }. */
MS.stateLabel = { ok: 'Healthy', warn: 'Strained', bad: 'Critical', unknown: 'Could not check', none: 'Not built yet', off: 'Switched off' };

MS.bodyMap = (areas) => {
  const rects = (n, make) => Array.from({ length: n }, (_, i) => make(i)).join('');
  const callout = (name, key, x, y, anchor) => {
    const a = areas[key];
    return `<text class="map-name" x="${x}" y="${y}" text-anchor="${anchor}">${name}</text><text class="map-value" x="${x}" y="${y + 19}" text-anchor="${anchor}">${a.value}</text><text class="map-state" x="${x}" y="${y + 38}" text-anchor="${anchor}">${MS.stateLabel[a.state]}</text>${a.action ? `<g class="map-action"><rect x="${x}" y="${y + 50}" width="104" height="28" rx="7"/><text x="${x + 52}" y="${y + 69}" text-anchor="middle">${a.action}</text></g>` : ''}`;
  };
  const group = (key, inner) => `<g class="map-${areas[key].state}">${inner}</g>`;
  return `<svg class="map-glow" width="1030" height="340" viewBox="90 120 1030 320">
    <rect class="map-shell" x="308" y="132" width="564" height="292" rx="28"/>
    <rect class="map-detail" x="326" y="152" width="100" height="168" rx="14"/>
    <circle class="map-detail" cx="376" cy="194" r="32"/><circle class="map-detail" cx="376" cy="194" r="9"/>
    <circle class="map-detail" cx="376" cy="276" r="32"/><circle class="map-detail" cx="376" cy="276" r="9"/>
    <rect class="map-detail" x="796" y="152" width="58" height="168" rx="12"/>
    ${group('processor', `<rect class="map-part" x="444" y="154" width="170" height="76" rx="10"/><text class="map-cpu" x="529" y="200" text-anchor="middle">M1</text><path class="map-lead" d="M300 180h144"/>${callout('Processor', 'processor', 290, 176, 'end')}`)}
    ${group('memory', `${rects(4, (i) => `<rect class="map-part" x="${444 + i * 44}" y="246" width="34" height="48" rx="4"/>`)}<path class="map-lead" d="M300 330h132l20-36"/>${callout('Memory', 'memory', 290, 326, 'end')}`)}
    ${group('disk', `${rects(8, (i) => `<rect class="map-part" x="${650 + (i % 4) * 36}" y="${238 + Math.floor(i / 4) * 36}" width="30" height="30" rx="4"/>`)}<path class="map-lead" d="M880 196h-60l-34 42"/>${callout('Disk', 'disk', 890, 192, 'start')}`)}
    ${group('battery', `${rects(4, (i) => `<rect class="map-part" x="${326 + i * 134}" y="340" width="122" height="66" rx="10"/>`)}<path class="map-lead" d="M880 372h-18"/>${callout('Battery', 'battery', 890, 368, 'start')}`)}
  </svg>`;
};
