// FI-BR-06 : l'emploi du SDK officiel de Stripe. Les signatures de test sont
// fabriquees par la bibliotheque de Stripe elle-meme
// (`generateTestHeaderStringAsync`), jamais a la main.

import { assertEquals, assertRejects } from 'jsr:@std/assert@1'
import {
  clientStripe,
  formulaireIntegrePossible,
  MARQUE_INTEGRE,
  parametresSession,
  retourAutorise,
  sessionIntegree,
  Stripe,
  verifierEvenement,
  adresseBanc,
  fermerAncienneSession,
  nomLigne,
  sessionIntegreeParams,
  type SessionsCheckout,
  parametresRemboursementDirection,
  refusCertain,
  tousLesRemboursements,
} from './stripe.ts'
import {
  cumulSansEchecs,
  ecartAnnonce,
  ecrireRemboursements,
  lireRemboursementDeLaCharge,
  lireRemboursements,
  parametres,
  parametresEchecRemboursement,
  parametresRemboursement,
  reconnaitreDemandeDuRefus,
} from '../stripe-webhook/index.ts'

const SECRET = 'whsec_test_rewayah'
const stripe = clientStripe('sk_test_rewayah')
const crypto = Stripe.createSubtleCryptoProvider()
const CORPS = JSON.stringify({
  id: 'evt_1',
  object: 'event',
  type: 'checkout.session.completed',
  livemode: false,
  data: {
    object: {
      id: 'cs_test_1',
      object: 'checkout.session',
      client_reference_id: '11111111-1111-4111-8111-111111111111',
      metadata: { commande: '11111111-1111-4111-8111-111111111111' },
      payment_intent: 'pi_1',
      payment_status: 'paid',
      amount_total: 15000,
      currency: 'usd',
    },
  },
})

function entete(corps: string, secret = SECRET, horodatage?: number): Promise<string> {
  return stripe.webhooks.generateTestHeaderStringAsync({ payload: corps, secret, timestamp: horodatage, cryptoProvider: crypto })
}

Deno.test('signature du SDK : l evenement est rendu', async () => {
  const e = await verifierEvenement(stripe, CORPS, await entete(CORPS), SECRET)
  assertEquals(e.id, 'evt_1')
})

Deno.test('signature fausse, absente, d un autre secret ou trop ancienne : refusee', async () => {
  await assertRejects(() => verifierEvenement(stripe, CORPS, null, SECRET))
  await assertRejects(async () => verifierEvenement(stripe, CORPS, await entete(CORPS, 'whsec_autre'), SECRET))
  await assertRejects(async () =>
    verifierEvenement(stripe, CORPS.replace('15000', '1'), await entete(CORPS), SECRET)
  )
  const ancien = Math.floor(Date.now() / 1000) - 3600
  await assertRejects(async () => verifierEvenement(stripe, CORPS, await entete(CORPS, SECRET, ancien), SECRET))
})

Deno.test('parametres : montant, devise, session, commande et environnement', () => {
  assertEquals(parametres(JSON.parse(CORPS)), {
    p_evenement: 'evt_1',
    p_type: 'checkout.session.completed',
    p_environnement: 'test',
    p_commande: '11111111-1111-4111-8111-111111111111',
    p_session: 'cs_test_1',
    p_paiement: 'pi_1',
    p_statut_paiement: 'paid',
    p_montant: 15000,
    p_devise: 'usd',
  })
  assertEquals(parametres({ id: 'evt_2', type: 'customer.created', data: { object: { id: 'cus_1' } } }), null)
})

