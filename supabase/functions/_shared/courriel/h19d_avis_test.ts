// H19-D (18/12/2026) : les courriels disent la verite et ouvrent la page de l'objet.
//   S1-3 : « Accepter et placer » : le courriel d'acceptation dit la classe de chaque eleve place
//          (donnees posees par private.h19d_admission_placee, migration 20261219900000), dans les cinq langues ;
//   S2-7 : un courriel de la direction sur un candidat ouvre son dossier ;
//   S2-2, S2-3 : les liens de repli des remboursements.

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { APP, composer } from './gabarit.ts'
import { LANGUES, rendre } from './modeles.ts'
import { lienApp } from './outils.ts'

const ECRITES = ['fr', 'en', 'ar', 'es', 'pt'] as const
const CLASSE_ID = '0b7c4a7e-1f2a-4c3d-9e8f-123456789abc'

// Ce que pose le serveur quand un enfant est place dans une classe qui a son enseignant, et qu'il est le seul.
const UN_PLACE = {
  prenom: 'Awa',
  places: [{ prenom: 'Lina', soi: false, classe: 'Al-Fatiha', enseignant: true,
    prochaine_local: '2026-12-21T18:00:00', fuseau: 'Europe/Paris' }],
  classes: 1,
  a_placer_soi: false,
  destination: `/tuteur/classes/${CLASSE_ID}`,
}

// Deux enfants places (l'un dans une classe sans enseignant), un troisieme et le titulaire restent a placer.
const MELANGE = {
  prenom: 'Awa',
  places: [
    { prenom: 'Lina', soi: false, classe: 'Al-Fatiha', enseignant: true,
      prochaine_local: '2026-12-21T18:00:00', fuseau: 'Europe/Paris' },
    { prenom: 'Yanis', soi: false, classe: 'An-Nas', enseignant: false },
  ],
  classes: 2,
  a_placer: ['Sara'],
  a_placer_soi: true,
}

const html = (modele: string, donnees: Record<string, unknown>, langue = 'fr') =>
  composer(rendre({ modele, categorie: 'inscription', essentielle: true, donnees }, langue).contenu).html
const blocs = (modele: string, donnees: Record<string, unknown>, langue = 'fr') =>
  rendre({ modele, categorie: 'inscription', essentielle: true, donnees }, langue).contenu.blocs
const textes = (modele: string, donnees: Record<string, unknown>, langue = 'fr') =>
  JSON.stringify(blocs(modele, donnees, langue))
const liens = (h: string) => [...h.matchAll(/href="([^"]+)"/g)].map((x) => x[1]).sort()

Deno.test('S1-3 : accepte et place, le courriel dit la classe, la premiere seance, et ouvre la classe', () => {
  const t = textes('admission_acceptee', UN_PLACE)
  assert(t.includes('Lina rejoint la classe « Al-Fatiha ». Première séance : le 21 décembre 2026 à 18:00 (heure de Paris).'), t)
  assert(t.includes('Le premier paiement se fait au début, avant le premier cours.'), t)
  assert(!t.includes('Choisissez un horaire'), 'plus de « Choisissez un horaire » quand tout le monde est place')
  assert(!t.includes('Nous vous prévenons dès que votre classe est prête'), t)
  const b = blocs('admission_acceptee', UN_PLACE).find((x) => x.type === 'bouton')
  assertEquals(b, { type: 'bouton', libelle: 'Voir la classe', href: `${APP}/#/tuteur/classes/${CLASSE_ID}` })
})

Deno.test('S1-3 : une classe sans enseignant et des eleves encore a placer se disent ; le bouton reste « Choisir un horaire »', () => {
  const t = textes('admission_acceptee', MELANGE)
  assert(t.includes('Yanis rejoint la classe « An-Nas ». Il reste à lui affecter son enseignant ; vous serez prévenu.'), t)
  assert(t.includes('Pour vous et pour Sara, choisissez un horaire dans l’application'), t)
  const b = blocs('admission_acceptee', MELANGE).find((x) => x.type === 'bouton')
  assertEquals(b, { type: 'bouton', libelle: 'Choisir un horaire', href: `${APP}/#/` })
  // Seulement le titulaire a placer, ou seulement d'autres.
  assert(textes('admission_acceptee', { ...MELANGE, a_placer: undefined }).includes('Pour vos propres cours, choisissez'))
  assert(textes('admission_acceptee', { ...MELANGE, a_placer_soi: false }).includes('Pour Sara, choisissez'))
})

