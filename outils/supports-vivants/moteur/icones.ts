/** Les petits signes des boutons : au trait, la même main partout. Chaque bouton porte aussi son mot. */
const D = {
  ecoute: '<path d="M4 9.5h3.5L12 5.5v13L7.5 14.5H4Z"/><path d="M15.5 9.2a4 4 0 0 1 0 5.6M18 6.8a7.4 7.4 0 0 1 0 10.4"/>',
  repete: '<path d="M4 5h16v11h-8.6L7 19.8V16H4Z"/><path d="M8.4 9h7.2M8.4 12h4.6"/>',
  memoire: '<path d="M3 11.5c2.8 3.8 5.8 5.6 9 5.6s6.2-1.8 9-5.6"/><path d="M5.7 14.5 4 16.8M12 17.1v3M18.3 14.5l1.7 2.3"/>',
  oeil: '<path d="M2.8 12C5.6 8 8.7 6.2 12 6.2S18.4 8 21.2 12c-2.8 4-5.9 5.8-9.2 5.8S5.6 16 2.8 12Z"/><circle cx="12" cy="12" r="2.7"/>',
  avantlui: '<path d="M6.5 6.2 15 12l-8.5 5.8Z"/><path d="M18 6.2v11.6"/>', apreslui: '<path d="M17.5 6.2 9 12l8.5 5.8Z"/><path d="M6 6.2v11.6"/>', boucle: '<path d="M17 2.8 20.6 6.4 17 10"/><path d="M20 6.4H8a4.6 4.6 0 0 0-4.6 4.6v.8"/><path d="M7 21.2 3.4 17.6 7 14"/><path d="M4 17.6h12a4.6 4.6 0 0 0 4.6-4.6v-.8"/>', deplie: '<path d="m6.5 9.5 5.5 5.5 5.5-5.5"/>', moins: '<path d="M5.5 12h13"/>', plus: '<path d="M12 5.5v13M5.5 12h13"/>',
  joue: '<path d="M8 5.4 18.6 12 8 18.6Z"/>', pause: '<path d="M8.6 6v12M15.4 6v12"/>', encore: '<path d="M19.6 12.4a7.6 7.6 0 1 1-2.1-5.6"/><path d="M19.9 3.4v4.4h-4.4"/>', suite: '<path d="M5 12h14M13 6l6 6-6 6"/>', coche: '<path d="m5 12.8 4.6 4.6L19.4 7.4"/>',
  haut: '<path d="M12 19V5.6M6 11.4 12 5.4l6 6"/>', bas: '<path d="M12 5v13.4M6 12.6l6 6 6-6"/>', gauche: '<path d="M14.6 5.4 8 12l6.6 6.6"/>', droite: '<path d="M9.4 5.4 16 12l-6.6 6.6"/>', croix: '<path d="M6 6 18 18M18 6 6 18"/>',
  texte: '<path d="M3 18.6 8 6h.7l5 12.6M4.8 14.4h7"/><path d="M20.8 11.6v7M20.8 15a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z"/>', duo: '<circle cx="8" cy="8.4" r="3.2"/><path d="M2.6 19c.4-3.6 2.4-5.4 5.4-5.4s5 1.8 5.4 5.4"/><circle cx="17" cy="9.4" r="2.6"/><path d="M16.2 14.2c2.9-.3 4.8 1.2 5.2 4.4"/>', reglages: '<path d="M4 7.5h9M17.5 7.5H20M4 16.5h2.5M11 16.5h9"/><circle cx="15.2" cy="7.5" r="2.3"/><circle cx="8.8" cy="16.5" r="2.3"/>', liste: '<path d="M4 6.5h16M4 12h16M4 17.5h10"/>',
} as const;
export type NomIcone = keyof typeof D;
export const icone = (n: NomIcone) => `<svg viewBox="0 0 24 24" aria-hidden="true" class="ic ic-${n}">${D[n]}</svg>`;