Deno.test('session : une ligne par profil, montants en unites mineures', () => {
  const p = parametresSession({
    commandeId: 'c1',
    reference: 'RWY-ABCD1234',
    devise: 'USD',
    lignes: [{ prenom: 'Bilal', mineur: 5000 }, { prenom: 'Yasmine', mineur: 10000 }],
    retour: 'https://app.test/#/r?commande=c1',
    libelle: (l) => `Rewayah Academy · ${l.prenom}`,
    expireA: 1,
  })
  assertEquals(p.line_items?.length, 2)
  assertEquals(p.line_items?.[0].price_data?.unit_amount, 5000)
  assertEquals(p.line_items?.[1].price_data?.currency, 'usd')
  assertEquals(p.line_items?.[1].price_data?.product_data?.name, 'Rewayah Academy · Yasmine')
  assertEquals(p.metadata?.commande, 'c1')
  assertEquals(p.return_url, 'https://app.test/#/r?commande=c1')
})

Deno.test('retour : seulement vers une origine autorisee', () => {
  assertEquals(retourAutorise('https://app.test/#/x', 'https://app.test, https://autre.test'), true)
  assertEquals(retourAutorise('https://pirate.test/#/x', 'https://app.test'), false)
  assertEquals(retourAutorise('pas une adresse', 'https://app.test'), false)
  assertEquals(retourAutorise('https://app.test/', undefined), false)
})

Deno.test('formulaire integre possible : cle publiable du meme mode que la cle secrete', () => {
  assertEquals(formulaireIntegrePossible('sk_live_x', 'pk_live_y'), true)
  assertEquals(formulaireIntegrePossible('sk_test_x', 'pk_test_y'), true)
  assertEquals(formulaireIntegrePossible('rk_live_x', 'pk_live_y'), true)
  assertEquals(formulaireIntegrePossible('sk_live_x', 'pk_test_y'), false)
  assertEquals(formulaireIntegrePossible('sk_test_x', 'pk_live_y'), false)
  assertEquals(formulaireIntegrePossible('sk_live_x', undefined), false)
  assertEquals(formulaireIntegrePossible('sk_live_x', ''), false)
  assertEquals(formulaireIntegrePossible('sk_live_x', 'sk_live_x'), false)
})

Deno.test('reprise integree : seul un identifiant de session marque se relit', () => {
  assertEquals(sessionIntegree(`${MARQUE_INTEGRE}cs_live_a1B2`), 'cs_live_a1B2')
  assertEquals(sessionIntegree(`${MARQUE_INTEGRE}cs_test_a1B2`), 'cs_test_a1B2')
  assertEquals(sessionIntegree('https://checkout.stripe.com/c/pay/cs_live_a1B2'), null)
  assertEquals(sessionIntegree(`${MARQUE_INTEGRE}cs_live_a1B2/../x`), null)
  assertEquals(sessionIntegree(`${MARQUE_INTEGRE}`), null)
})

Deno.test('FN-115b : remboursement, le cumul rembourse et le paiement', () => {
  assertEquals(parametresRemboursement({
    id: 'evt_r', type: 'charge.refunded', livemode: false,
    data: { object: { id: 'ch_1', payment_intent: 'pi_1', amount_refunded: 4000, currency: 'usd' } },
  }), {
    p_evenement: 'evt_r', p_type: 'charge.refunded', p_environnement: 'test', p_paiement: 'pi_1',
    p_devise: 'usd', p_montant: 4000,
  })
})

Deno.test('FN-115b : contestation ouverte puis perdue, frais lus a la cloture seulement', () => {
  const objet = {
    id: 'du_1', payment_intent: 'pi_2', amount: 5500, currency: 'usd', status: 'needs_response',
    balance_transactions: [{ fee: 1500 }, { fee: 0 }],
  }
  assertEquals(parametresRemboursement({ id: 'evt_d1', type: 'charge.dispute.created', livemode: true, data: { object: objet } }), {
    p_evenement: 'evt_d1', p_type: 'charge.dispute.created', p_environnement: 'live', p_paiement: 'pi_2',
    p_devise: 'usd', p_montant: 5500, p_litige: 'du_1', p_statut: 'needs_response', p_frais: null,
  })
  assertEquals(
    parametresRemboursement({
      id: 'evt_d2', type: 'charge.dispute.closed', livemode: true, data: { object: { ...objet, status: 'lost' } },
    })?.p_frais,
    1500,
  )
})

