// COURRIELS-SANS-GOOGLE (directeur, 11/12/2026 : « Pour les emails, on doit desactiver Google Traduction parce que ca
// coute trop cher. Il faut preparer tous les scenarios, tous les templates. ») : plus aucun courriel ne passe par une
// traduction automatique. Ce test garde la promesse : chaque modele du francais (la reference) existe dans chacune
// des cinq langues ecrites (fr, en, ar, es, pt), avec les memes variables (les cles de donnees lues), les memes liens
// et les memes types de blocs ; une langue absente du registre prend l'anglais ; un texte ecrit par une personne
// garde sa langue d'ecriture.

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { composer } from './gabarit.ts'
import { LANGUES, modelesConnus, rendre } from './modeles.ts'

/// Les langues que l'application propose pour les courriels (`public.langues_communication`, migration
/// 20261023140000) et qui sont ecrites a la main. Le pulaar (`ff`) y figure aussi, sans modele : il prend l'anglais.
const ECRITES = ['fr', 'en', 'ar', 'es', 'pt'] as const

// Des donnees assez riches pour que chaque branche d'un modele lise toutes ses variables.
const RICHES: Record<string, unknown> = {
  prenom: 'Awa', code: 'ABCD-EFGH-JKMN', expire_le: '2026-12-30T10:00:00Z', precisions: 'Une precision.',
  debut_local: '2026-12-12T18:00:00', fuseau: 'Europe/Paris', sorte: 'quinze', creneauxOuverts: true,
  modele: 'refus_niveau', jeton_desinscription: 'abc', destination: '/attente',
  date_reponse: '2026-10-14T09:12:00Z', formulaire: 'Enseignants 2026',
}

/// Les cles de donnees qu'un modele lit : un Proxy note chaque acces.
function variablesLues(langue: string, modele: string): string[] {
  const lues = new Set<string>()
  const donnees = new Proxy({ ...RICHES }, {
    get(cible, cle) {
      if (typeof cle === 'string') lues.add(cle)
      return (cible as Record<string, unknown>)[cle as string]
    },
    has(cible, cle) {
      if (typeof cle === 'string') lues.add(cle)
      return cle in cible
    },
  })
  const fabrique = LANGUES[langue].modeles[modele]
  fabrique(donnees)
  return [...lues].sort()
}

const liens = (html: string) => [...html.matchAll(/href="([^"]+)"/g)].map((x) => x[1]).sort()

Deno.test('parite : chaque modele existe dans chacune des cinq langues', () => {
  assertEquals(Object.keys(LANGUES).sort(), [...ECRITES].sort())
  const manques: string[] = []
  for (const m of modelesConnus) {
    for (const l of ECRITES) if (typeof LANGUES[l].modeles[m] !== 'function') manques.push(`${l}:${m}`)
  }
  assertEquals(manques, [], `modeles manquants : ${manques.join(', ')}`)
  // Aucune langue n'a de modele que le francais ignore.
  for (const l of ECRITES) {
    const en_trop = Object.keys(LANGUES[l].modeles).filter((m) => !modelesConnus.includes(m))
    assertEquals(en_trop, [], `${l} : modeles inconnus du francais`)
  }
})

Deno.test('parite : memes variables, memes liens, memes blocs que le francais, dans sa propre langue', () => {
  for (const m of modelesConnus) {
    const ref = variablesLues('fr', m)
    const base = { modele: m, categorie: 'classes', essentielle: false, donnees: { ...RICHES, langue_source: 'fr' } }
    const rf = composer(rendre(base, 'fr').contenu)
    const cf = rendre(base, 'fr').contenu
    for (const l of ECRITES) {
      assertEquals(variablesLues(l, m), ref, `${l} ${m} : variables differentes du francais`)
      // Un message libre s'ecrit dans sa langue d'ecriture : on la donne ici egale a la langue demandee.
      const r = rendre({ ...base, donnees: { ...base.donnees, langue_source: l } }, l)
      assertEquals(r.contenu.langue, l, `${l} ${m} : langue du texte`)
      assertEquals(r.contenu.noteLangue, undefined, `${l} ${m} : aucune note de langue`)
      assertEquals(r.contenu.droiteAGauche === true, l === 'ar', `${l} ${m} : sens de lecture`)
      assertEquals(liens(composer(r.contenu).html), liens(rf.html), `${l} ${m} : liens`)
      assertEquals(r.contenu.blocs.map((b) => b.type), cf.blocs.map((b) => b.type), `${l} ${m} : blocs`)
      assert(r.contenu.sujet.trim() !== '' && r.contenu.titre.trim() !== '', `${l} ${m} : sujet et titre`)
      assert(!JSON.stringify(r.contenu).includes('undefined'), `${l} ${m} : « undefined » dans le texte`)
    }
  }
})

Deno.test('parite : chaque langue a ses raisons, son lien de desinscription et sa ligne de langue', () => {
  const categories = Object.keys(LANGUES.fr.raisons)
  for (const l of ECRITES) {
    for (const c of categories) assert((LANGUES[l].raisons[c] ?? '').length > 20, `${l} : raison ${c}`)
    assert(LANGUES[l].desinscription.length > 5, `${l} : desinscription`)
    assert(LANGUES[l].ecritEn('X').includes('X') && LANGUES[l].ecritEn(null).length > 20, `${l} : ligne de langue`)
  }
})

Deno.test('une langue absente du registre prend l anglais, jamais une traduction', () => {
  for (const m of modelesConnus) {
    if (m === 'message_libre' || m === 'nouvelles') continue
    for (const l of ['ff', 'de', 'sw']) {
      const r = rendre({ modele: m, categorie: 'classes', essentielle: false, donnees: { ...RICHES } }, l)
      assertEquals(r.contenu.langue, 'en', `${l} ${m}`)
      assertEquals(r.contenu.noteLangue, undefined, `${l} ${m}`)
    }
  }
})

