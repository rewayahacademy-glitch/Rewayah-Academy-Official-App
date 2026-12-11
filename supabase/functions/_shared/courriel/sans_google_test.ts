// COURRIELS-SANS-GOOGLE (directeur, 11/12/2026 : « Pour les emails, on doit desactiver Google Traduction parce que ca
// coute trop cher ») : la preuve qu'aucun chemin d'envoi d'un courriel n'appelle plus Google.
//
// 1. Statique : le graphe des imports du travailleur `courriels-envoi`, pour sa partie courriel (rendre, composer,
//    envoyer, preparer l'adresse invitee), ne contient aucun fichier qui parle a Google Traduction ou lit sa cle ; et
//    aucun module de `_shared/courriel/` n'importe un module des annonces.
// 2. A l'execution : chaque modele, dans chaque langue (et dans une langue absente du registre), et chaque texte libre
//    ecrit dans une autre langue que celle du destinataire, se rend et se compose sans un seul appel reseau.
//
// Lancer : deno test --allow-read supabase/functions/_shared/courriel/

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { composer } from './gabarit.ts'
import { LANGUES, modelesConnus, rendre } from './modeles.ts'

const GOOGLE = /translation\.googleapis|translate\/v2|GOOGLE_TRADUCTION_CLE|traducteurGoogle|detecteurGoogle/
const ici = new URL('./', import.meta.url)
const fonctions = new URL('../../', import.meta.url)

/// Les imports locaux (relatifs) d'un fichier : `import … from`, `export … from`, `import '…'` et `import('…')`.
function importsLocaux(texte: string, u: URL): URL[] {
  const motifs = [
    /(?:import|export)[^'"]*?from\s+['"](\.[^'"]+)['"]/g,
    /import\s+['"](\.[^'"]+)['"]/g,
    /import\(\s*['"](\.[^'"]+)['"]\s*\)/g,
  ]
  return motifs.flatMap((r) => [...texte.matchAll(r)].map((m) => new URL(m[1], u)))
}

/// Les fichiers locaux atteints depuis `departs` (`npm:` et `jsr:` ne sont pas locaux).
function graphe(departs: URL[]): Map<string, string> {
  const vus = new Map<string, string>()
  const pile = [...departs]
  while (pile.length > 0) {
    const u = pile.pop()!
    if (vus.has(u.href)) continue
    const texte = Deno.readTextFileSync(u)
    vus.set(u.href, texte)
    pile.push(...importsLocaux(texte, u))
  }
  return vus
}