Deno.test('FN-115b : sans paiement ou d un autre type, rien ; le credit reste a son chemin', () => {
  assertEquals(parametresRemboursement({ id: 'e', type: 'charge.refunded', data: { object: { amount_refunded: 1 } } }), null)
  assertEquals(parametresRemboursement({ id: 'e', type: 'checkout.session.completed', data: { object: {} } }), null)
  assertEquals(parametres({ id: 'e', type: 'charge.refunded', data: { object: { id: 'ch_1' } } }), null)
})

// H1-TER (18/12/2026) : un remboursement refuse par Stripe apres son envoi.
Deno.test('H1-TER : refund.failed, le remboursement, son paiement, son montant et sa cause', () => {
  const objet = {
    id: 're_1', object: 'refund', payment_intent: 'pi_1', amount: 3000, currency: 'usd', status: 'failed',
    failure_reason: 'expired_or_canceled_card',
  }
  assertEquals(parametresEchecRemboursement({ id: 'evt_f', type: 'refund.failed', livemode: true, data: { object: objet } }), {
    p_evenement: 'evt_f', p_type: 'refund.failed', p_environnement: 'live', p_remboursement: 're_1', p_paiement: 'pi_1',
    p_montant: 3000, p_devise: 'usd', p_statut: 'failed', p_cause: 'expired_or_canceled_card',
  })
  // L'ancien nom de l'evenement, un paiement developpe, une annulation sans cause.
  assertEquals(
    parametresEchecRemboursement({
      id: 'evt_c', type: 'charge.refund.updated',
      data: { object: { ...objet, payment_intent: { id: 'pi_2' }, status: 'canceled', failure_reason: null } },
    }),
    {
      p_evenement: 'evt_c', p_type: 'charge.refund.updated', p_environnement: 'test', p_remboursement: 're_1',
      p_paiement: 'pi_2', p_montant: 3000, p_devise: 'usd', p_statut: 'canceled', p_cause: null,
    },
  )
})

Deno.test('H1-TER : un remboursement en attente ou abouti, ou un autre objet, rien', () => {
  const objet = { id: 're_1', object: 'refund', payment_intent: 'pi_1', amount: 3000, currency: 'usd' }
  for (const status of ['pending', 'requires_action', 'succeeded']) {
    assertEquals(parametresEchecRemboursement({ id: 'e', type: 'refund.updated', data: { object: { ...objet, status } } }), null)
  }
  assertEquals(
    parametresEchecRemboursement({ id: 'e', type: 'refund.updated', data: { object: { ...objet, payment_intent: null, status: 'failed' } } }),
    null,
  )
  assertEquals(
    parametresEchecRemboursement({ id: 'e', type: 'charge.refunded', data: { object: { ...objet, status: 'failed' } } }),
    null,
  )
  assertEquals(
    parametresEchecRemboursement({ id: 'e', type: 'refund.failed', data: { object: { ...objet, object: 'charge', status: 'failed' } } }),
    null,
  )
  // Les chemins existants ne lisent pas ces evenements.
  assertEquals(parametresRemboursement({ id: 'e', type: 'refund.failed', data: { object: { ...objet, status: 'failed' } } }), null)
  assertEquals(parametres({ id: 'e', type: 'refund.failed', data: { object: { ...objet, status: 'failed' } } }), null)
})

// FN-115c (pilote, 02/11/2026).
Deno.test('remboursement de la direction : payment_intent, montant, cle = la demande', () => {
  const { params, cle } = parametresRemboursementDirection({
    demandeId: 'd-1', paiement: 'pi_1', montant: 1000, profil: 'p-1',
  })
  assertEquals(params.payment_intent, 'pi_1')
  assertEquals(params.amount, 1000)
  assertEquals(params.metadata, { demande: 'd-1', profil: 'p-1' })
  assertEquals(cle, 'remboursement-d-1')
})