Deno.test('un texte ecrit par une personne garde sa langue ; le cadre suit le destinataire', () => {
  const libre = (modele: string, donnees: Record<string, unknown>, langue: string) =>
    rendre({ modele, categorie: 'direction', essentielle: true, donnees }, langue).contenu
  for (const m of ['message_libre', 'nouvelles']) {
    // Meme langue : aucune ligne de langue.
    const meme = libre(m, { sujet: 'Hi', corps: 'Hello.', langue_source: 'en' }, 'en')
    assertEquals([meme.langue, meme.noteLangue], ['en', undefined], m)
    // Ecrit en arabe, lu en francais : corps arabe de droite a gauche, cadre francais.
    const ar = libre(m, { sujet: 'إعلان', corps: 'تبدأ الدراسة يوم الاثنين.', langue_source: 'ar' }, 'fr')
    assertEquals(ar.langue, 'ar', m)
    assertEquals(ar.droiteAGauche, true, m)
    assertEquals(ar.blocs, [{ type: 'texte', texte: 'تبدأ الدراسة يوم الاثنين.' }], m)
    assertEquals(ar.raison, LANGUES.fr.raisons.direction, m)
    assertEquals(ar.libelleDesinscription, LANGUES.fr.desinscription, m)
    assertEquals(ar.noteLangue, 'Ce message a été écrit en arabe ; il vous est envoyé tel quel.', m)
    // Pour chaque destinataire ecrit : la ligne de langue dans SA langue.
    for (const l of ECRITES) {
      const c = libre(m, { sujet: 'S', corps: 'La rentrée est lundi.', langue_source: l === 'fr' ? 'en' : 'fr' }, l)
      assertEquals(c.noteLangue, LANGUES[l].ecritEn(new Intl.DisplayNames([l], { type: 'language' }).of(l === 'fr' ? 'en' : 'fr') ?? null), `${m} ${l}`)
      assertEquals(c.raison, LANGUES[l].raisons.direction, `${m} ${l}`)
    }
  }
})

Deno.test('langue d ecriture absente : lue sur place (arabe, francais, anglais, espagnol, portugais), sinon inconnue', () => {
  const lu = (corps: string, langue = 'fr') =>
    rendre({ modele: 'message_libre', categorie: 'nouvelles', essentielle: true, donnees: { sujet: '', corps } }, langue).contenu
  assertEquals(lu('السلام عليكم، تبدأ الدراسة يوم الاثنين بإذن الله.').langue, 'ar')
  assertEquals(lu('Les cours reprennent lundi pour tous les élèves de la classe et nous vous attendons.', 'en').langue, 'fr')
  assertEquals(lu('Classes start again on Monday for all the students and we are waiting for you.').langue, 'en')
  assertEquals(lu('Las clases vuelven el lunes para todos los alumnos y usted está invitado con su familia.').langue, 'es')
  assertEquals(lu('As aulas voltam na segunda-feira e você é bem-vindo com a sua família e os seus filhos.').langue, 'pt')
  // Rien de sur : aucune ligne de langue (jamais « ecrit en … » au hasard), cadre et balise dans la langue du lecteur.
  const inconnu = lu('OK', 'es')
  assertEquals([inconnu.langue, inconnu.noteLangue], ['es', undefined])
})

// COURRIELS-COMPLETS (directeur, 11/12/2026 : « elargis ta liste ») : chaque avis du quotidien (`modeles_quotidien.ts`)
// existe dans chaque langue avec TOUTES ses variantes (aucune langue ne retombe sur une autre variante), et la variante
// choisie suit les donnees de la notification.
Deno.test('quotidien : chaque variante ecrite dans les cinq langues, et choisie par les donnees', async () => {
  const { QUOTIDIEN } = await import('./modeles_quotidien.ts')
  const cles = Object.keys(QUOTIDIEN)
  assertEquals(cles.length, 35)
  for (const cle of cles) {
    assert(modelesConnus.includes(cle), `${cle} : absent du registre`)
    const ref = Object.keys(QUOTIDIEN[cle].textes.fr).sort()
    for (const l of ECRITES) {
      assertEquals(Object.keys(QUOTIDIEN[cle].textes[l]).sort(), ref, `${l} ${cle} : variantes`)
      for (const quatre of Object.values(QUOTIDIEN[cle].textes[l])) {
        assert(quatre.every((x) => x.trim() !== ''), `${l} ${cle} : texte vide`)
      }
    }
  }
  const phrase = (m: string, d: Record<string, unknown>, l = 'fr') =>
    JSON.stringify(rendre({ modele: m, categorie: 'classes', essentielle: false, donnees: d }, l).contenu.blocs)
  assert(phrase('pause_repondue', { decision: 'acceptee' }).includes('est acceptée'))
  assert(phrase('pause_repondue', { decision: 'refusee' }).includes('n’est pas acceptée'))
  assert(phrase('capacites_changees', { invitation: true }, 'ar').includes('تدعوك الإدارة'))
  assert(phrase('paiement_echoue', { portee: 'direction' }, 'es').includes('Un pago ha fallado'))
  assert(phrase('creneaux_reponse_famille', { reponse: 'refusee' }, 'pt').includes('recusou'))
  // L'arabe se lit de droite a gauche ; le lien suit la destination de la notification.
  const r = rendre({ modele: 'creneau_contre_propose', categorie: 'inscription', essentielle: false,
    donnees: { destination: '/tuteur/demandes' } }, 'ar').contenu
  assertEquals(r.droiteAGauche, true)
  assert(composer(r).html.includes('https://app.rewayahacademy.com/#/tuteur/demandes'))
})