Deno.test('statique : aucun module des courriels ne parle a Google ni n importe un module des annonces', () => {
  for (const f of Deno.readDirSync(ici)) {
    if (!f.isFile || !f.name.endsWith('.ts')) continue
    const texte = Deno.readTextFileSync(new URL(f.name, ici))
    if (f.name === 'sans_google_test.ts') continue
    assert(!GOOGLE.test(texte), `${f.name} : reference a Google Traduction`)
    assert(!/['"]\.\.\/annonces\//.test(texte), `${f.name} : importe un module des annonces`)
  }
  // L'ancien traducteur des courriels n'existe plus.
  let existe = true
  try {
    Deno.statSync(new URL('traduction.ts', ici))
  } catch {
    existe = false
  }
  assertEquals(existe, false, '_shared/courriel/traduction.ts doit rester supprime')
})

/// ANNONCES-SANS-GOOGLE (11/12/2026) : plus aucune fonction Edge ni module partage ne parle a Google Traduction.
Deno.test('statique : aucun fichier de supabase/functions ne parle a Google Traduction', () => {
  const motif = /translation\.googleapis|translate\/v2|GOOGLE_TRADUCTION|google_traduction|traducteurGoogle|detecteurGoogle|traduire_annonces/
  const vus: string[] = []
  const parcourir = (dossier: URL) => {
    for (const f of Deno.readDirSync(dossier)) {
      const u = new URL(f.name + (f.isDirectory ? '/' : ''), dossier)
      if (f.isDirectory) parcourir(u)
      else if (f.name.endsWith('.ts') && f.name !== 'sans_google_test.ts') {
        vus.push(u.pathname)
        assert(!motif.test(Deno.readTextFileSync(u)), `${u.pathname} : reference a Google Traduction`)
      }
    }
  }
  parcourir(fonctions)
  assert(vus.length > 20, `${vus.length} fichiers lus`)
  for (const mort of ['_shared/annonces/google_traduction.ts', '_shared/annonces/traduire_annonces.ts']) {
    let existe = true
    try {
      Deno.statSync(new URL(mort, fonctions))
    } catch {
      existe = false
    }
    assertEquals(existe, false, `${mort} doit rester supprime`)
  }
})

Deno.test('statique : le chemin d envoi de courriels-envoi n atteint jamais Google', () => {
  const travailleur = new URL('courriels-envoi/index.ts', fonctions)
  const source = Deno.readTextFileSync(travailleur)
  // Le travailleur n'importe aucun traducteur de courriel.
  assert(!/traduction\.ts|traduireContenu|traduireDepuis/.test(source), 'courriels-envoi traduit encore un courriel')
  const sansCommentaires = source.replace(/^\s*\/\/.*$/gm, '')
  const boucle = sansCommentaires.slice(sansCommentaires.indexOf('while ('))
  assert(boucle.length > 100, 'boucle des courriels introuvable')
  assert(!/traduire|Traducteur|translat|google/i.test(boucle), 'la boucle des courriels appelle une traduction')
  // Tout ce que le travailleur importe, et tout ce que ces
  // fichiers importent a leur tour : aucun ne parle a Google.
  const departs = importsLocaux(source, travailleur)
  assert(!departs.some((u) => u.pathname.includes('/_shared/annonces/')), 'courriels-envoi importe un module des annonces')
  const atteints = graphe(departs)
  assert([...atteints.keys()].some((k) => k.endsWith('/_shared/courriel/modeles.ts')), 'modeles.ts atteint')
  assert([...atteints.keys()].some((k) => k.endsWith('/_shared/courriel/transport.ts')), 'transport.ts atteint')
  for (const [fichier, texte] of atteints) {
    assert(!GOOGLE.test(texte), `${fichier} : reference a Google Traduction sur le chemin d envoi`)
  }
})

Deno.test('execution : rendre et composer chaque courriel ne fait aucun appel reseau', () => {
  const appels: string[] = []
  const vrai = globalThis.fetch
  globalThis.fetch = ((entree: RequestInfo | URL) => {
    appels.push(String(entree instanceof Request ? entree.url : entree))
    return Promise.reject(new Error('aucun appel reseau attendu'))
  }) as typeof fetch
  try {
    const donnees = { prenom: 'Awa', code: 'ABCD-EFGH-JKMN', expire_le: '2026-12-30T10:00:00Z', debut_local: '2026-12-12T18:00:00',
      fuseau: 'Europe/Paris', jeton_desinscription: 'abc', sujet: 'Rentrée', corps: 'La rentrée est lundi pour tous les élèves.' }
    let rendus = 0
    for (const m of modelesConnus) {
      for (const l of [...Object.keys(LANGUES), 'ff']) {
        for (const source of ['fr', 'en', 'ar', 'es', 'pt', 'ff', undefined]) {
          const r = rendre({ modele: m, categorie: 'nouvelles', essentielle: false, donnees: { ...donnees, langue_source: source } }, l)
          assert(composer(r.contenu).html.length > 0)
          rendus++
        }
      }
    }
    assert(rendus > 1500, `${rendus} rendus`)
  } finally {
    globalThis.fetch = vrai
  }
  assertEquals(appels, [], `appels reseau : ${appels.join(', ')}`)
})
