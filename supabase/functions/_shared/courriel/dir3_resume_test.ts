// DIR-3 (19/12/2026) : le resume quotidien de la direction (`modeles_resume_direction.ts`), rendu par le travailleur
// des courriels tel que le serveur l'enfile (`private.dir3_resume_passer`, migration 20261221400000).

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { APP, composer } from './gabarit.ts'
import { LANGUES, rendre } from './modeles.ts'
import {
  CLOCHE_DIRECTION, groupesDuResume, MODELE_RESUME_DIRECTION, RESUME_DIRECTION, SORTES_RESUME,
} from './modeles_resume_direction.ts'

const ECRITES = ['fr', 'en', 'ar', 'es', 'pt'] as const
const CLOCHE = `${APP}/#${CLOCHE_DIRECTION}`
const CONV = '/admin/operations/communications/messages/0b6c1d2e-3f40-4a5b-8c6d-7e8f90a1b2c3'

/// Ce que le serveur enfile (meme forme que `private.dir3_resume_passer`).
function ligne(donnees: Record<string, unknown>) {
  return { modele: MODELE_RESUME_DIRECTION, categorie: 'compte', essentielle: true, donnees }
}
const TROIS = {
  prenom: 'Awa', total: 9, lignes_max: 5, jour: '2026-12-20', destination: CLOCHE_DIRECTION,
  depuis: '2026-12-19T04:03:00.000000Z', jusqua: '2026-12-20T04:03:00.000000Z',
  groupes: [
    { sorte: 'seances_reportees', nombre: 2, lien: '/admin/operations/planning' },
    { sorte: 'candidatures', nombre: 4, lien: '/admin/personnes/candidatures' },
    { sorte: 'messages_candidats', nombre: 3, lien: CONV },
  ],
}
const HUIT = {
  ...TROIS,
  groupes: [
    { sorte: 'seances_reportees', nombre: 2, lien: '/admin/operations/planning' },
    { sorte: 'sans_enseignant', nombre: 1, lien: '/admin/operations/planning' },
    { sorte: 'sorties_salle', nombre: 1, lien: '/admin/operations/planning' },
    { sorte: 'remplacements', nombre: 3, lien: '/admin/operations/planning' },
    { sorte: 'argent', nombre: 1, lien: '/admin/finance/paiements' },
    { sorte: 'admissions', nombre: 2, lien: '/admin/personnes/demandes' },
    { sorte: 'candidatures', nombre: 4, lien: '/admin/personnes/candidatures' },
    { sorte: 'autres', nombre: 5, lien: CLOCHE_DIRECTION },
  ],
}
const liens = (html: string) => [...html.matchAll(/href="([^"]+)"/g)].map((x) => x[1])

Deno.test('DIR-3 : une ligne par sorte, dans l ordre du serveur, un nombre et un lien vers la page ou l on agit', () => {
  for (const l of ECRITES) {
    const c = rendre(ligne(TROIS), l).contenu
    const m = RESUME_DIRECTION[l]
    assertEquals(c.langue, l)
    assertEquals(c.droiteAGauche === true, l === 'ar', `${l} : sens de lecture`)
    assertEquals(c.blocs.map((b) => b.type), ['texte', 'texte', 'ligne', 'ligne', 'ligne', 'bouton', 'note'], l)
    const lignes = c.blocs.filter((b) => b.type === 'ligne')
    assertEquals(lignes.map((b) => b.type === 'ligne' ? b.texte : ''), [
      m.ligne(m.sortes.seances_reportees, 2), m.ligne(m.sortes.candidatures, 4), m.ligne(m.sortes.messages_candidats, 3),
    ], l)
    assertEquals(lignes.map((b) => b.type === 'ligne' ? b.href : ''), [
      `${APP}/#/admin/operations/planning`, `${APP}/#/admin/personnes/candidatures`, `${APP}/#${CONV}`,
    ], l)
    assert(lignes.every((b) => b.type === 'ligne' && b.libelle === m.ouvrir), l)
    // Le bouton ouvre la cloche de la direction ; le sujet compte tout.
    assert(c.blocs.some((b) => b.type === 'bouton' && b.href === CLOCHE && b.libelle === m.bouton), l)
    assertEquals(c.sujet, m.sujet(9), l)
    assertEquals(c.titre, m.titre, l)
    assert(c.blocs[0].type === 'texte' && c.blocs[0].texte.includes('Awa'), `${l} : salut`)
    assertEquals(c.blocs[1], { type: 'texte', texte: m.intro }, l)
    assertEquals(c.blocs[c.blocs.length - 1], { type: 'note', texte: m.note }, l)
    // Leger, sans script, chaque lien par le fragment de l'application.
    const { html, texte } = composer(c)
    assert(new TextEncoder().encode(html).length / 1024 < 15, `${l} : poids`)
    assert(!/<script|@font-face/i.test(html), l)
    for (const h of liens(html).filter((x) => x.startsWith(APP))) assert(h.startsWith(`${APP}/#/admin/`), `${l} : ${h}`)
    for (const t of lignes) assert(t.type === 'ligne' && texte.includes(`${t.texte} · ${t.libelle} : ${t.href}`), l)
  }
})

