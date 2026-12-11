// R-09 (11/12/2026) : plus aucun courriel a modele ne passe par une traduction automatique. Ce test garde la
// promesse : chaque modele du francais (la reference) existe en anglais et en arabe, avec les memes variables
// (les cles de donnees lues), les memes liens et les memes types de blocs ; et une langue sans modele prend
// l'anglais, puis le francais, jamais une traduction.

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { composer } from './gabarit.ts'
import { LANGUES, modelesConnus, rendre } from './modeles.ts'

const PRINCIPALES = ['fr', 'en', 'ar'] as const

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

Deno.test('R-09 : chaque modele existe en francais, en anglais et en arabe', () => {
  const manques: string[] = []
  for (const m of modelesConnus) {
    for (const l of PRINCIPALES) if (typeof LANGUES[l].modeles[m] !== 'function') manques.push(`${l}:${m}`)
  }
  assertEquals(manques, [], `modeles manquants : ${manques.join(', ')}`)
})

Deno.test('R-09 : memes variables, memes liens, memes blocs que le francais', () => {
  for (const m of modelesConnus) {
    const ref = variablesLues('fr', m)
    const base = { modele: m, categorie: 'classes', essentielle: false, donnees: { ...RICHES, langue_source: 'fr' } }
    const rf = composer(rendre(base, 'fr').contenu)
    const cf = rendre(base, 'fr').contenu
    for (const l of ['en', 'ar'] as const) {
      assertEquals(variablesLues(l, m), ref, `${l} ${m} : variables differentes du francais`)
      // Un message libre s'ecrit dans sa langue d'ecriture : on la donne ici egale a la langue demandee.
      const r = rendre({ ...base, donnees: { ...base.donnees, langue_source: l } }, l)
      assertEquals(r.traduireDepuis, undefined, `${l} ${m} : jamais traduit`)
      assertEquals(r.contenu.langue, l, `${l} ${m} : langue du texte`)
      assertEquals(liens(composer(r.contenu).html), liens(rf.html), `${l} ${m} : liens`)
      assertEquals(r.contenu.blocs.map((b) => b.type), cf.blocs.map((b) => b.type), `${l} ${m} : blocs`)
      assert(r.contenu.sujet.trim() !== '' && r.contenu.titre.trim() !== '', `${l} ${m} : sujet et titre`)
    }
  }
})

Deno.test('R-09 : une langue sans modele prend l anglais, puis le francais, jamais une traduction', () => {
  for (const m of modelesConnus) {
    for (const l of ['es', 'pt', 'ff', 'de']) {
      const r = rendre({ modele: m, categorie: 'classes', essentielle: false, donnees: { ...RICHES, langue_source: 'fr' } }, l)
      if (m === 'message_libre' || m === 'nouvelles') continue
      assertEquals(r.traduireDepuis, undefined, `${l} ${m}`)
      const attendue = LANGUES[l]?.modeles[m] ? l : 'en'
      assertEquals(r.contenu.langue, attendue, `${l} ${m}`)
      assertEquals(r.contenu.noteTraduction, undefined, `${l} ${m}`)
    }
  }
})

Deno.test('R-09 : seuls les messages libres de la direction gardent une traduction', () => {
  const libre = (modele: string, source: string) =>
    rendre({ modele, categorie: 'direction', essentielle: true, donnees: { sujet: 'S', corps: 'C', langue_source: source } }, 'en')
  for (const m of ['message_libre', 'nouvelles']) {
    assertEquals(libre(m, 'fr').traduireDepuis, 'fr', m)
    assertEquals(libre(m, 'en').traduireDepuis, undefined, m)
  }
})
