(() => {
  const item = (title, inner, wide = false) => `<div class="gallery-item ${wide ? 'is-wide' : ''}"><h3>${title}</h3>${inner}</div>`;
  const gallery = (...items) => `<div class="gallery">${items.join('')}</div>`;

  MS.page('components', [
    { id: 'doctor', name: 'Doctor', note: 'Six moods, and how small they stay readable.', render: () => gallery(...Object.keys(MS.moodNames).map((m) => item(MS.moodNames[m], `${MS.doctor(m, 250)}<div class="btn-row">${MS.doctor(m, 96)}${MS.doctor(m, 56)}${MS.doctor(m, 34)}</div>`))) },
    { id: 'controls', name: 'Controls', note: 'Buttons, tags, choices, icons.', render: () => gallery(
      item('Buttons', MS.buttons(MS.button('Primary'), MS.button('Ghost', 'ghost'), MS.button('Quiet', 'quiet'), MS.button('Danger', 'danger'))),
      item('Risk levels', MS.buttons(MS.riskTag('safe'), MS.riskTag('careful'), MS.riskTag('risky'))),
      item('Choices', MS.buttons(MS.checkbox(false), MS.checkbox(true), MS.toggle(false), MS.toggle(true))),
      item('Icons', `<div class="icon-grid">${Object.keys(MS.iconPaths).map((n) => `<div class="icon-tile">${MS.icon(n, 26)}<span>${MS.iconNames[n]}</span></div>`).join('')}</div>`, true),
      item('Progress', MS.progress(40, 300)),
      item('Notices', `${MS.notice('A plain note.')}${MS.notice('Needs attention.', 'warn')}${MS.notice('Serious.', 'bad')}`),
      item('Speech', MS.speech('Title', 'What the doctor says.', MS.buttons(MS.button('Act', 'dark'), MS.button('Later', 'outline-dark')))),
    ) },
    { id: 'blocks', name: 'Larger parts', note: 'Built from the small ones.', render: () => gallery(
      item('Alert', MS.alert({ mood: 'worried', title: 'Disk is almost full', text: '4 GB left. Saving files may start to fail.', button: 'See why' }), true),
      item('Finding row', MS.findingList(MS.findings.slice(0, 2), ['build'], 'build'), true),
      item('Chart card', MS.chartCard({ title: 'Memory used', values: [30, 42, 40, 55, 63, 60, 74], tone: 'warn', from: '1 hour ago', to: 'Now' })),
      item('Summary', MS.summary({ label: 'Selected', figure: '28.6 GB', button: MS.button('Treat') })),
      item('Body map', MS.bodyMap(MS.health('ok', 'warn', 'bad', 'ok')), true),
    ) },
  ]);
})();
