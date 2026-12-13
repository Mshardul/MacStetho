(() => {
  const fine = MS.health('ok', 'ok', 'ok', 'ok');
  const bubble = (title, text) => MS.advice({ mood: MS.moodFor(fine), title, text });
  const link = MS.button('Open', 'ghost');
  const rows = (list) => MS.choices(list, { control: 'none' });

  const view = ({ section, subtitle, left, right }) => MS.splitView({ active: 'about', title: 'About', subtitle, sections: ['App', 'Developer'], section, left, right });

  const app = () => view({
    section: 'App',
    subtitle: 'MacStetho 1.0, a free health check for your Mac.',
    left: rows([
      { name: 'Website', note: 'How to install and what it does.', value: link },
      { name: 'Source code', note: 'github.com/Mshardul/MacStetho', value: link },
      { name: 'Licence', note: 'GPL-3.0. Free to use, change and share.', value: link },
      { name: 'Report a problem', note: 'Opens the issue list on GitHub.', value: link },
    ]),
    right: bubble('Nice to meet you', '<p>I listen to your Mac and tell you what I hear.</p><p>Nothing about you or your files leaves this Mac.</p>'),
  });

  const paw = '<svg class="paw" width="36" height="36" viewBox="0 0 100 100"><ellipse cx="50" cy="66" rx="22" ry="19"/><ellipse cx="20" cy="44" rx="10" ry="13"/><ellipse cx="39" cy="24" rx="10" ry="13"/><ellipse cx="62" cy="24" rx="10" ry="13"/><ellipse cx="80" cy="44" rx="10" ry="13"/></svg>';

  const developer = () => MS.window({ active: 'about', title: 'About', subtitle: 'The person behind the checkup.', body: `${MS.segments(['App', 'Developer'], 'Developer')}
    <div class="dev">
      <section class="dev-main">
        <header class="who"><span class="ring"><img src="assets/developer.webp" width="112" height="112" alt="Shardul Lingwal"></span><div>
          <h2>Shardul Lingwal</h2><p class="who-line">Headline to be written.</p>
          <p class="open-to">Open to lead roles and contract work</p></div></header>
        <div class="card card-pad placeholder">The middle of this page is still open.</div>
        <div class="dev-cta">${MS.buttons(MS.button('Email me'), ...['LinkedIn', 'Website', 'GitHub', 'Resume'].map((l) => MS.button(l, 'ghost')))}${MS.button('Copy email address', 'quiet')}</div>
      </section>
      <aside class="card note">
        <h3>Hi, you</h3>
        <p>Thank you for letting a small dog listen to your Mac.</p>
        <p>I made MacStetho for the days when the disk is full, the fan is loud and all you wanted was to get your work done. I hope it gives you one of those days back.</p>
        <p>It is free, and it leaves the decisions to you. Be kind to your Mac, and to yourself.</p>
        <div class="signature"><span>Shardul</span>${paw}</div>
      </aside>
    </div>` });

  MS.page('about', [
    { id: 'about', name: 'About', views: [
      { name: 'App', note: 'Links open in your browser.', render: app },
      { name: 'Developer', note: 'Headline and middle block are open. The letter is a draft.', render: developer },
    ] },
  ]);
})();