Deno.test('faux Stripe de banc : cle de test et adresse locale seulement', () => {
  assertEquals(adresseBanc('sk_test_x', 'http://127.0.0.1:12111'), { host: '127.0.0.1', port: 12111, protocol: 'http' })
  assertEquals(adresseBanc('sk_test_x', 'http://host.docker.internal:12111')?.host, 'host.docker.internal')
  assertEquals(adresseBanc('sk_live_x', 'http://127.0.0.1:12111'), null)
  assertEquals(adresseBanc('sk_test_x', 'https://api.exemple.org'), null)
  assertEquals(adresseBanc('sk_test_x', undefined), null)
  assertEquals(adresseBanc('sk_test_x', 'pas une adresse'), null)
})

Deno.test('charge.refunded : les remboursements portes, le plus recent d abord', () => {
  const liste = [{ id: 're_a', created: 1, amount: 100 }, { id: 're_b', created: 5, amount: 300 }]
  assertEquals(lireRemboursements(liste).map((r) => r.id), ['re_b', 're_a'])
  assertEquals(lireRemboursements(undefined), [])
  // S2a : la somme annoncee par l'evenement designe le bon remboursement.
  assertEquals(lireRemboursements(liste, 100).map((r) => r.id), ['re_a', 're_b'])
})

Deno.test('S2a : la demande nommee est lue si c est un identifiant, sinon ignoree', () => {
  const d = '11111111-1111-4111-8111-111111111111'
  assertEquals(lireRemboursements([{ id: 're_a', metadata: { demande: d } }])[0].demande, d)
  assertEquals(lireRemboursements([{ id: 're_a', metadata: { demande: 'autre' } }])[0].demande, null)
  assertEquals(lireRemboursements([{ id: 're_a', metadata: null }])[0].demande, null)
})

Deno.test('S2a : l ecart et le cumul, sans les remboursements refuses', () => {
  const evt = (o: unknown, p?: unknown) => ({ data: { object: o, previous_attributes: p } }) as Record<string, unknown>
  assertEquals(ecartAnnonce(evt({ amount_refunded: 500 }, { amount_refunded: 200 })), 300)
  assertEquals(ecartAnnonce(evt({ amount_refunded: 500 })), null)
  const lus = lireRemboursements([
    { id: 're_a', amount: 300, status: 'failed' }, { id: 're_b', amount: 400, status: 'succeeded' },
  ])
  assertEquals(cumulSansEchecs(700, lus, true), 400)
  assertEquals(cumulSansEchecs(700, lus, false), 700)
  assertEquals(cumulSansEchecs(400, lireRemboursements([{ id: 're_b', amount: 400, status: 'succeeded' }]), true), 400)
})

// S2a : une panne n'est pas une reponse « aucune demande ».
type Reponse = { data: unknown; error: { code?: string; message?: string } | null }
const lireCharge = async (
  repondre: (fn: string) => Reponse,
  liste: unknown[] | Error = [{ id: 're_1', amount: 300, status: 'succeeded' }],
  avant = 0,
) => {
  const appels: string[] = []
  const lu = await lireRemboursementDeLaCharge(
    { refunds: { list: () => (liste instanceof Error ? Promise.reject(liste) : Promise.resolve({ data: liste, has_more: false })) } },
    (fn) => {
      appels.push(fn)
      return Promise.resolve(repondre(fn))
    },
    { data: { object: { amount_refunded: avant + 300 }, previous_attributes: { amount_refunded: avant } } },
    { p_paiement: 'pi_1', p_montant: avant + 300, p_environnement: 'live' },
  )
  return { ...lu, appels }
}

Deno.test('S2a : base en panne, l erreur remonte, sans repli', async () => {
  const appels: string[] = []
  await assertRejects(() => lireCharge((fn) => {
    appels.push(fn)
    return { data: null, error: { code: '57014', message: 'delai depasse' } }
  }), Error, 'base illisible')
  assertEquals(appels, ['remboursement_reconnaitre_stripe'])
  await assertRejects(() => lireCharge((fn) =>
    fn === 'remboursement_reconnaitre_stripe'
      ? { data: null, error: { code: 'PGRST202' } }
      : { data: null, error: { message: 'coupure' } }), Error, 'base illisible')
})

