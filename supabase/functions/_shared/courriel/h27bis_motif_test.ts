// H27-BIS (pilote, 19/12/2026) : le courriel « séance annulée » dit pourquoi, comme la cloche et les écrans.
//   Un code (`aucun_eleve`, `acces_suspendu`, `classe_fermee`) se dit par la phrase de l'application, dans la langue
//   du destinataire ; le texte libre de la direction est cité tel quel ; long, il est coupé et suivi de « Lire la
//   suite », qui ouvre la page des notifications de la personne (règle 7 de CLAUDE.md). Sans motif : le courriel
//   d'avant, mot pour mot. Les données sont celles que pose le serveur (`private.notifier_classe`, migration
//   20261221000000 ; prouvé par supabase/tests/scenarios_h27bis_choix_motif.sql).

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { APP, composer, type Bloc } from './gabarit.ts'
import { rendre } from './modeles.ts'
import { couperTexte, MOTIF_ANNULATION_MAX } from './outils.ts'

const ECRITES = ['fr', 'en', 'ar', 'es', 'pt'] as const
const GROUPE = '0b7c4a7e-1f2a-4c3d-9e8f-123456789abc'

// Ce que pose le serveur pour une famille (portee `foyer`) et pour l'enseignant (portee `classe`).
const FAMILLE = {
  prenom: 'Awa', classe: 'Al-Fatiha', eleves: ['Lina'], portee: 'foyer',
  debut_local: '2026-12-21T18:00:00', fuseau: 'Europe/Paris',
  destination: `/tuteur/classes/${GROUPE}/planning`,
}
const ENSEIGNANT = {
  prenom: 'Karim', classe: 'Al-Fatiha', portee: 'classe',
  debut_local: '2026-12-21T18:00:00', fuseau: 'Europe/Paris', destination: '/enseignant/journee',
}

const blocs = (donnees: Record<string, unknown>, langue = 'fr'): Bloc[] =>
  rendre({ modele: 'seance_annulee', categorie: 'classes', essentielle: true, donnees }, langue).contenu.blocs
const texteDe = (b: Bloc): string => (b.type === 'texte' || b.type === 'note' ? b.texte : '')
const textes = (donnees: Record<string, unknown>, langue = 'fr') => blocs(donnees, langue).map(texteDe).join('\n')
const lien = (donnees: Record<string, unknown>, langue = 'fr') =>
  blocs(donnees, langue).find((b): b is Extract<Bloc, { type: 'lien' }> => b.type === 'lien')

// Les phrases de l'application (assets/i18n, etat.motifs), recopiees ici pour prouver qu'elles sont les memes.
const PHRASES: Record<string, { ens: string; fam: string; aucun: string; fermee: string }> = {
  fr: {
    ens: 'Aucun élève ne pouvait entrer (accès suspendu) : pas de remplacement ni de report.',
    fam: 'L’accès aux cours était suspendu : pas de remplacement ni de report.',
    aucun: 'Aucun élève n’était inscrit : pas de remplacement ni de report.',
    fermee: 'La classe est fermée.',
  },
  en: {
    ens: 'No student could enter (access suspended): no replacement and no postponement.',
    fam: 'Access to the lessons was suspended: no replacement and no postponement.',
    aucun: 'No student was enrolled: no replacement and no postponement.',
    fermee: 'The class is closed.',
  },
  ar: {
    ens: 'لم يكن بوسع أي طالب الدخول (الدخول معلّق): لا بديل ولا تأجيل.',
    fam: 'كان الدخول إلى الدروس معلّقًا: لا بديل ولا تأجيل.',
    aucun: 'لم يكن أي طالب مسجّلًا: لا بديل ولا تأجيل.',
    fermee: 'الفصل مغلق.',
  },
  es: {
    ens: 'Ningún alumno podía entrar (acceso suspendido): ni sustitución ni aplazamiento.',
    fam: 'El acceso a las clases estaba suspendido: ni sustitución ni aplazamiento.',
    aucun: 'No había ningún alumno inscrito: ni sustitución ni aplazamiento.',
    fermee: 'La clase está cerrada.',
  },
  pt: {
    ens: 'Nenhum aluno podia entrar (acesso suspenso): nem substituição nem adiamento.',
    fam: 'O acesso às aulas estava suspenso: nem substituição nem adiamento.',
    aucun: 'Não havia nenhum aluno inscrito: nem substituição nem adiamento.',
    fermee: 'A turma está encerrada.',
  },
}
const LIRE: Record<string, string> = { fr: 'Lire la suite', en: 'Read more', ar: 'اقرأ المزيد', es: 'Leer más', pt: 'Ler mais' }

const LONG = 'La classe change de jour à partir de janvier, parce que la salle de prière voisine est en travaux et '
  + 'que plusieurs familles ont demandé un horaire plus tôt le week-end ; la direction vous écrira la nouvelle date '
  + 'dès qu’elle sera fixée avec l’enseignant, et le planning le montrera.'