Deno.test('DIR-3 : au-dela de lignes_max, le reste est compte et « Lire la suite » ouvre la cloche (regle 7)', () => {
  for (const l of ECRITES) {
    const m = RESUME_DIRECTION[l]
    const c = rendre(ligne(HUIT), l).contenu
    assertEquals(c.blocs.map((b) => b.type), ['texte', 'texte', 'ligne', 'ligne', 'ligne', 'ligne', 'ligne', 'lien', 'note'], l)
    // Les trois dernieres sortes (admissions 2, candidatures 4, autres 5) : 11 notifications.
    assertEquals(c.blocs[7], { type: 'lien', texte: m.plus(11), libelle: m.lireLaSuite, href: CLOCHE }, l)
    assert(!c.blocs.some((b) => b.type === 'bouton'), `${l} : un seul chemin vers la cloche`)
    assertEquals(c.sujet, m.sujet(19), l)
    // Le reglage dit 3 lignes : 3 lignes.
    const trois = rendre(ligne({ ...HUIT, lignes_max: 3 }), l).contenu
    assertEquals(trois.blocs.filter((b) => b.type === 'ligne').length, 3, l)
    assert(trois.blocs.some((b) => b.type === 'lien' && b.texte === m.plus(15)), l)
    // Sans reglage lisible : 5 lignes.
    for (const lignes_max of [undefined, 0, 21, 2.5, '4']) {
      const d = rendre(ligne({ ...HUIT, lignes_max }), l).contenu
      assertEquals(d.blocs.filter((b) => b.type === 'ligne').length, 5, `${l} ${lignes_max}`)
    }
    // Exactement lignes_max sortes : tout est montre, le bouton reste.
    const cinq = rendre(ligne({ ...HUIT, groupes: HUIT.groupes.slice(0, 5) }), l).contenu
    assertEquals(cinq.blocs.filter((b) => b.type === 'ligne').length, 5, l)
    assert(cinq.blocs.some((b) => b.type === 'bouton' && b.href === CLOCHE), l)
  }
  // Une seule notification de reste : le singulier.
  const un = rendre(ligne({ ...HUIT, groupes: [...HUIT.groupes.slice(0, 5), { sorte: 'retards', nombre: 1 }] }), 'fr')
  assert(un.contenu.blocs.some((b) => b.type === 'lien' && b.texte === 'Et une autre notification.'))
})

Deno.test('DIR-3 : un lien hors des pages de la direction ou illisible mene a la cloche ; sorte inconnue dans « autres »', () => {
  const g = groupesDuResume({
    groupes: [
      { sorte: 'retards', nombre: 1, lien: '/tuteur/demandes' },
      { sorte: 'retards', nombre: 2, lien: 'https://exemple.org/admin' },
      { sorte: 'sorte_de_demain', nombre: 3, lien: '/admin/operations/planning' },
      { sorte: 'autres', nombre: 1, lien: '/admin/operations/planning' },
      { sorte: 'argent', nombre: 0, lien: '/admin/finance/paiements' },
      { sorte: 'paie', nombre: -2 },
      { sorte: 'absences', nombre: '4' },
      null, 'texte', 7,
      { sorte: 'admissions', nombre: 1, lien: '/admin/personnes/demandes' },
    ],
  })
  assertEquals(g, [
    { sorte: 'retards', nombre: 3, href: CLOCHE },
    { sorte: 'autres', nombre: 4, href: CLOCHE },
    { sorte: 'admissions', nombre: 1, href: `${APP}/#/admin/personnes/demandes` },
  ])
  assertEquals(groupesDuResume({}), [])
  assertEquals(groupesDuResume({ groupes: 'rien' }), [])
})

Deno.test('DIR-3 : sans aucune ligne, le modele reste lisible et n invente rien', () => {
  for (const l of ECRITES) {
    const m = RESUME_DIRECTION[l]
    for (const d of [{}, { groupes: [] }, { groupes: [{ sorte: 'retards', nombre: 0 }] }]) {
      const c = rendre(ligne(d), l).contenu
      assertEquals(c.blocs.map((b) => b.type), ['texte', 'texte', 'bouton', 'note'], l)
      assertEquals(c.blocs[1], { type: 'texte', texte: m.vide }, l)
      assertEquals(c.sujet, m.titre, l)
      assert(!JSON.stringify(c).includes('undefined'), l)
    }
  }
})

