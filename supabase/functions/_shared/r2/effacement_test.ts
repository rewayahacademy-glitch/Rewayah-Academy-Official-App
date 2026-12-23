import { assertEquals, assertRejects } from 'jsr:@std/assert@1'
import { effacer, LOT_EFFACEMENT, LOTS_EFFACEMENT_MAX, lireObjetsDus, type SeauEffacable } from './effacement.ts'

const objet = (n: number, piece: boolean, seau = 'kyc') => ({
  nature: piece ? 'piece' : 'sans_fiche',
  piece: piece ? `p${n}` : null,
  seau,
  cle: `dossier/${n}.jpg`,
})

Deno.test('effacement : rien n\'est du (essai a blanc), aucun fichier n\'est touche', async () => {
  const bilan = await effacer({
    lire: () => Promise.resolve([]),
    retirer: () => Promise.reject(new Error('ne doit pas etre appele')),
    marquer: () => Promise.reject(new Error('ne doit pas etre appele')),
  })
  assertEquals(bilan, { pieces: 0, autres: 0, echecs: 0, lots: 0 })
})

Deno.test('effacement : chaque seau est retire a part, la base recoit fiches et autres fichiers', async () => {
  const retraits: [SeauEffacable, string[]][] = []
  const marques: [string[], number, number][] = []
  const bilan = await effacer({
    lire: () => Promise.resolve([objet(1, true), objet(2, false), objet(3, false, 'avatars'), objet(4, true, 'r2')]),
    retirer: (seau, cles) => {
      retraits.push([seau, cles])
      return Promise.resolve(cles)
    },
    marquer: (p, a, e) => {
      marques.push([p, a, e])
      return Promise.resolve(p.length)
    },
  })
  assertEquals(retraits, [
    ['kyc', ['dossier/1.jpg', 'dossier/2.jpg']],
    ['avatars', ['dossier/3.jpg']],
    ['r2', ['dossier/4.jpg']],
  ])
  assertEquals(marques, [[['p1', 'p4'], 2, 0]])
  assertEquals(bilan, { pieces: 2, autres: 2, echecs: 0, lots: 1 })
})

Deno.test('effacement : un seau en panne laisse ses fiches dues, les autres passent', async () => {
  const marques: [string[], number, number][] = []
  const bilan = await effacer({
    lire: () => Promise.resolve([objet(1, true), objet(2, false, 'avatars')]),
    retirer: (seau, cles) => seau === 'kyc' ? Promise.reject(new Error('panne')) : Promise.resolve(cles),
    marquer: (p, a, e) => {
      marques.push([p, a, e])
      return Promise.resolve(p.length)
    },
  })
  assertEquals(marques, [[[], 1, 1]])
  assertEquals(bilan, { pieces: 0, autres: 1, echecs: 1, lots: 1 })
})

Deno.test('effacement : un fichier deja absent se note, la base tranche ; une fiche refusee compte en echec', async () => {
  const bilan = await effacer({
    lire: () => Promise.resolve([objet(1, true), objet(2, true)]),
    retirer: () => Promise.resolve([]),
    marquer: () => Promise.resolve(1),
  })
  assertEquals(bilan, { pieces: 1, autres: 0, echecs: 1, lots: 1 })
})

Deno.test('effacement : la boucle s\'arrete sans progres, et jamais au-dela de la borne', async () => {
  const plein = Array.from({ length: LOT_EFFACEMENT }, (_, i) => objet(i, true))
  let lus = 0
  const sansProgres = await effacer({
    lire: () => {
      lus++
      return Promise.resolve(plein)
    },
    retirer: () => Promise.reject(new Error('panne')),
    marquer: () => Promise.resolve(0),
  })
  assertEquals(lus, 1)
  assertEquals(sansProgres.echecs, LOT_EFFACEMENT)
  const borne = await effacer({
    lire: () => Promise.resolve(plein),
    retirer: (_, cles) => Promise.resolve(cles),
    marquer: (p) => Promise.resolve(p.length),
  })
  assertEquals(borne.lots, LOTS_EFFACEMENT_MAX)
})

Deno.test('effacement : un seau ou une cle non reconnus arretent tout avant le premier retrait', async () => {
  for (const mauvais of [{ ...objet(1, true), seau: 'supports' }, { ...objet(1, true), cle: 'sans-dossier' }, { ...objet(1, true), cle: 'efface/1' }]) {
    await assertRejects(() =>
      effacer({
        lire: () => Promise.resolve([objet(2, true), mauvais]),
        retirer: () => Promise.reject(new Error('retrait interdit')),
        marquer: () => Promise.resolve(0),
      }), Error, 'objet non reconnu')
  }
  await assertRejects(() => Promise.resolve().then(() => lireObjetsDus({ erreur: 'x' })), Error, 'lot illisible')
})
