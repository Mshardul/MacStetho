MS.page('index', [
  { id: 'start', name: 'Start', note: 'All data is made up. Pick a page here or in the header. Faded pages are not built yet.', render: () => `<div class="start-list">${MS.pages.slice(1).map((p) => (p.planned
    ? `<div class="start-card is-planned"><h2>${p.name}</h2><p class="u-mute">Next</p></div>`
    : `<a class="start-card" href="${p.id}.html"><h2>${p.name}</h2><p class="u-mute">${p.text}</p></a>`)).join('')}</div>` },
]);
