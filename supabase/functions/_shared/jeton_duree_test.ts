// FERMETURE-15, arbitrage du pilote du 04/12/2026 (ORCHESTRATION aed06218ff) :
// aucun jeton ne dure moins d'une seconde entiere. livekit-server-sdk 2.13.1
// remplace un ttl nul par six heures (`options?.ttl || defaultTTL`) : un ttl
// arrondi a 0 pres de la coupure recreait la salle apres deleteRoom.
//
// deno test --allow-env supabase/functions/_shared/jeton_duree_test.ts

import { assert, assertEquals, assertRejects } from 'jsr:@std/assert@1'
import { type AutorisationVideo, JetonSansDuree, signerJeton } from './livekit.ts'
import { refusSalleFermee } from './motif_salle.ts'

function autorisation(ttl: unknown): AutorisationVideo {
  return {
    ws_url: 'wss://exemple.test',
    room_name: 'salle-test',
    provider: 'cloud',
    identity: 'enseignant-test',
    role: 'teacher',
    ttl_seconds: ttl as number,
    capabilities: {
      can_publish: true,
      can_publish_video: true,
      can_publish_data: true,
      can_subscribe: true,
      hidden: false,
    },
  }
}

function charge(jwt: string): Record<string, unknown> {
  const morceau = jwt.split('.')[1].replace(/-/g, '+').replace(/_/g, '/')
  return JSON.parse(atob(morceau + '='.repeat((4 - (morceau.length % 4)) % 4)))
}

function trousseauDeTest() {
  Deno.env.set('LIVEKIT_CLOUD_API_KEY', 'cle_de_test')
  Deno.env.set('LIVEKIT_CLOUD_API_SECRET', 'secret_de_test_0123456789abcdef0123456789')
}

for (const [nom, ttl] of [
  ['ttl 0', 0],
  ['ttl 0.4', 0.4],
  ['ttl absent', undefined],
  ['ttl negatif', -3],
  ['ttl texte', '60'],
] as const) {
  Deno.test(`${nom} : aucun jeton signe, JetonSansDuree`, async () => {
    trousseauDeTest()
    const e = await assertRejects(() => signerJeton(autorisation(ttl)), JetonSansDuree)
    assertEquals(e.message, 'jeton sans duree')
  })
}

Deno.test('ttl 1 : un jeton d\'une seconde, jamais de six heures', async () => {
  trousseauDeTest()
  const avant = Math.floor(Date.now() / 1000)
  const c = charge(await signerJeton(autorisation(1)))
  const duree = (c.exp as number) - avant
  assert(duree >= 1 && duree <= 2, `exp a ${duree} s`)
})

// LiveKit Cloud refuse un jeton date d'avant le dernier changement de droits :
// un jeton neuf date de 1970 (`nbf: 0`) laissait l'eleve dehors dix minutes.
Deno.test('un jeton neuf porte l\'heure de sa signature (nbf)', async () => {
  trousseauDeTest()
  const avant = Math.floor(Date.now() / 1000)
  const c = charge(await signerJeton(autorisation(60)))
  const nbf = c.nbf as number
  assert(nbf >= avant && nbf <= avant + 2, `nbf a ${nbf}, signature a ${avant}`)
})

Deno.test('le refus d\'un jeton sans duree : motif terminee, fin prevue servie', () => {
  assertEquals(refusSalleFermee({ fin_prevue_a: '2026-12-03T18:00:00+00:00' }), {
    motif: 'terminee',
    fin_utc: '2026-12-03T18:00:00+00:00',
    ouverture_utc: null,
    grace_minutes: null,
  })
  assertEquals(refusSalleFermee({}).fin_utc, null)
  assertEquals(refusSalleFermee({ fin_prevue_a: 'n importe quoi' }).fin_utc, null)
})
