// CANAL-SUPPORTS : les deux argents ne se melangent jamais, et rien ne s'ouvre
// sur la parole du navigateur.

import { assertEquals } from 'jsr:@std/assert@1'
import { canalSupports, compteDeCle, memeCompte } from '../_shared/canal_supports.ts'
import { parametresSupport } from '../stripe-webhook/index.ts'
import { gerer, parametresRattrapageSupport } from './index.ts'

const COURS = 'sk_live_51AAAAAAAAAAAAsuite1'
const COURS_PK = 'pk_live_51AAAAAAAAAAAAsuite2'
const SUPPORTS = 'sk_live_51BBBBBBBBBBBBsuite3'
const SUPPORTS_PK = 'pk_live_51BBBBBBBBBBBBsuite4'
const lire = (e: Record<string, string>) => (nom: string): string | undefined => e[nom]
const cours = { STRIPE_SECRET_KEY: COURS, STRIPE_PUBLISHABLE_KEY: COURS_PK }

Deno.test('canal : sans cles, on ne vend pas ; jamais de repli sur le compte des cours', () => {
  assertEquals(canalSupports(lire(cours)), 'absent')
  assertEquals(canalSupports(lire({ ...cours, STRIPE_SUPPORTS_SECRET_KEY: SUPPORTS })), 'absent')
})

Deno.test('canal : les cles du compte des cours sont refusees, meme recopiees autrement', () => {
  assertEquals(compteDeCle(COURS), 'AAAAAAAAAAAA')
  assertEquals(memeCompte('cle-inconnue', 'cle-inconnue'), true)
  assertEquals(
    canalSupports(lire({ ...cours, STRIPE_SUPPORTS_SECRET_KEY: COURS, STRIPE_SUPPORTS_PUBLISHABLE_KEY: COURS_PK })),
    'melange',
  )
  assertEquals(
    canalSupports(lire({
      ...cours,
      STRIPE_SUPPORTS_SECRET_KEY: 'rk_live_51AAAAAAAAAAAAautre',
      STRIPE_SUPPORTS_PUBLISHABLE_KEY: SUPPORTS_PK,
    })),
    'melange',
  )
})

Deno.test('canal : deux comptes ou deux modes differents sont refuses ; le bon couple passe', () => {
  assertEquals(
    canalSupports(lire({
      ...cours,
      STRIPE_SUPPORTS_SECRET_KEY: SUPPORTS,
      STRIPE_SUPPORTS_PUBLISHABLE_KEY: 'pk_live_51CCCCCCCCCCCCautre',
    })),
    'incoherent',
  )
  assertEquals(
    canalSupports(lire({
      ...cours,
      STRIPE_SUPPORTS_SECRET_KEY: SUPPORTS,
      STRIPE_SUPPORTS_PUBLISHABLE_KEY: 'pk_test_51BBBBBBBBBBBBsuite4',
    })),
    'incoherent',
  )
  assertEquals(
    canalSupports(lire({ ...cours, STRIPE_SUPPORTS_SECRET_KEY: SUPPORTS, STRIPE_SUPPORTS_PUBLISHABLE_KEY: SUPPORTS_PK })),
    { secret: SUPPORTS, publique: SUPPORTS_PK },
  )
})

Deno.test('achat : sans second compte, la fonction dit indisponible et n appelle personne', async () => {
  for (const n of ['STRIPE_SUPPORTS_SECRET_KEY', 'STRIPE_SUPPORTS_PUBLISHABLE_KEY']) Deno.env.delete(n)
  const avant = globalThis.fetch
  let appels = 0
  globalThis.fetch = () => {
    appels++
    return Promise.reject(new Error('aucun appel attendu'))
  }
  try {
    const r = await gerer(new Request('http://x.test', { method: 'POST', body: '{}' }))
    assertEquals(r.status, 503)
    assertEquals(appels, 0)
  } finally {
    globalThis.fetch = avant
  }
})

Deno.test('rattrapage : seule une session payee ouvre, avec un identifiant stable', () => {
  const s = {
    id: 'cs_live_1',
    status: 'complete',
    payment_status: 'paid',
    amount_total: 900,
    currency: 'usd',
    payment_intent: { id: 'pi_1' },
    livemode: true,
  }
  assertEquals(parametresRattrapageSupport('c1', { ...s, payment_status: 'unpaid' }), null)
  assertEquals(parametresRattrapageSupport('c1', { ...s, status: 'open' }), null)
  assertEquals(parametresRattrapageSupport('c1', s), {
    p_evenement: 'rattrapage-cs_live_1',
    p_type: 'checkout.session.completed',
    p_environnement: 'live',
    p_commande: 'c1',
    p_session: 'cs_live_1',
    p_paiement: 'pi_1',
    p_statut: 'paid',
    p_montant: 900,
    p_devise: 'usd',
  })
})

Deno.test('webhook : les memes neuf parametres pour un paiement, un remboursement, une contestation', () => {
  const evt = (type: string, object: Record<string, unknown>) => ({ id: 'evt_1', type, livemode: true, data: { object } })
  const cles = [
    'p_commande', 'p_devise', 'p_environnement', 'p_evenement', 'p_montant', 'p_paiement', 'p_session', 'p_statut', 'p_type',
  ]
  const paye = parametresSupport(evt('checkout.session.completed', {
    id: 'cs_live_1', metadata: { commande: 'c1' }, payment_intent: 'pi_1', payment_status: 'paid', amount_total: 900, currency: 'usd',
  }))
  const rendu = parametresSupport(evt('charge.refunded', { payment_intent: 'pi_1', amount_refunded: 900, currency: 'usd' }))
  const conteste = parametresSupport(evt('charge.dispute.created', {
    id: 'dp_1', payment_intent: 'pi_1', amount: 900, currency: 'usd', status: 'needs_response',
  }))
  for (const p of [paye, rendu, conteste]) assertEquals(Object.keys(p!).sort(), cles)
  assertEquals([paye!.p_statut, rendu!.p_montant, conteste!.p_statut], ['paid', 900, 'needs_response'])
  assertEquals(parametresSupport(evt('invoice.paid', { id: 'in_1' })), null)
})