Deno.test('S1-3 : le titulaire place lui-meme lit « Vous rejoignez » ; plusieurs classes : « Voir les classes »', () => {
  const soi = { places: [{ soi: true, classe: 'Al-Baqara', enseignant: true }], classes: 1, a_placer_soi: false,
    destination: '/eleve' }
  const t = textes('admission_acceptee', soi)
  assert(t.includes('Vous rejoignez la classe « Al-Baqara ».'), t)
  assert(liens(html('admission_acceptee', soi)).includes(`${APP}/#/eleve`))
  const deux = { ...MELANGE, a_placer: undefined, a_placer_soi: false, destination: '/tuteur' }
  const b = blocs('admission_acceptee', deux).find((x) => x.type === 'bouton')
  assertEquals(b, { type: 'bouton', libelle: 'Voir les classes', href: `${APP}/#/tuteur` })
})

Deno.test('S1-3 : sans placement (ou donnees illisibles), le courriel d acceptation ne change pas', () => {
  for (const d of [{ prenom: 'Awa' }, { prenom: 'Awa', places: [] }, { prenom: 'Awa', places: [{ soi: false }] },
    { prenom: 'Awa', places: 'x' }]) {
    const t = textes('admission_acceptee', d)
    assert(t.includes('1. Choisissez un horaire dans l’application, parmi ceux qui sont ouverts.'), JSON.stringify(d))
    assert(t.includes('2. Nous vous prévenons dès que votre classe est prête.'), JSON.stringify(d))
  }
})

/// Les cles de donnees qu'un modele lit (le meme Proxy que modeles_parite_test.ts).
function variablesLues(langue: string, modele: string, d: Record<string, unknown>): string[] {
  const lues = new Set<string>()
  const donnees = new Proxy({ ...d }, {
    get(cible, cle) {
      if (typeof cle === 'string') lues.add(cle)
      return (cible as Record<string, unknown>)[cle as string]
    },
    has(cible, cle) {
      if (typeof cle === 'string') lues.add(cle)
      return cle in cible
    },
  })
  LANGUES[langue].modeles[modele](donnees)
  return [...lues].sort()
}

Deno.test('S1-3 : la variante « placee » existe dans les cinq langues : memes variables, memes liens, memes blocs', () => {
  for (const d of [UN_PLACE, MELANGE]) {
    const ref = variablesLues('fr', 'admission_acceptee', d)
    const fr = rendre({ modele: 'admission_acceptee', categorie: 'inscription', essentielle: true, donnees: d }, 'fr').contenu
    for (const l of ECRITES) {
      const r = rendre({ modele: 'admission_acceptee', categorie: 'inscription', essentielle: true, donnees: d }, l).contenu
      assertEquals(variablesLues(l, 'admission_acceptee', d), ref, `${l} : variables`)
      assertEquals(liens(composer(r).html), liens(composer(fr).html), `${l} : liens`)
      assertEquals(r.blocs.map((b) => b.type), fr.blocs.map((b) => b.type), `${l} : blocs`)
      assertEquals(r.langue, l)
      const texte = JSON.stringify(r.blocs)
      assert(!texte.includes('undefined') && !texte.includes('null'), `${l} : texte incomplet`)
      // Le prenom et le nom de la classe sont dits dans chaque langue.
      assert(texte.includes('Lina') && texte.includes('Al-Fatiha'), `${l} : prenom et classe`)
    }
  }
  // L'arabe isole les noms latins (ordre de lecture).
  assert(textes('admission_acceptee', UN_PLACE, 'ar').includes('\u2068Lina\u2069'))
})

