/* The mockup viewer: header, screen tabs and stage. Classic scripts, so pages open straight from disk. */
window.MS = {};

MS.pages = [
  { id: 'index', name: 'Start' },
  { id: 'components', name: 'Components', text: 'Every shared part in one place.' },
  { id: 'scan', name: 'Scan', text: 'Inside of the Mac, in good and bad health.' },
  { id: 'treat', name: 'Treat', text: 'Picking, consenting, treating and results.' },
  { id: 'processor', name: 'Processor', text: 'What is busy now and over time.' },
  { id: 'memory', name: 'Memory', text: 'What fills it, and quitting.' },
  { id: 'processes', name: 'Processes', text: 'Every running process, who owns it, what it listens on.' },
  { id: 'disk', name: 'Disk', text: 'Map, big files, what grew, System Data.' },
  { id: 'battery', name: 'Battery', text: 'Capacity, charge and devices.' },
  { id: 'network', name: 'Network', text: 'Who used it.' },
  { id: 'apps', name: 'Apps', text: 'Uninstall, Brave, VS Code, Docker.' },
  { id: 'startup', name: 'Startup', text: 'What starts on its own.' },
  { id: 'record', name: 'Record', text: 'History of actions and the health report.' },
  { id: 'settings', name: 'Settings', text: 'Preferences and the ignore list.' },
  { id: 'about', name: 'About', text: 'The app and its developer.' },
  { id: 'menubar', name: 'Menu bar and alerts', text: 'The small dog, the panel under it, and alerts.' },
];

MS.header = function (current) {
  const links = MS.pages
    .map((p) => (p.planned
      ? `<span class="ms-page is-planned" title="Not built yet">${p.name}</span>`
      : `<a class="ms-page ${p.id === current ? 'is-on' : ''}" href="${p.id}.html">${p.name}</a>`))
    .join('');
  return `<header class="ms-header"><span class="ms-brand">MacStetho mockups</span><nav class="ms-pages">${links}</nav></header>`;
};

/* A page has one or more screens: { id, name, note, render() }. A screen may instead group several:
   { id, name, views: [{ name, note, render() }] }. The address after # picks a screen. */
MS.page = function (pageId, screens) {
  const views = (list) => list.map((v) => `<div class="ms-stage-label">${v.name}${v.note ? `<span class="ms-stage-note">${v.note}</span>` : ''}</div>${v.render()}`).join('');
  function draw() {
    const wanted = location.hash.slice(1);
    const all = wanted === 'all';
    const current = screens.find((s) => s.id === wanted) || screens[0];
    const tab = (id, name) => `<button class="ms-screen-tab ${(all ? 'all' : current.id) === id ? 'is-on' : ''}" data-screen="${id}">${name}</button>`;
    const tabs = screens.length > 1
      ? `<nav class="ms-screens">${screens.map((s) => tab(s.id, s.name)).join('')}${tab('all', 'All at once')}</nav>`
      : '';
    let body;
    if (all) body = views(screens.flatMap((s) => s.views || [s]));
    else body = current.views ? views(current.views) : current.render();
    const note = !all && current.note ? current.note : '';
    document.body.innerHTML = `${MS.header(pageId)}<div class="ms-body">${tabs}<p class="ms-note">${note}</p><main>${body}</main></div>`;
  }
  document.addEventListener('click', (event) => {
    const tab = event.target.closest('[data-screen]');
    if (tab) location.hash = tab.dataset.screen;
  });
  window.addEventListener('hashchange', () => { draw(); window.scrollTo(0, 0); });
  draw();
};