Deno.test('nouvelle date (25/12/2026) : ce qui attend une date vient en premier, seul ou avec le reste du jour', () => {
  const PLANNING = `${APP}/#/admin/operations/planning`
  for (const l of ECRITES) {
    const m = RESUME_DIRECTION[l]
    const seul = rendre(ligne({ ...TROIS, total: 0, groupes: [], dates_a_fixer: 2 }), l).contenu
    assertEquals(seul.sujet, m.sujetDates(2), l)
    assertEquals(seul.blocs.map((b) => b.type), ['texte', 'texte', 'ligne', 'bouton', 'note'], l)
    assertEquals(seul.blocs[1], { type: 'texte', texte: m.introDates(2) }, l)
    assert(m.introDates(1) !== m.introDates(3), `${l} : une seule séance se dit au singulier`)
    const attendue = { type: 'ligne', texte: m.ligne(m.datesAFixer, 2), libelle: m.ouvrir, href: PLANNING }
    assertEquals(seul.blocs[2], attendue as typeof seul.blocs[number], l)
    assert(!JSON.stringify(seul).includes(m.vide), `${l} : jamais « rien de nouveau »`)
    // Avec d'autres faits : la premiere ligne, et le sujet ne compte que les notifications.
    const avec = rendre(ligne({ ...TROIS, dates_a_fixer: 2 }), l).contenu
    assertEquals(avec.sujet, m.sujet(9), l)
    assertEquals(avec.blocs[2], attendue as typeof avec.blocs[number], l)
    assertEquals(avec.blocs.filter((b) => b.type === 'ligne').length, 4, l)
    // Rien a dater, ou une valeur illisible : le courriel d'avant, a l'identique.
    for (const dates_a_fixer of [0, -1, 1.5, '2', null]) {
      assertEquals(rendre(ligne({ ...TROIS, dates_a_fixer }), l).contenu, rendre(ligne(TROIS), l).contenu, l)
    }
  }
})

Deno.test('DIR-3 : categorie compte, essentielle : la raison du compte, jamais de lien de desinscription', () => {
  for (const l of ECRITES) {
    const c = rendre({ ...ligne(TROIS), donnees: { ...TROIS, jeton_desinscription: 'jeton' } }, l).contenu
    assertEquals(c.desinscription, undefined, l)
    assertEquals(c.raison, LANGUES[l].raisons.compte, l)
  }
})

Deno.test('DIR-3 : aucun montant ni aucun nom : le modele ne lit que le prenom du destinataire, les groupes et le reglage', () => {
  for (const l of ECRITES) {
    const lues = new Set<string>()
    const d = new Proxy({ ...HUIT, montant: '55 USD', eleve: 'Yusuf', classe: 'Al-Fatiha 3' }, {
      get(cible, cle) {
        if (typeof cle === 'string') lues.add(cle)
        return (cible as Record<string, unknown>)[cle as string]
      },
    })
    const c = LANGUES[l].modeles[MODELE_RESUME_DIRECTION](d)
    assertEquals([...lues].sort(), ['dates_a_fixer', 'groupes', 'lignes_max', 'prenom'], l)
    const tout = JSON.stringify(c)
    assert(!tout.includes('55') && !tout.includes('Yusuf') && !tout.includes('Al-Fatiha'), l)
  }
})

Deno.test('DIR-3 : chaque sorte est ecrite dans les cinq langues ; en, es et pt sans un mot de francais', () => {
  const francais = /Bonjour|Vous recevez|Ne plus recevoir|l’application|votre |Séance|séance/
  for (const l of ECRITES) {
    const m = RESUME_DIRECTION[l]
    const libelles = SORTES_RESUME.map((s) => m.sortes[s])
    assert(libelles.every((x) => typeof x === 'string' && x.trim().length > 3), l)
    assertEquals(new Set(libelles).size, libelles.length, `${l} : deux sortes portent le meme nom`)
    if (l === 'en' || l === 'es' || l === 'pt') {
      const { html, texte } = composer(rendre(ligne(HUIT), l).contenu)
      assert(!francais.test(html + texte), `${l} : du francais reste`)
      assert(!francais.test(libelles.join(' ')), `${l} : du francais dans les sortes`)
    }
    if (l === 'ar') {
      const { html } = composer(rendre(ligne(HUIT), l).contenu)
      assert(html.includes('dir="rtl"') && !/[٠-٩]/.test(html), 'ar : de droite a gauche, chiffres de l application')
    }
  }
  // Le francais garde ses espaces insecables avant les deux-points.
  const { html } = composer(rendre(ligne(TROIS), 'fr').contenu)
  assert(html.includes('Séances reportées&nbsp;: 2'))
})

Deno.test('DIR-3 : les sortes du serveur sont celles du modele (migration 20261221400000)', async () => {
  const sql = await Deno.readTextFile(
    new URL('../../../migrations/20261221400000_dir3_resume_quotidien.sql', import.meta.url))
  const serveur = new Set([...sql.matchAll(/\('[a-z_]+',\s+'([a-z_]+)',\s+\d+,/g)].map((x) => x[1]))
  assertEquals([...serveur].sort(), SORTES_RESUME.filter((s) => s !== 'autres').sort())
  // Le serveur ecrit lui-meme « autres » pour ce qu'il ne classe pas.
  assert(sql.includes("coalesce(m.sorte, 'autres')"))
})