Deno.test('S2-7 : un courriel de la direction sur un candidat ouvre son dossier ; sans reference, la liste', () => {
  const dossier = `${APP}/#/admin/personnes/candidatures/CAND-0012345?vue=candidats&depuis=liste`
  assertEquals(lienApp({ destination: '/admin/personnes/candidatures', reference: 'CAND-0012345' }, '/admin'), dossier)
  assertEquals(lienApp({ destination: '/admin/personnes/dossiers', reference: 'CAND-0012345' }, '/admin'), dossier)
  assertEquals(lienApp({ reference: 'CAND-0012345' }, '/admin/personnes/candidatures'), dossier)
  // Reference absente ou d'une autre forme : la liste, comme avant.
  assertEquals(lienApp({ destination: '/admin/personnes/candidatures' }, '/admin'), `${APP}/#/admin/personnes/candidatures`)
  assertEquals(lienApp({ destination: '/admin/personnes/candidatures', reference: 'cand-1"><x' }, '/admin'),
    `${APP}/#/admin/personnes/candidatures`)
  // Une autre page ne lit jamais la reference.
  assertEquals(lienApp({ destination: '/attente', reference: 'CAND-0012345' }, '/admin'), `${APP}/#/attente`)
  // Le rappel d'entretien de la direction, dans chaque langue : le bouton ouvre le dossier et le dit au singulier.
  const d = { destination: '/admin/personnes/candidatures', reference: 'CAND-0012345', debut_local: '2026-12-21T18:00:00' }
  const libelles: Record<string, string> = { fr: 'Voir la candidature', en: 'See the application', ar: 'عرض الترشح',
    es: 'Ver la candidatura', pt: 'Ver a candidatura' }
  for (const l of ECRITES) {
    const b = blocs('entretien_rappel_direction', d, l).find((x) => x.type === 'bouton')
    assertEquals(b, { type: 'bouton', libelle: libelles[l], href: dossier }, l)
  }
  const sans = blocs('entretien_rappel_direction', { destination: '/admin/personnes/candidatures' }).find((x) => x.type === 'bouton')
  assertEquals(sans, { type: 'bouton', libelle: 'Voir les candidatures', href: `${APP}/#/admin/personnes/candidatures` })
  // Les avis du quotidien sur un candidat : avec la reference, le bouton nomme le dossier qu'il ouvre ; sans, la liste.
  const quotidiens: Record<string, [string, string]> = {
    candidature_enseignant_a_examiner: ['/admin/personnes/candidatures', 'Ouvrir la candidature'],
    piece_identite_deposee: ['/admin/personnes/dossiers', 'Ouvrir le dossier'],
    entretien_annule: ['/admin/personnes/candidatures', 'Ouvrir la candidature'],
  }
  for (const [m, [dest, libelle]] of Object.entries(quotidiens)) {
    const avec = blocs(m, { destination: dest, reference: 'CAND-0012345' }).find((x) => x.type === 'bouton')
    assertEquals(avec, { type: 'bouton', libelle, href: dossier }, m)
    const liste = blocs(m, { destination: dest }).find((x) => x.type === 'bouton') as { libelle: string; href: string }
    assert(liste.libelle.startsWith('Ouvrir les '), m)
    assert(!liste.href.includes('CAND-'), m)
    for (const l of ECRITES) {
      const b = blocs(m, { destination: dest, reference: 'CAND-0012345' }, l).find((x) => x.type === 'bouton') as
        { libelle: string; href: string }
      assertEquals(b.href, dossier, `${m} ${l}`)
      const bl = blocs(m, { destination: dest }, l).find((x) => x.type === 'bouton') as { libelle: string }
      assert(b.libelle !== bl.libelle, `${m} ${l} : le bouton du dossier se distingue de celui de la liste`)
    }
  }
})

Deno.test('S2-2, S2-3 : les remboursements ouvrent les paiements (direction : onglet Paiements ; famille : ses paiements)', () => {
  for (const l of ECRITES) {
    // La destination de la notification d'abord (posee par le serveur).
    assert(liens(html('remboursement_effectue', { destination: '/tuteur/compte/paiements' }, l))
      .includes(`${APP}/#/tuteur/compte/paiements`), l)
    assert(liens(html('remboursement_effectue', { destination: '/eleve/finances/mouvements' }, l))
      .includes(`${APP}/#/eleve/finances/mouvements`), l)
    // Sans destination, le repli n'est plus la recharge.
    for (const m of ['remboursement_effectue', 'litige_ouvert', 'litige_clos']) {
      const h = html(m, {}, l)
      assert(liens(h).includes(`${APP}/#/tuteur/compte/paiements`), `${l} ${m}`)
      assert(!h.includes('/tuteur/foyer/recharge'), `${l} ${m}`)
    }
    for (const m of ['remboursement_demande', 'remboursement_echec']) {
      assert(liens(html(m, {}, l)).includes(`${APP}/#/admin/finance/paiements`), `${l} ${m}`)
    }
  }
})

// PAIEMENT S2b (24/12/2026) : un mois rembourse n'est pas un paiement oublie ; la famille lit la decision, pas la demande.
Deno.test('S2b : acces suspendu apres un remboursement, et reponse a une demande de remboursement', () => {
  for (const l of ECRITES) {
    assert(html('acces_suspendu_paiement', { cause: 'remboursement' }, l) !== html('acces_suspendu_paiement', { cause: 'litige' }, l), l)
    const [demande, oui, non] = [{}, { etat: 'acceptee' }, { etat: 'refusee' }].map((d) => html('remboursement_demande', d, l))
    assert(demande !== oui && oui !== non && demande !== non, l)
  }
  assert(html('acces_suspendu_paiement', { cause: 'remboursement' }, 'fr').includes('Votre mois est remboursé'))
  assert(!html('acces_suspendu_paiement', { cause: 'remboursement' }, 'fr').includes('pas reçu'))
})