Deno.test('S2a : Stripe en panne ou liste vide, l erreur remonte avant toute question a la base', async () => {
  const jamais = () => { throw new Error('la base ne doit pas etre appelee') }
  await assertRejects(() => lireCharge(jamais, new Error('stripe injoignable')), Error, 'stripe injoignable')
  await assertRejects(() => lireCharge(jamais, []), Error, 'vide')
})

Deno.test('S2a : fonction absente, la base d avant ce lot repond par l ancienne lecture', async () => {
  const lu = await lireCharge((fn) =>
    fn === 'remboursement_profil_stripe' ? { data: 'p-1', error: null } : { data: null, error: { code: 'PGRST202' } })
  assertEquals(lu.vise, { profil: 'p-1', remboursement: 're_1' })
  assertEquals(lu.appels, ['remboursement_reconnaitre_stripe', 'remboursement_profil_stripe'])
})

Deno.test('S2a : aucune demande, fait dans le tableau de bord : aucun eleve vise, le cumul inchange', async () => {
  const lu = await lireCharge(() => ({ data: null, error: null }))
  assertEquals(lu.vise, null)
  assertEquals(lu.cumul, 300)
  // Une autre demande encore en route sur le meme paiement n'est pas prise pour celle-ci.
  const demandes: string[] = []
  const deux = await lireRemboursementDeLaCharge(
    { refunds: { list: () => Promise.resolve({ data: [{ id: 're_2', amount: 500, created: 9 }, { id: 're_1', amount: 300, created: 1 }] }) } },
    (_fn, a) => {
      demandes.push(String(a.p_remboursement))
      return Promise.resolve({ data: a.p_remboursement === 're_2' ? 'p-2' : null, error: null })
    },
    { data: { object: { amount_refunded: 300 }, previous_attributes: { amount_refunded: 0 } } },
    { p_paiement: 'pi_1', p_montant: 300, p_environnement: 'live' },
  )
  assertEquals(deux.vise, null)
  assertEquals(demandes, ['re_1'])
})

// S2c : une reponse perdue n'est pas un refus.
Deno.test('S2c : un refus certain, ou un doute', () => {
  for (const c of [400, 401, 402, 403, 404]) assertEquals(refusCertain({ statusCode: c }), true)
  for (const c of [409, 429, 500, 502, 503]) assertEquals(refusCertain({ statusCode: c }), false)
  assertEquals(refusCertain(new Error('coupure')), false)
  assertEquals(refusCertain(null), false)
  assertEquals(refusCertain({ statusCode: 400, type: 'StripeIdempotencyError' }), false)
  assertEquals(refusCertain({ statusCode: 400, rawType: 'idempotency_error' }), false)
})

Deno.test('S2c : tous les remboursements, page apres page, jamais une liste partielle', async () => {
  const vus: unknown[] = []
  const lister = (pages: unknown[][], fin = false) => ({
    refunds: {
      list: (p: { starting_after?: string }) => {
        vus.push(p.starting_after)
        const data = pages.shift() ?? []
        return Promise.resolve({ data, has_more: pages.length > 0 || fin })
      },
    },
  })
  assertEquals((await tousLesRemboursements(lister([[{ id: 'a' }], [{ id: 'b' }]]), 'pi')).map((x) => x.id), ['a', 'b'])
  assertEquals(vus, [undefined, 'a'])
  await assertRejects(() => tousLesRemboursements(lister([[{ id: 'a' }]], true), 'pi'), Error, 'incomplete')
  await assertRejects(
    () => tousLesRemboursements({ refunds: { list: () => Promise.resolve({ data: null }) } }, 'pi'), Error, 'illisible')
})

