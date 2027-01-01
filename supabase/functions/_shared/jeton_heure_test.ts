// Un jeton neuf porte l'heure ou il est signe (01/01/2027).
//
// Quand les droits d'une personne changent dans la salle, LiveKit refuse (401
// « invalid token: revoked ») ses jetons dont `nbf` precede ce changement de
// plus d'une minute. livekit-server-sdk ecrivait `nbf = 0` jusqu'a la 2.15.0 :
// meme un jeton neuf etait refuse. Cet essai echoue si `nbf` est absent, nul ou
// loin de maintenant, pour chaque genre de jeton que l'on signe.
//
// deno test --allow-env supabase/functions/_shared/jeton_heure_test.ts

import { assert, assertEquals } from 'jsr:@std/assert@1'
import { type AutorisationVideo, signerJeton } from './livekit.ts'

const regarde = {
  can_publish: false,
  can_publish_video: false,
  can_publish_data: false,
  can_subscribe: true,
  hidden: true,
}
const participe = {
  can_publish: true,
  can_publish_video: true,
  can_publish_data: true,
  can_subscribe: true,
  hidden: false,
}

function charge(jwt: string): Record<string, unknown> {
  const morceau = jwt.split('.')[1].replace(/-/g, '+').replace(/_/g, '/')
  return JSON.parse(atob(morceau + '='.repeat((4 - (morceau.length % 4)) % 4)))
}

const genres: [string, string, AutorisationVideo['capabilities'], boolean][] = [
  ['enseignant', 'teacher', participe, false],
  ['eleve', 'student', participe, false],
  ['eleve avant l\'enseignant', 'student', participe, true],
  ['eleve sans camera', 'student', { ...participe, can_publish_video: false }, false],
  ['parent qui regarde', 'guardian_observer', regarde, false],
  ['observateur invisible', 'masked_controller', regarde, false],
]

for (const fournisseur of ['cloud', 'self_hosted'] as const) {
  for (const [nom, role, capabilities, differe] of genres) {
    Deno.test(`${nom} (${fournisseur}) : nbf est l'heure de la signature`, async () => {
      const prefixe = fournisseur === 'cloud' ? 'LIVEKIT_CLOUD' : 'LIVEKIT_SELFHOST'
      Deno.env.set(`${prefixe}_API_KEY`, 'cle_de_test')
      Deno.env.set(`${prefixe}_API_SECRET`, 'secret_de_test_0123456789abcdef0123456789')
      const avant = Math.floor(Date.now() / 1000)
      const c = charge(
        await signerJeton({
          ws_url: 'wss://exemple.test',
          room_name: 'salle-test',
          provider: fournisseur,
          identity: 'personne-test',
          role,
          ttl_seconds: 600,
          capabilities,
        }, differe),
      )
      const apres = Math.floor(Date.now() / 1000)
      assertEquals(typeof c.nbf, 'number', `nbf absent : ${JSON.stringify(c)}`)
      const nbf = c.nbf as number
      assert(nbf >= avant && nbf <= apres, `nbf ${nbf}, signature entre ${avant} et ${apres}`)
      // La duree demandee reste celle du jeton.
      const duree = (c.exp as number) - nbf
      assert(duree >= 599 && duree <= 601, `duree ${duree} s`)
    })
  }
}
