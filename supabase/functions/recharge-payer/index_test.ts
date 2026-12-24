// GAINS (06/11/2026) : la chauffe ne cree rien ; l'appelant se lit dans un
// jeton dont la signature est verifiee (`auth.getClaims`), jamais decode seul.

import { assertEquals, assertRejects } from 'jsr:@std/assert@1'
import {
  autresPaiementsOuverts,
  fermerAutrePaiement,
  gerer,
  identiteVerifiee,
  noterSessionTerminee,
  parametresFermeture,
  parametresRattrapage,
  signalementLisible,
} from './index.ts'

type Reponse = { data: { claims: { sub?: unknown; email?: unknown } } | null; error: unknown }

function faux(reponse: Reponse) {
  const jetons: string[] = []
  return {
    jetons,
    auth: {
      getClaims(jeton: string): Promise<Reponse> {
        jetons.push(jeton)
        return Promise.resolve(reponse)
      },
    },
  }
}

Deno.test('identite : sans jeton Bearer, personne, et getClaims n est pas appele', async () => {
  const f = faux({ data: { claims: { sub: 'u1' } }, error: null })
  assertEquals(await identiteVerifiee(f.auth, null), null)
  assertEquals(await identiteVerifiee(f.auth, 'Basic abc'), null)
  assertEquals(await identiteVerifiee(f.auth, 'Bearer   '), null)
  assertEquals(f.jetons.length, 0)
})

Deno.test('identite : le jeton seul part a getClaims ; sub et adresse rendus', async () => {
  const f = faux({ data: { claims: { sub: 'u1', email: 'a@b.test' } }, error: null })
  assertEquals(await identiteVerifiee(f.auth, 'Bearer jwt.x.y'), { id: 'u1', email: 'a@b.test' })
  assertEquals(f.jetons, ['jwt.x.y'])
})

Deno.test('identite : signature refusee ou jeton expire, personne', async () => {
  const f = faux({ data: null, error: new Error('Invalid JWT signature') })
  assertEquals(await identiteVerifiee(f.auth, 'Bearer jwt.x.y'), null)
})

Deno.test('identite : sans sub, personne ; sans adresse, adresse nulle', async () => {
  assertEquals(await identiteVerifiee(faux({ data: { claims: {} }, error: null }).auth, 'Bearer j'), null)
  assertEquals(await identiteVerifiee(faux({ data: { claims: { sub: '' } }, error: null }).auth, 'Bearer j'), null)
  assertEquals(
    await identiteVerifiee(faux({ data: { claims: { sub: 'u1' } }, error: null }).auth, 'Bearer j'),
    { id: 'u1', email: null },
  )
})

Deno.test('chauffe : reponse immediate, aucun appel reseau (ni RPC, ni Stripe)', async () => {
  Deno.env.set('STRIPE_SECRET_KEY', 'sk_test_chauffe')
  Deno.env.set('SUPABASE_URL', 'http://127.0.0.1:1')
  Deno.env.set('SUPABASE_ANON_KEY', 'anon_chauffe')
  const fetchAvant = globalThis.fetch
  let appels = 0
  globalThis.fetch = () => {
    appels++
    return Promise.reject(new Error('aucun appel reseau attendu'))
  }
  try {
    const r = await gerer(new Request('http://local/recharge-payer', {
      method: 'POST',
      headers: { Authorization: 'Bearer jwt.x.y', 'Content-Type': 'application/json' },
      body: JSON.stringify({ chauffer: true }),
    }))
    assertEquals(r.status, 200)
    assertEquals(await r.json(), { chaud: true })
    assertEquals(appels, 0)
  } finally {
    globalThis.fetch = fetchAvant
  }
})

Deno.test('chauffe : sans jeton, refusee comme toute demande', async () => {
  Deno.env.set('STRIPE_SECRET_KEY', 'sk_test_chauffe')
  const r = await gerer(new Request('http://local/recharge-payer', {
    method: 'POST',
    body: JSON.stringify({ chauffer: true }),
  }))
  assertEquals(r.status, 401)
  await r.body?.cancel()
})

// H1 (17/12/2026). Deno n'etait pas installable dans l'environnement du lot : ces tests n'ont pas ete executes
// par leur auteur ; la CI les joue.
const C1 = '11111111-1111-4111-8111-111111111111'

Deno.test('H1 rattrapage : une session ouverte, expiree ou non payee ne credite rien', () => {
  const base = { id: 'cs_live_a', amount_total: 5500, currency: 'usd', payment_intent: 'pi_1', livemode: true }
  assertEquals(parametresRattrapage(C1, { ...base, status: 'open', payment_status: 'unpaid' }), null)
  assertEquals(parametresRattrapage(C1, { ...base, status: 'expired', payment_status: 'unpaid' }), null)
  assertEquals(parametresRattrapage(C1, { ...base, status: 'complete', payment_status: 'unpaid' }), null)
})