Deno.test('S2c : l avis porte tous les remboursements ; une liste trop courte ne s ecrit pas', async () => {
  const d = '11111111-1111-4111-8111-111111111111'
  const stripe = { refunds: { list: () => Promise.resolve({ has_more: false, data: [
    { id: 're_1', amount: 300, status: 'succeeded', created: 1, metadata: { demande: d } },
    { id: 're_2', amount: 200, status: 'failed', created: 2, failure_reason: 'declined' },
  ] }) } }
  const r = { p_evenement: 'evt', p_environnement: 'live', p_paiement: 'pi', p_devise: 'usd', p_montant: 500 }
  const appels: unknown[] = []
  const base = (reponse: Reponse) => (fn: string, a: Record<string, unknown>) => {
    appels.push([fn, a.p_remboursements])
    return Promise.resolve(reponse)
  }
  assertEquals(await ecrireRemboursements(stripe, base({ data: 'rembourse', error: null }), r), 'rembourse')
  assertEquals(appels, [['remboursement_charge_stripe', [
    { id: 're_2', montant: 200, statut: 'failed', demande: null, cause: 'declined' },
    { id: 're_1', montant: 300, statut: 'succeeded', demande: d, cause: null },
  ]]])
  assertEquals(await ecrireRemboursements(stripe, base({ data: null, error: { code: 'PGRST202' } }), r), null)
  assertEquals(await ecrireRemboursements(stripe, base({ data: null, error: { code: '42501' } }), r), null)
  await assertRejects(() => ecrireRemboursements(stripe, base({ data: null, error: { message: 'x' } }), r), Error, 'illisible')
  await assertRejects(() => ecrireRemboursements(stripe, base({ data: 'x', error: null }), { ...r, p_montant: 501 }), Error, 'incomplete')
})

// PAY-UX (02/11/2026) : nom des lignes, fond du formulaire, nouveau depart.
Deno.test('S2j : un refus qui nomme sa demande la fait reconnaitre d abord', async () => {
  const demande = '22222222-2222-4222-8222-222222222222'
  const avis = (metadata: unknown, amount: number | null = 3000) => ({
    id: 'evt_f', type: 'refund.failed', livemode: true,
    data: { object: { id: 're_1', object: 'refund', payment_intent: 'pi_1', amount, currency: 'usd', status: 'failed', metadata } },
  })
  const appels: [string, Record<string, unknown>][] = []
  const jouer = (metadata: unknown, error: { code?: string; message?: string } | null = null, amount: number | null = 3000) => {
    const e = avis(metadata, amount)
    return reconnaitreDemandeDuRefus((fn, args) => {
      appels.push([fn, args])
      return Promise.resolve({ data: null, error })
    }, e, parametresEchecRemboursement(e)!)
  }
  await jouer({ demande })
  assertEquals(appels, [['remboursement_reconnaitre_stripe', {
    p_remboursement: 're_1', p_demande: demande, p_paiement: 'pi_1', p_montant: 3000, p_environnement: 'live',
  }]])
  // Fait dans le tableau de bord, numero abime, somme inconnue : aucune question a la base.
  for (const m of [null, undefined, {}, { demande: 'x' }, { demande: 4 }]) await jouer(m)
  await jouer({ demande }, null, null)
  assertEquals(appels.length, 1)
  // La base d'avant : fonction absente ou fermee, le refus suit son chemin.
  await jouer({ demande }, { code: 'PGRST202' })
  await jouer({ demande }, { code: '42501' })
  // Une panne remonte : Stripe renverra l'avis.
  await assertRejects(() => jouer({ demande }, { message: 'x' }), Error, 'illisible')
  // Les parametres du refus lui-meme ne changent pas : la base d'avant les comprend.
  assertEquals(Object.keys(parametresEchecRemboursement(avis({ demande }))!).length, 9)
})

