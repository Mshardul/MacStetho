/* Consent dialogs and alerts. The doctor's mood follows health here too. */
MS.dialog = ({ mood, title, text, extra = '', buttons, tone = '' }) =>
  `<div class="scrim"><div class="dialog ${tone ? `is-${tone}` : ''}" role="dialog" aria-label="${title}"><div class="dialog-head">${MS.doctor(mood, 76)}<h2 class="u-grow">${title}</h2></div><p>${text}</p>${extra}${buttons}</div></div>`;

MS.alert = ({ mood, title, text, button }) =>
  `<div class="alert">${MS.doctor(mood, 72)}<div class="u-grow"><h3>${title}</h3><div class="u-mute u-small">${text}</div></div>${MS.button(button)}</div>`;
