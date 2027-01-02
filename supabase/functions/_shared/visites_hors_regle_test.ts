// VISITE-REGLE-FEMMES (02/01/2027).
//
// deno test --allow-env --allow-net supabase/functions/_shared/visites_hors_regle_test.ts

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { ESSAIS, faireSortirVisites } from './visites_hors_regle.ts'
import { suivreLaDecision } from './seance_salle.ts'

const HOMME = '0a1b2c3d-0000-4000-8000-0000000000d1'
const ligne = (identity: string) => ({
  visite_id: `s:${identity}`,
  provider: 'self_hosted',
  ws_url: 'wss://salle.invalid',
  room_name: 'salle-1',
  identity,
})

function banc(lire: () => Promise<unknown>, sortir: (identite: string) => Promise<boolean>) {
  const essais: string[] = []
  const consignes: string[] = []
  let attentes = 0
  return {
    essais,
    consignes,
    attentes: () => attentes,
    passer: () =>
      faireSortirVisites({
        lire,
        sortir: (s) => {
          essais.push(s.identity)
          return sortir(s.identity)
        },
        consigner: (m) => consignes.push(m),
        attendre: () => {
          attentes++
          return Promise.resolve()
        },
      }),
  }
}

Deno.test('le visiteur que la regle n\'autorise plus sort, lui seul', async () => {
  const b = banc(() => Promise.resolve([ligne(HOMME)]), () => Promise.resolve(true))
  assertEquals(await b.passer(), { sortis: 1, absents: 0, echecs: 0 })
  assertEquals(b.essais, [HOMME])
  assertEquals(b.consignes, [])
})

Deno.test('un cours ordinaire : personne a faire sortir, rien n\'est appele', async () => {
  const b = banc(() => Promise.resolve([]), () => Promise.reject(new Error('jamais')))
  assertEquals(await b.passer(), { sortis: 0, absents: 0, echecs: 0 })
  assertEquals([b.essais, b.consignes, b.attentes()], [[], [], 0])
})

Deno.test('deja parti : ni essai de plus, ni echec', async () => {
  const b = banc(() => Promise.resolve([ligne(HOMME)]), () => Promise.resolve(false))
  assertEquals(await b.passer(), { sortis: 0, absents: 1, echecs: 0 })
  assertEquals(b.essais.length, 1)
})

Deno.test('un premier echec est reessaye', async () => {
  let n = 0
  const b = banc(
    () => Promise.resolve([ligne(HOMME)]),
    () => ++n === 1 ? Promise.reject(new Error('delai depasse')) : Promise.resolve(true),
  )
  assertEquals(await b.passer(), { sortis: 1, absents: 0, echecs: 0 })
  assertEquals([b.essais.length, b.attentes(), b.consignes.length], [2, 1, 0])
})

Deno.test('un echec qui dure est consigne, et n\'empeche pas les autres de sortir', async () => {
  const b = banc(
    () => Promise.resolve([ligne(HOMME), ligne('autre')]),
    (i) => i === HOMME ? Promise.reject(new Error('panne')) : Promise.resolve(true),
  )
  assertEquals(await b.passer(), { sortis: 1, absents: 0, echecs: 1 })
  assertEquals(b.essais.filter((i) => i === HOMME).length, ESSAIS)
  assertEquals(b.consignes, ['visite hors regle : sortie impossible'])
})

Deno.test('la base ne repond pas, ou repond mal : consigne, jamais leve', async () => {
  const muette = banc(() => Promise.reject(new Error('panne')), () => Promise.resolve(true))
  assertEquals(await muette.passer(), { sortis: 0, absents: 0, echecs: 1 })
  assertEquals(muette.consignes, ['visites hors regle : lecture impossible'])
  const mal = banc(() => Promise.resolve([{ identity: HOMME }]), () => Promise.resolve(true))
  assertEquals(await mal.passer(), { sortis: 0, absents: 0, echecs: 1 })
  assertEquals(mal.consignes, ['visites hors regle : reponse illisible'])
})

// Le fil entier, avec un faux serveur LiveKit : ce que la base demande arrive au
// serveur video, et l'ancien enseignant sort toujours.
Deno.test('le cours change de main : le visiteur sort, puis l\'ancien enseignant', async () => {
  const appels: string[] = []
  const serveur = Deno.serve({ port: 0, hostname: '127.0.0.1', onListen: () => {} }, async (r) => {
    const methode = new URL(r.url).pathname.split('/').pop()!
    const corps = await r.json()
    appels.push(methode === 'RemoveParticipant' ? `${methode} ${corps.identity}` : methode)
    return Response.json(
      methode === 'ListParticipants'
        ? {
          participants: ['ancienne', 'nouvelle'].map((identity) => ({
            identity,
            state: 'ACTIVE',
            metadata: JSON.stringify({ role: 'teacher' }),
          })),
        }
        : {},
    )
  })
  const avant = ['LIVEKIT_SELFHOST_API_KEY', 'LIVEKIT_SELFHOST_API_SECRET'].map((n) => [n, Deno.env.get(n)] as const)
  for (const [n] of avant) Deno.env.set(n, 'cle-de-test-assez-longue-pour-signer')
  const ws_url = `ws://127.0.0.1:${serveur.addr.port}`
  const lus: string[] = []
  const service = {
    rpc: (nom: string) => {
      lus.push(nom)
      return Promise.resolve({
        data: nom === 'visites_hors_regle' ? [{ ...ligne(HOMME), ws_url }] : 'nouvelle',
        error: null,
      })
    },
  }
  try {
    const sortis = await suivreLaDecision(
      // deno-lint-ignore no-explicit-any
      service as any,
      '0a1b2c3d-0000-4000-8000-000000000051',
      { provider: 'self_hosted', ws_url, room_name: 'salle-1' },
    )
    assertEquals(sortis, ['ancienne'])
    assertEquals(lus, ['visites_hors_regle', 'enseignant_du_cours'])
    assertEquals(appels, [`RemoveParticipant ${HOMME}`, 'ListParticipants', 'RemoveParticipant ancienne'])
    assert(!appels.includes('RemoveParticipant nouvelle'))
  } finally {
    for (const [n, v] of avant) v === undefined ? Deno.env.delete(n) : Deno.env.set(n, v)
    await serveur.shutdown()
  }
})