Deno.test('PAY-UX : le nom d une ligne dit ce qu on paie, jamais un prenom', () => {
  assertEquals(nomLigne({ prenom: 'H', mineur: 5500, formule: 'mois', mois: '2026-11-01' }), 'Mensualité de novembre 2026')
  assertEquals(nomLigne({ prenom: 'H', mineur: 5500, formule: 'mois', mois: '2027-04-01' }), 'Mensualité d’avril 2027')
  assertEquals(nomLigne({ prenom: 'H', mineur: 5500, formule: 'mois', mois: '2026-10-01' }), 'Mensualité d’octobre 2026')
  assertEquals(nomLigne({ prenom: 'H', mineur: 5500, formule: 'mois', mois: '2026-11-01' }, 'ar'), 'رسوم شهر نوفمبر 2026')
  assertEquals(nomLigne({ prenom: 'H', mineur: 5500, formule: 'mois', mois: '2026-11-01' }, 'es'), 'Mensualidad de noviembre de 2026')
  assertEquals(nomLigne({ prenom: 'H', mineur: 5500, formule: 'mois', mois: '2026-11-01' }, 'pt'), 'Mensalidade de novembro de 2026')
  assertEquals(nomLigne({ prenom: 'H', mineur: 5500, formule: 'mois', mois: '2026-11-01' }, 'en'), 'Classes for November 2026')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'avance', nbMois: 2 }, 'pt'), '2 meses pagos antecipadamente')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'trimestriel' }), 'Trois mois payés d’avance')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'annuel' }), 'Une année payée d’avance')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'avance', nbMois: 2 }), '2 mois payés d’avance')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'trimestriel', nbMois: 5 }), '5 mois payés d’avance')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'avance', nbMois: 1 }), 'Un mois payé d’avance')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'annuel', nbMois: 12 }), 'Une année payée d’avance')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'libre' }), 'Paiement des cours')
  assertEquals(nomLigne({ prenom: '', mineur: 1500, formule: 'dette_famille' }), 'Frais dus par la famille')
  assertEquals(nomLigne({ prenom: '', mineur: 1500, formule: 'dette_famille' }, 'ar'), 'رسوم مستحقة على الأسرة')
  // Une base d'avant le lot (sans formule ni mois) : un nom sans prenom.
  assertEquals(nomLigne({ prenom: 'Yasmine', mineur: 1 }), 'Paiement des cours')
  assertEquals(nomLigne({ prenom: 'H', mineur: 1, formule: 'mois', mois: 'n importe' }), 'Mensualité')
})

function fauxSessions(statut: string, expireRefuse = false, paiement?: string) {
  const appels: string[] = []
  return {
    appels,
    sessions: {
      retrieve: (id: string) => { appels.push(`retrieve:${id}`); return Promise.resolve({ id, status: statut, payment_status: paiement }) },
      expire: (id: string) => {
        appels.push(`expire:${id}`)
        return expireRefuse ? Promise.reject(new Error('session deja payee')) : Promise.resolve({ id, status: 'expired' })
      },
    } as SessionsCheckout,
  }
}

Deno.test('PAY-UX : nouveau depart, la session ouverte est expiree puis remplacee', async () => {
  const f = fauxSessions('open')
  assertEquals(await fermerAncienneSession(f.sessions, 'cs_a'), 'remplacer')
  assertEquals(f.appels, ['retrieve:cs_a', 'expire:cs_a'])
})

Deno.test('PAY-UX : session payee, aucune expiration, aucune nouvelle session', async () => {
  const f = fauxSessions('complete')
  assertEquals(await fermerAncienneSession(f.sessions, 'cs_a'), 'payee')
  assertEquals(f.appels, ['retrieve:cs_a'])
})

Deno.test('PAY-UX : formulaire valide, banque sans reponse : rien n est cree, rien n est dit paye', async () => {
  const f = fauxSessions('complete', false, 'unpaid')
  assertEquals(await fermerAncienneSession(f.sessions, 'cs_a'), 'en_cours')
  assertEquals(f.appels, ['retrieve:cs_a'])
})