Deno.test('H27-BIS : sans motif, le courriel reste celui d’avant, mot pour mot', () => {
  for (const l of ECRITES) {
    const b = blocs(FAMILLE, l)
    assertEquals(b.map((x) => x.type), ['texte', 'texte', 'bouton', 'note'], l)
    assertEquals(lien(FAMILLE, l), undefined, l)
  }
  assertEquals(blocs(FAMILLE), blocs({ ...FAMILLE, motif_annulation: '   ', motif_annulation_code: 'inconnu' }))
})

Deno.test('H27-BIS : chaque code se dit par la phrase de l’application, dans les cinq langues, sous la phrase de l’annulation', () => {
  for (const l of ECRITES) {
    const p = PHRASES[l]
    const cas: Array<[Record<string, unknown>, string]> = [
      [{ ...ENSEIGNANT, motif_annulation_code: 'acces_suspendu' }, p.ens],
      [{ ...FAMILLE, motif_annulation_code: 'acces_suspendu' }, p.fam],
      [{ ...FAMILLE, motif_annulation_code: 'aucun_eleve' }, p.aucun],
      [{ ...ENSEIGNANT, motif_annulation_code: 'aucun_eleve' }, p.aucun],
      [{ ...FAMILLE, motif_annulation_code: 'classe_fermee' }, p.fermee],
    ]
    for (const [d, phrase] of cas) {
      const b = blocs(d, l)
      assertEquals(b.map((x) => x.type), ['texte', 'texte', 'texte', 'bouton', 'note'], `${l} ${d.motif_annulation_code}`)
      assertEquals(texteDe(b[2]), phrase, `${l} ${d.motif_annulation_code} ${d.portee}`)
    }
  }
})

Deno.test('H27-BIS : un code garde sa phrase, meme si un texte l’accompagne (la regle de l’application)', () => {
  const t = textes({ ...FAMILLE, motif_annulation_code: 'aucun_eleve', motif_annulation: 'texte interne' })
  assert(t.includes(PHRASES.fr.aucun), t)
  assert(!t.includes('texte interne'), t)
})

Deno.test('H27-BIS : le texte de la direction est cite tel quel, isole, sans « Lire la suite » quand il est court', () => {
  const court = 'Changement d’horaire de la classe'
  const attendu: Record<string, string> = {
    fr: `Motif : « \u2068${court}\u2069 ».`,
    en: `Reason: “\u2068${court}\u2069”.`,
    ar: `السبب: «\u2068${court}\u2069».`,
    es: `Motivo: «\u2068${court}\u2069».`,
    pt: `Motivo: «\u2068${court}\u2069».`,
  }
  for (const l of ECRITES) {
    const b = blocs({ ...FAMILLE, motif_annulation: court }, l)
    assertEquals(texteDe(b[2]), attendu[l], l)
    assertEquals(lien({ ...FAMILLE, motif_annulation: court }, l), undefined, l)
  }
  // La classe fermee, avec ce que la direction a ajoute.
  assertEquals(texteDe(blocs({ ...FAMILLE, motif_annulation_code: 'classe_fermee', motif_annulation: 'fusion avec An-Nas' })[2]),
    'La classe est fermée : « \u2068fusion avec An-Nas\u2069 ».')
  assertEquals(texteDe(blocs({ ...FAMILLE, motif_annulation_code: 'classe_fermee', motif_annulation: 'fusion avec An-Nas' }, 'ar')[2]),
    'الفصل مغلق: «\u2068fusion avec An-Nas\u2069».')
})

Deno.test('H27-BIS : un texte long se coupe, puis « Lire la suite » ouvre la page des notifications de la personne', () => {
  for (const l of ECRITES) {
    const b = blocs({ ...FAMILLE, motif_annulation: LONG }, l)
    assertEquals(b.map((x) => x.type), ['texte', 'texte', 'texte', 'lien', 'bouton', 'note'], l)
    const phrase = texteDe(b[2])
    assert(phrase.includes('La classe change de jour à partir de janvier'), phrase)
    assert(!phrase.includes('le planning le montrera'), `${l} : le texte entier ne doit pas etre dans le courriel`)
    assert(phrase.includes('…\u2069'), phrase)
    const x = lien({ ...FAMILLE, motif_annulation: LONG }, l)
    assertEquals(x?.libelle, LIRE[l], l)
    assertEquals(x?.href, `${APP}/#/tuteur/notifications`, l)
  }
  assertEquals(lien({ ...ENSEIGNANT, motif_annulation: LONG })?.href, `${APP}/#/enseignant/notifications`)
  assertEquals(lien({ ...FAMILLE, portee: 'soi', motif_annulation: LONG })?.href, `${APP}/#/eleve/notifications`)
  // Une portee inconnue : la destination de la notification, comme le bouton.
  assertEquals(lien({ ...FAMILLE, portee: undefined, motif_annulation: LONG })?.href,
    `${APP}/#/tuteur/classes/${GROUPE}/planning`)
  assertEquals(lien({ ...FAMILLE, motif_annulation_code: 'classe_fermee', motif_annulation: LONG })?.libelle, 'Lire la suite')
  assertEquals(lien({ ...FAMILLE, motif_annulation: LONG }, 'fr')?.texte, 'Le motif entier se lit dans l’application.')
})

