/* The Home screen: picture of the Mac, doctor, what the doctor says and one card. */
(() => {
  const shrinking = [88, 80, 72, 70, 55, 42, 33, 18];
  const steady = [56, 58, 55, 57, 56, 54, 55, 56];
  const chart = (bad) => MS.chartCard(bad
    ? { title: 'Free disk space', values: shrinking, tone: 'bad', from: '6 weeks ago: 78 GB', to: 'Today: 15 GB' }
    : { title: 'Free disk space', values: steady, tone: 'ok', from: '6 weeks ago: 96 GB', to: 'Today: 98 GB' });

  MS.homeScreen = ({ areas, title, checked = 'Checked 2 minutes ago.', say, follows = true, card, notice = '' }) => MS.window({
    active: 'home',
    title,
    subtitle: `M1, 8 GB. ${checked}`,
    action: MS.button('Check again', 'ghost'),
    body: `<div class="home-map">${MS.bodyMap(areas)}${notice}</div><div class="home-foot">${MS.doctor(MS.moodFor(areas, follows), 180)}${say}${card ?? chart(areas.disk.state === 'bad')}</div>`,
  });
})();