Deno.test('H1 rattrapage : une session payee rend les parametres du credit, identifiant stable par session', () => {
  const p = parametresRattrapage(C1, {
    id: 'cs_live_a', status: 'complete', payment_status: 'paid', amount_total: 5500, currency: 'usd',
    payment_intent: { id: 'pi_1' }, livemode: true,
  })!
  assertEquals(p.p_evenement, 'rattrapage-cs_live_a')
  assertEquals(p.p_type, 'checkout.session.completed')
  assertEquals(p.p_commande, C1)
  assertEquals(p.p_montant, 5500)
})

Deno.test('H1 signalement : etape et message obligatoires, bornes, caracteres de controle retires', () => {
  assertEquals(signalementLisible(null), null)
  assertEquals(signalementLisible({ etape: 'confirmation' }), null)
  const s = signalementLisible({ commandeId: C1, etape: 'confirmation', message: 'a\nb' + 'x'.repeat(900) })!
  assertEquals(s.commande, C1)
  assertEquals(s.message.length, 400)
  assertEquals(s.message.startsWith('a b'), true)
  assertEquals(signalementLisible({ commandeId: 'pas un uuid', etape: 'e', message: 'm' })!.commande, '')
})


Deno.test('S1a : une base d avant le lot ne nomme aucun autre paiement', () => {
  assertEquals(autresPaiementsOuverts(undefined), [])
  assertEquals(autresPaiementsOuverts(null), [])
  assertEquals(autresPaiementsOuverts([{ commandeId: 'c1', session: 'cs_live_a' }, { commandeId: 'c2' }, null]), [
    { commandeId: 'c1', session: 'cs_live_a' },
  ])
})

Deno.test('S1a : une session inconnue de Stripe compte comme fermee ; une panne remonte', async () => {
  const refuse = (code?: string) => ({
    retrieve: () => Promise.reject(Object.assign(new Error('refus'), code ? { code } : {})),
    expire: () => Promise.resolve(null),
  })
  assertEquals(await fermerAutrePaiement(refuse('resource_missing'), 'cs_test_a'), 'remplacer')
  await assertRejects(() => fermerAutrePaiement(refuse(), 'cs_live_a'))
})

Deno.test('S1a : un autre paiement deja paye n est pas ferme, un paiement ouvert l est', async () => {
  const expirees: string[] = []
  const sessions = (status: string, payment_status: string) => ({
    retrieve: () => Promise.resolve({ status, payment_status }),
    expire: (id: string) => {
      expirees.push(id)
      return Promise.resolve(null)
    },
  })
  assertEquals(await fermerAutrePaiement(sessions('complete', 'paid'), 'cs_live_a'), 'payee')
  assertEquals(await fermerAutrePaiement(sessions('complete', 'unpaid'), 'cs_live_b'), 'en_cours')
  assertEquals(expirees, [])
  assertEquals(await fermerAutrePaiement(sessions('open', 'unpaid'), 'cs_live_c'), 'remplacer')
  assertEquals(expirees, ['cs_live_c'])
})

Deno.test('S1a : la fermeture notee ne credite rien et porte le mode de la session', () => {
  const p = parametresFermeture({ commandeId: 'c1', session: 'cs_live_a' })
  assertEquals([p.p_type, p.p_environnement, p.p_montant, p.p_statut_paiement], [
    'checkout.session.expired',
    'live',
    null,
    null,
  ])
  assertEquals(parametresFermeture({ commandeId: 'c1', session: 'cs_test_a' }).p_environnement, 'test')
})

Deno.test('S1a : un autre paiement paye dont l avis s est perdu est credite, une seule porte', async () => {
  const notes: Record<string, unknown>[] = []
  const noter = (p: Record<string, unknown>) => {
    notes.push(p)
    return Promise.resolve({ data: 'credite', error: null })
  }
  const s = (payment_status: string, pi: string | { id: string; status: string }) => () =>
    Promise.resolve({
      id: 'cs_live_a', status: 'complete', payment_status, amount_total: 5500, currency: 'usd', payment_intent: pi, livemode: true,
    })
  assertEquals(await noterSessionTerminee(s('paid', { id: 'pi_1', status: 'succeeded' }), noter, C1), 'payee')
  assertEquals([notes[0].p_evenement, notes[0].p_type, notes[0].p_paiement, notes[0].p_montant], [
    'rattrapage-cs_live_a', 'checkout.session.completed', 'pi_1', 5500,
  ])
  // La banque n'a pas repondu : rien n'est note.
  assertEquals(await noterSessionTerminee(s('unpaid', { id: 'pi_1', status: 'processing' }), noter, C1), 'en_cours')
  assertEquals(await noterSessionTerminee(s('unpaid', 'pi_1'), noter, C1), 'en_cours')
  assertEquals(notes.length, 1)
  // Elle a refuse, et l'avis s'est perdu : note, sans aucun montant.
  assertEquals(await noterSessionTerminee(s('unpaid', { id: 'pi_1', status: 'requires_payment_method' }), noter, C1), 'refusee')
  assertEquals([notes[1].p_type, notes[1].p_montant], ['checkout.session.async_payment_failed', null])
  // Une panne de la base n'est jamais lue comme un paiement note.
  await assertRejects(() =>
    noterSessionTerminee(s('paid', 'pi_1'), () => Promise.resolve({ data: null, error: { message: 'panne' } }), C1)
  )
})
