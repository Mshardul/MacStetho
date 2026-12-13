/* The Shih Tzu doctor. Moods: content, worried, pleading, puzzled (something unchecked),
   overjoyed (you are about to act), attentive (you are about to do something Risky). */
MS.moodNames = { content: 'Content', worried: 'Worried', pleading: 'Pleading', puzzled: 'Puzzled', overjoyed: 'Overjoyed', attentive: 'Attentive' };

MS.moodFor = (areas, followsHealth = true) => {
  if (!followsHealth) return 'content';
  const states = Object.values(areas).map((a) => a.state);
  const count = states.filter((s) => s === 'warn' || s === 'bad').length;
  if (count === 0) return states.includes('unknown') ? 'puzzled' : 'content';
  return count <= 2 ? 'worried' : 'pleading';
};

MS.doctor = (mood = 'content', size = 180) => {
  const attentive = mood === 'attentive';
  const overjoyed = mood === 'overjoyed';
  const puzzled = mood === 'puzzled';
  const happy = mood === 'content' || overjoyed || attentive;
  const ear = `<path class="d-fur" d="M64 56C36 52 24 82 22 112c-2 18-10 28-4 40 6 0 8-4 10-8 0 10 2 18 10 22 4-6 5-10 6-14 4 8 10 10 16 8 2-6 1-10 0-14 8-4 12-16 14-30 4-28 2-48-10-60z"/><path class="d-shade" d="M42 84c-8 20-6 44-12 62M58 80c-2 24-4 44-10 68"/>`;
  const droop = attentive ? 'rotate(13 64 60)' : overjoyed ? 'rotate(7 64 60)' : happy ? '' : 'rotate(5 64 60)';
  const coat = `<path class="d-coat" d="M44 204c2-34 22-50 56-50s54 16 56 50z"/><path class="d-shirt" d="M78 156l22 30 22-30"/><path class="d-seam" d="M78 156l-8 22 18-2 12 28M122 156l8 22-18-2-12 28"/><path class="d-tube" d="M70 158c-6 28 6 40 18 40s18-10 16-24M130 158c6 14 8 22 4 30"/><circle class="d-chest" cx="134" cy="192" r="9"/>`;
  const head = `<g transform="${droop}">${ear}</g><g transform="matrix(-1 0 0 1 200 0)"><g transform="${droop}">${ear}</g></g>
    <path class="d-coat" d="M100 40c36 0 56 24 56 60 0 14-2 24-6 32 6 2 8 6 8 8-6 2-12 1-16-2-4 8-10 12-16 12 0 4 1 8 3 10-8 0-14-3-17-6-8 4-16 4-24 0-3 3-9 6-17 6 2-2 3-6 3-10-6 0-12-4-16-12-4 3-10 4-16 2 0-2 2-6 8-8-4-8-6-18-6-32 0-36 20-60 56-60z"/>
    <path class="d-patch" d="M92 46C64 50 46 70 48 100c2 18 16 26 30 19s14-26 14-42zM108 46c28 4 46 24 44 54-2 18-16 26-30 19s-14-26-14-42z"/>
    <path class="d-coat" d="M84 46c-6-18 2-32 12-38 0 8 2 12 6 14 2-8 8-14 16-14-4 6-5 10-4 14 6 2 10 10 2 24"/>
    <path class="d-bow" d="M100 42L80 32c-4 6-4 16 0 20zM100 42l20-10c4 6 4 16 0 20z"/><circle class="d-bow" cx="100" cy="42" r="6"/>`;
  const round = (x, r = 12) => `<circle class="d-ink" cx="${x}" cy="98" r="${r}"/><circle class="d-glint" cx="${x + 4}" cy="93" r="${r * 0.37}"/><circle class="d-glint" cx="${x - 4}" cy="103" r="${r * 0.17}"/>`;
  const star = (x, y, r) => `M${x} ${y - r}Q${x} ${y} ${x + r} ${y}Q${x} ${y} ${x} ${y + r}Q${x} ${y} ${x - r} ${y}Q${x} ${y} ${x} ${y - r}z`;
  const starry = (x) => `<circle class="d-ink" cx="${x}" cy="97" r="15"/><path class="d-glint" d="${star(x + 3, 93, 10)}"/><circle class="d-glint" cx="${x - 6}" cy="104" r="3"/>`;
  let eyes;
  let mouth;
  let extra = '';
  if (attentive) {
    const steady = (x) => `<circle class="d-ink" cx="${x}" cy="98" r="13"/><circle class="d-glint" cx="${x + 4}" cy="93" r="4.5"/>`;
    eyes = `<path class="d-brow" d="M62 74q13-5 26 0M138 74q-13-5-26 0"/>${steady(76)}${steady(124)}`;
    mouth = '<path class="d-seam" d="M100 122v9M91 133q9 3 18 0"/>';
    extra = '<circle class="d-glass" cx="76" cy="98" r="21"/><circle class="d-glass" cx="124" cy="98" r="21"/><path class="d-glass" d="M97 95q3-4 6 0M55 94l-10-5M145 94l10-5"/>';
  } else if (overjoyed) {
    eyes = `<path class="d-brow" d="M62 76q14-10 26-3M138 76q-14-10-26-3"/>${starry(75)}${starry(125)}`;
    mouth = '<path class="d-ink" d="M80 130q20 7 40 0-2 28-20 28t-20-28z"/><path class="d-tongue" d="M88 145q12-8 24 0-3 12-12 12t-12-12z"/><path class="d-seam" d="M100 122v11"/>';
  } else if (happy) {
    eyes = `<path class="d-brow" d="M64 78q12-8 22-2M136 78q-12-8-22-2"/>${round(76)}${round(124)}`;
    mouth = '<path class="d-tongue" d="M88 131q12 6 24 0 0 17-12 17t-12-17z"/><path class="d-seam" d="M100 122v9"/>';
  } else if (puzzled) {
    eyes = `<path class="d-brow" d="M62 84q12-4 24 0M138 73q-12-10-26-1"/>${round(76, 10.5)}${round(124, 14)}`;
    mouth = '<path class="d-seam" d="M100 122v7"/><ellipse class="d-ink" cx="100" cy="136" rx="5" ry="6"/>';
  } else {
    const r = mood === 'worried' ? 13.5 : 17;
    const eye = (x) => `<ellipse class="d-ink" cx="${x}" cy="97" rx="${r}" ry="${r + 1.5}"/><circle class="d-glint" cx="${x + r * 0.3}" cy="${97 - r * 0.4}" r="${r * 0.42}"/><circle class="d-glint" cx="${x - r * 0.42}" cy="${97 + r * 0.2}" r="${r * 0.2}"/><path class="d-water" d="M${x - r * 0.7} ${97 + r * 0.62}q${r * 0.7} ${r * 0.55} ${r * 1.4} 0"/>`;
    eyes = `<path class="d-brow" d="M58 80q14 0 28-12M142 80q-14 0-28-12"/>${eye(75)}${eye(125)}`;
    mouth = '<path class="d-seam" d="M100 122v7M92 137q8-8 16 0"/>';
  }
  const sparks = overjoyed ? `<path class="d-spark" d="${star(24, 40, 14)}${star(178, 30, 11)}${star(186, 70, 7)}"/>` : '';
  const question = puzzled ? '<text class="d-mark" x="160" y="44">?</text>' : '';
  const tilt = puzzled ? 'rotate(-13 100 130)' : happy ? '' : 'rotate(-7 100 130)';
  const muzzle = `<g transform="translate(0 ${happy ? 0 : 6})"><path class="d-coat" d="M100 108c-12 0-20 8-26 14-10 8-22 8-34 6 6 8 14 12 22 12-4 4-8 6-14 6 10 8 28 8 40-2 4 4 8 6 12 6s8-2 12-6c12 10 30 10 40 2-6 0-10-2-14-6 8 0 16-4 22-12-12 2-24 2-34-6-6-6-14-14-26-14z"/><path class="d-ink" d="M90 112c0-6 20-6 20 0 0 6-6 10-10 10s-10-4-10-10z"/><circle class="d-glint" cx="95" cy="111" r="2"/>${mouth}</g>`;
  return `<svg class="dog" width="${size}" height="${size}" viewBox="-6 -4 212 210" role="img" aria-label="Doctor looking ${mood}">${coat}<g transform="${tilt}">${head}${eyes}${extra}${muzzle}</g>${sparks}${question}</svg>`;
};