Deno.test('H27-BIS : couper garde au plus le maximum de lettres, au dernier espace, et finit par « … »', () => {
  assertEquals(couperTexte('court', 160), { texte: 'court', coupe: false })
  const c = couperTexte(LONG, MOTIF_ANNULATION_MAX)
  assert(c.coupe)
  assert(Array.from(c.texte).length <= MOTIF_ANNULATION_MAX + 1, c.texte)
  assert(c.texte.endsWith('…') && !c.texte.endsWith(' …') && !c.texte.endsWith(',…'), c.texte)
  assert(LONG.startsWith(c.texte.slice(0, -1)), c.texte)
  // Une ecriture hors du latin se compte en lettres, jamais coupee au milieu d'une lettre.
  const arabe = 'تغيير موعد الفصل '.repeat(20)
  const a = couperTexte(arabe, MOTIF_ANNULATION_MAX)
  assert(a.coupe && Array.from(a.texte).length <= MOTIF_ANNULATION_MAX + 1, a.texte)
  // Les retours a la ligne d'un texte cite deviennent des espaces : il tient dans la phrase.
  const t = textes({ ...FAMILLE, motif_annulation: 'Ligne une\n\nLigne deux' })
  assert(t.includes('« \u2068Ligne une Ligne deux\u2069 »'), t)
})

Deno.test('H27-BIS : le courriel compose montre la raison et le lien, en HTML comme en texte', () => {
  const r = rendre({ modele: 'seance_annulee', categorie: 'classes', essentielle: true,
    donnees: { ...FAMILLE, motif_annulation: LONG } }, 'fr')
  const { html, texte } = composer(r.contenu)
  assert(html.includes(`href="${APP}/#/tuteur/notifications"`), html)
  assert(texte.includes(`Lire la suite : ${APP}/#/tuteur/notifications`), texte)
  assert(texte.includes('La classe change de jour'), texte)
})

// Relecture de la PR 1126 (24/12/2026) : un cours individuel ne se dit jamais « classe » dans ces courriels.
const CLASSE: Record<string, RegExp> = {
  fr: /classe/i, en: /\bclass\b/i, ar: /فصل/, es: /\bclase:|la clase\b|mi clase\b/i, pt: /turma/i,
}
Deno.test('cours individuel : seance annulee, nouvelle date et premier cours ne disent jamais « classe »', () => {
  const base = { ...FAMILLE, classe: 'Lecture B', format: 'individuel' }
  const tout = (modele: string, donnees: Record<string, unknown>, l: string) =>
    // Le corps et le bouton ; le pied de page (installer l'application) est le meme pour tous.
    rendre({ modele, categorie: 'classes', essentielle: true, donnees }, l).contenu.blocs
      .map((b) => b.type === 'texte' ? b.texte : b.type === 'bouton' ? b.libelle : '').join('\n')
  for (const l of ECRITES) {
    for (const code of ['acces_suspendu', 'aucun_eleve', 'cours_arrete']) {
      for (const portee of ['foyer', 'soi', 'classe']) {
        const dit = textes({ ...base, portee, motif_annulation_code: code }, l)
        assert(!CLASSE[l].test(dit), `${l}/${code}/${portee} : ${dit}`)
      }
    }
    for (const modele of ['seance_annulee', 'seance_reportee_fixee', 'premier_cours_demain']) {
      for (const portee of ['foyer', 'soi']) {
        const dit = tout(modele, { ...base, portee }, l)
        assert(!dit.includes('Lecture B') && !CLASSE[l].test(dit), `${l}/${modele}/${portee} : ${dit}`)
        // Une classe garde son nom.
        assert(tout(modele, { ...base, portee, format: undefined }, l).includes('Lecture B'), `${l}/${modele}`)
      }
    }
    const motif = textes({ ...base, motif_annulation_code: 'cours_arrete', motif_annulation: 'demande de la famille' }, l)
    assert(motif.includes('demande de la famille') && !CLASSE[l].test(motif), motif)
  }
})

// Relecture de la PR 1136 : ces avis partent aussi pour un cours individuel, sans que leur texte le sache ; ils ne disent
// donc « classe » a personne, avec ou sans date.
Deno.test('deplacee, absence, reportee, remplacement : jamais « classe »', () => {
  const sans = { ...FAMILLE, classe: undefined, seance_local: undefined, instant_local: undefined }
  for (const l of ECRITES) {
    for (const [modele, portees] of Object.entries({
      seance_deplacee: ['foyer'], enseignante_absente: ['foyer'], seance_reportee: ['foyer'], remplacement_inutile: ['x'],
      remplacement_propose: ['x'],
      titulaire_en_retard: ['soi', 'direction'], remplacement_pris: ['remplacant_maintenant', 'remplacant', 'foyer'],
    })) {
      for (const portee of portees) {
        const c = rendre({ modele, categorie: 'classes', essentielle: true, donnees: { ...sans, portee } }, l)
        const dit = c.contenu.blocs.map((b) => b.type === 'texte' ? b.texte : '').join('\n')
        assert(!CLASSE[l].test(dit), `${l}/${modele}/${portee} : ${dit}`)
      }
    }
  }
})