Deno.test('PAY-UX : session deja expiree, remplacee sans nouvel appel d expiration', async () => {
  const f = fauxSessions('expired')
  assertEquals(await fermerAncienneSession(f.sessions, 'cs_a'), 'remplacer')
  assertEquals(f.appels, ['retrieve:cs_a'])
})

Deno.test('PAY-UX : expiration refusee par Stripe, l erreur remonte (rien n est cree)', async () => {
  const f = fauxSessions('open', true)
  await assertRejects(() => fermerAncienneSession(f.sessions, 'cs_a'))
  assertEquals(f.appels, ['retrieve:cs_a', 'expire:cs_a'])
})


Deno.test('P3 : une seule forme, elements ; aucun reglage refuse par Stripe, aucune page hebergee', () => {
  const p = parametresSession({
    commandeId: 'c1',
    reference: 'RWY-ABCD1234',
    devise: 'USD',
    lignes: [{ prenom: 'Bilal', mineur: 5000, formule: 'mois', mois: '2026-11-01' }],
    retour: 'https://app.test/#/r?commande=c1',
    libelle: (l) => nomLigne(l),
    expireA: 1,
  })
  assertEquals(p.ui_mode, 'elements')
  assertEquals(p.return_url, 'https://app.test/#/r?commande=c1')
  // Refuse par Stripe en `elements`.
  assertEquals(p.branding_settings, undefined)
  assertEquals(p.redirect_on_completion, undefined)
  // Plus de page hebergee.
  assertEquals(p.success_url, undefined)
  assertEquals(p.cancel_url, undefined)
  // Le choix reste entier : aucune liste fermee de moyens, Link non cache.
  assertEquals(p.payment_method_types, undefined)
  assertEquals(p.wallet_options, undefined)
  assertEquals(p.metadata?.commande, 'c1')
  assertEquals(p.line_items?.[0].price_data?.unit_amount, 5000)
  assertEquals(p.line_items?.[0].price_data?.product_data?.name, 'Mensualité de novembre 2026')
  assertEquals(sessionIntegreeParams(p), true)
})

Deno.test('P2 : sans reglage, aucune taxe ; avec le reglage, Stripe Tax et des prix hors taxes', () => {
  const base = {
    commandeId: 'c1', reference: 'R', devise: 'USD', lignes: [{ prenom: 'H', mineur: 5500 }],
    retour: 'https://app.test/', libelle: (l: { prenom: string }) => l.prenom, expireA: 1,
  }
  const sans = parametresSession(base)
  assertEquals(sans.automatic_tax, undefined)
  assertEquals(sans.billing_address_collection, undefined)
  assertEquals(sans.line_items?.[0].price_data?.tax_behavior, undefined)
  const avec = parametresSession({ ...base, taxe: true })
  assertEquals(avec.automatic_tax, { enabled: true })
  assertEquals(avec.billing_address_collection, 'required')
  assertEquals(avec.line_items?.[0].price_data?.tax_behavior, 'exclusive')
  // Le prix reste celui du serveur : la taxe s'ajoute, elle ne le change pas.
  assertEquals(avec.line_items?.[0].price_data?.unit_amount, 5500)
})

Deno.test('PAIEMENT-CORRECTIF : la ligne de dette de famille n\'est jamais taxable, meme avec Stripe Tax', () => {
  const p = parametresSession({
    commandeId: 'c1', reference: 'R', devise: 'USD',
    lignes: [{ prenom: 'H', mineur: 5500, formule: 'mois' }, { prenom: '', mineur: 1500, formule: 'dette_famille' }],
    retour: 'https://app.test/', libelle: (l: { prenom: string }) => l.prenom || 'x', expireA: 1, taxe: true,
  })
  assertEquals(p.line_items?.[0].price_data?.product_data?.tax_code, undefined)
  assertEquals(p.line_items?.[1].price_data?.product_data?.tax_code, 'txcd_00000000')
  assertEquals(p.line_items?.[1].price_data?.unit_amount, 1500)
})
