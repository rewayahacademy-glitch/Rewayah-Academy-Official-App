// L'endpoint des webhooks Stripe (FI-BR-06). Seule source d'un credit de
// recharge : le retour du navigateur ne prouve rien (guide Finance V4 §1.6,
// dossier maitre §13.4).
//
// `verify_jwt` est a **false** : Stripe ne porte pas de jeton Supabase. Son
// authentification est la signature `Stripe-Signature`, verifiee par le SDK
// officiel (`constructEventAsync`) avec STRIPE_WEBHOOK_SECRET ; une signature absente, fausse ou trop ancienne est
// refusee (400) et rien n'est ecrit.
//
// L'idempotence est portee par la base (`paiement_webhooks`, cle prestataire
// + environnement + identifiant d'evenement), pas par une condition ici : un
// evenement rejoue repond 200 sans effet. Le montant, la devise, la session
// et l'environnement sont reverifies par `recharge_evenement_stripe`.

import { canalSupports } from '../_shared/canal_supports.ts'
import { clientService } from '../_shared/clients.ts'
import { clientStripe, type Stripe, verifierEvenement } from '../_shared/stripe.ts'

/// Les evenements qui changent une commande ; les autres sont notes, sans effet.
export const TYPES_SUIVIS = new Set([
  'checkout.session.completed',
  'checkout.session.async_payment_succeeded',
  'checkout.session.async_payment_failed',
  'checkout.session.expired',
])

/// Les parametres de `recharge_evenement_stripe` lus dans un evenement.
export function parametres(evenement: Stripe.Event | Record<string, unknown>): Record<string, unknown> | null {
  const e = evenement as Record<string, unknown>
  const type = String(e.type ?? '')
  const objet = (e.data as { object?: Record<string, unknown> } | undefined)?.object
  if (!TYPES_SUIVIS.has(type) || !objet) return null
  const metadata = (objet.metadata as Record<string, unknown> | undefined) ?? {}
  const commande = typeof metadata.commande === 'string' ? metadata.commande : objet.client_reference_id
  if (typeof commande !== 'string' || typeof objet.id !== 'string') return null
  return {
    p_evenement: String(e.id),
    p_type: type,
    p_environnement: e.livemode === true ? 'live' : 'test',
    p_commande: commande,
    p_session: objet.id,
    p_paiement: typeof objet.payment_intent === 'string' ? objet.payment_intent : null,
    p_statut_paiement: typeof objet.payment_status === 'string' ? objet.payment_status : null,
    p_montant: typeof objet.amount_total === 'number' ? objet.amount_total : null,
    p_devise: typeof objet.currency === 'string' ? objet.currency : null,
  }
}

/// FN-115b : les remboursements et contestations (directeur, 01/11/2026). Le
/// directeur les ajoute aux evenements de son webhook Stripe.
export const TYPES_REMBOURSEMENT = new Set([
  'charge.refunded',
  'charge.dispute.created',
  'charge.dispute.closed',
])

/// Les parametres de `remboursement_evenement_stripe` lus dans un evenement :
/// - `charge.refunded` (objet charge) : le CUMUL rembourse (`amount_refunded`) ;
/// - `charge.dispute.*` (objet dispute) : montant conteste, identifiant,
///   statut, et frais du prestataire (somme des `fee` des transactions de la
///   contestation), lus seulement a la cloture.
/// Le paiement est le `payment_intent`, que la commande garde depuis le credit.
export function parametresRemboursement(
  evenement: Stripe.Event | Record<string, unknown>,
): Record<string, unknown> | null {
  const e = evenement as Record<string, unknown>
  const type = String(e.type ?? '')
  const objet = (e.data as { object?: Record<string, unknown> } | undefined)?.object
  if (!TYPES_REMBOURSEMENT.has(type) || !objet) return null
  const pi = objet.payment_intent
  const paiement = typeof pi === 'string' ? pi : (pi as { id?: unknown } | null)?.id
  if (typeof paiement !== 'string') return null
  const base = {
    p_evenement: String(e.id),
    p_type: type,
    p_environnement: e.livemode === true ? 'live' : 'test',
    p_paiement: paiement,
    p_devise: typeof objet.currency === 'string' ? objet.currency : null,
  }
  if (type === 'charge.refunded') {
    return {
      ...base,
      p_montant: typeof objet.amount_refunded === 'number' ? objet.amount_refunded : null,
    }
  }
  const transactions = Array.isArray(objet.balance_transactions) ? objet.balance_transactions : []
  const frais = transactions.reduce(
    (somme: number, t: unknown) => somme + (typeof (t as { fee?: unknown }).fee === 'number' ? (t as { fee: number }).fee : 0),
    0,
  )
  return {
    ...base,
    p_montant: typeof objet.amount === 'number' ? objet.amount : null,
    p_litige: typeof objet.id === 'string' ? objet.id : null,
    p_statut: typeof objet.status === 'string' ? objet.status : null,
    p_frais: type === 'charge.dispute.closed' ? frais : null,
  }
}

/// H1-TER (18/12/2026) : un remboursement refuse par Stripe apres son envoi
/// (la banque de la famille le rejette, ou il est annule). L'objet de ces
/// evenements est le remboursement lui-meme : `refund.failed`, et
/// `refund.updated` ou `charge.refund.updated` (ancien nom) quand son statut
/// passe a `failed` ou `canceled`. Le directeur les ajoute aux evenements de
/// son webhook Stripe. La base remet la somme sur le solde de l'eleve et
/// previent la direction (`remboursement_echec_stripe`).
export const TYPES_ECHEC_REMBOURSEMENT = new Set([
  'refund.failed',
  'refund.updated',
  'charge.refund.updated',
])

/// Les parametres de `remboursement_echec_stripe` lus dans un evenement ; nul
/// pour un remboursement qui n'a pas echoue (en attente, abouti).
export function parametresEchecRemboursement(
  evenement: Stripe.Event | Record<string, unknown>,
): Record<string, unknown> | null {
  const e = evenement as Record<string, unknown>
  const type = String(e.type ?? '')
  const objet = (e.data as { object?: Record<string, unknown> } | undefined)?.object
  if (!TYPES_ECHEC_REMBOURSEMENT.has(type) || !objet) return null
  if (objet.object !== undefined && objet.object !== 'refund') return null
  const statut = objet.status
  if (statut !== 'failed' && statut !== 'canceled') return null
  if (typeof objet.id !== 'string') return null
  const pi = objet.payment_intent
  const paiement = typeof pi === 'string' ? pi : (pi as { id?: unknown } | null)?.id
  if (typeof paiement !== 'string') return null
  return {
    p_evenement: String(e.id),
    p_type: type,
    p_environnement: e.livemode === true ? 'live' : 'test',
    p_remboursement: objet.id,
    p_paiement: paiement,
    p_montant: typeof objet.amount === 'number' ? objet.amount : null,
    p_devise: typeof objet.currency === 'string' ? objet.currency : null,
    p_statut: statut,
    p_cause: typeof objet.failure_reason === 'string' ? objet.failure_reason : null,
  }
}

/// FN-115c : les identifiants des remboursements d'une charge, le plus
/// recent d'abord, quand l'evenement les porte (`refunds.data`). Sinon, le
/// webhook les demande a Stripe.
export function remboursementsDeLaCharge(evenement: Stripe.Event | Record<string, unknown>): string[] {
  const objet = ((evenement as Record<string, unknown>).data as { object?: Record<string, unknown> } | undefined)
    ?.object
  const liste = (objet?.refunds as { data?: unknown } | undefined)?.data
  if (!Array.isArray(liste)) return []
  return liste
    .map((r) => r as { id?: unknown; created?: unknown })
    .filter((r) => typeof r.id === 'string')
    .sort((a, b) => Number(b.created ?? 0) - Number(a.created ?? 0))
    .map((r) => r.id as string)
}

/// FN-115c : le profil vise par un remboursement decide dans l'application,
/// retrouve par l'identifiant du remboursement Stripe (`remboursements_demandes`),
/// jamais par une metadonnee modifiable chez le prestataire. Nul : un
/// remboursement fait hors de l'application, rendu au prorata (FN-115b).
async function profilVise(
  stripe: Stripe,
  evenement: Stripe.Event,
  paiement: string,
): Promise<{ profil: string; remboursement: string } | null> {
  let ids = remboursementsDeLaCharge(evenement)
  if (ids.length === 0) {
    try {
      const liste = await stripe.refunds.list({ payment_intent: paiement, limit: 10 })
      ids = liste.data.sort((a, b) => b.created - a.created).map((r) => r.id)
    } catch (e) {
      console.error('remboursements illisibles', { paiement, erreur: (e as Error).message })
      return null
    }
  }
  for (const id of ids) {
    const { data } = await clientService().rpc('remboursement_profil_stripe', { p_remboursement: id })
    if (typeof data === 'string' && data) return { profil: data, remboursement: id }
  }
  return null
}

/// CANAL-SUPPORTS (23/12/2026) : les parametres de `support_evenement_stripe`,
/// pour un evenement du second compte (paiement, remboursement, contestation).
/// Nul : un evenement sans effet sur un support.
export function parametresSupport(evenement: Stripe.Event | Record<string, unknown>): Record<string, unknown> | null {
  const p = parametres(evenement)
  if (p) {
    const { p_statut_paiement: statut, ...reste } = p
    return { ...reste, p_statut: statut }
  }
  const r = parametresRemboursement(evenement)
  if (!r) return null
  return {
    p_evenement: r.p_evenement,
    p_type: r.p_type,
    p_environnement: r.p_environnement,
    p_commande: null,
    p_session: null,
    p_paiement: r.p_paiement,
    p_statut: r.p_statut ?? null,
    p_montant: r.p_montant,
    p_devise: r.p_devise,
  }
}

/// Le webhook du second compte (`?canal=supports`) : sa propre signature, sa
/// propre base de commandes. Un evenement signe par l'autre compte est refuse.
async function gererSupports(requete: Request): Promise<Response> {
  const canal = canalSupports()
  const secret = Deno.env.get('STRIPE_SUPPORTS_WEBHOOK_SECRET')
  if (typeof canal === 'string' || !secret) return new Response('webhook non configure', { status: 503 })
  let evenement: Stripe.Event
  try {
    evenement = await verifierEvenement(
      clientStripe(canal.secret), await requete.text(), requete.headers.get('Stripe-Signature'), secret,
    )
  } catch (e) {
    console.error('webhook des supports refuse', { erreur: (e as Error).message })
    return new Response('signature invalide', { status: 400 })
  }
  const p = parametresSupport(evenement)
  if (!p) {
    if (parametresEchecRemboursement(evenement)) {
      console.error('remboursement de support refuse par la banque', { evenement: evenement.id })
    }
    return new Response('ignore', { status: 200 })
  }
  const { data, error } = await clientService().rpc('support_evenement_stripe', p)
  if (error) {
    console.error('evenement de support non traite', { evenement: p.p_evenement, erreur: error.message })
    return new Response('reessayer', { status: 500 })
  }
  console.log('evenement de support', { evenement: p.p_evenement, type: p.p_type, issue: data })
  return new Response('ok', { status: 200 })
}

if (import.meta.main) {
  Deno.serve(async (requete: Request) => {
    if (requete.method !== 'POST') return new Response('methode non autorisee', { status: 405 })
    if (new URL(requete.url).searchParams.get('canal') === 'supports') return await gererSupports(requete)
    const secret = Deno.env.get('STRIPE_WEBHOOK_SECRET')
    const cle = Deno.env.get('STRIPE_SECRET_KEY')
    if (!secret || !cle) return new Response('webhook non configure', { status: 503 })

    const corps = await requete.text()
    let evenement: Stripe.Event
    try {
      evenement = await verifierEvenement(clientStripe(cle), corps, requete.headers.get('Stripe-Signature'), secret)
    } catch (e) {
      console.error('webhook stripe refuse', { erreur: (e as Error).message })
      return new Response('signature invalide', { status: 400 })
    }

    const p = parametres(evenement)
    const r = p ? null : parametresRemboursement(evenement)
    const x = p || r ? null : parametresEchecRemboursement(evenement)
    if (!p && !r && !x) return new Response('ignore', { status: 200 })
    const fonction = p ? 'recharge_evenement_stripe' : r ? 'remboursement_evenement_stripe' : 'remboursement_echec_stripe'
    const parametresAppel = (p ?? r ?? x) as Record<string, unknown>
    let vise: { profil: string; remboursement: string } | null = null
    if (r && r.p_type === 'charge.refunded') {
      vise = await profilVise(clientStripe(cle), evenement, String(r.p_paiement))
      if (vise) parametresAppel.p_profil = vise.profil
    }

    const { data, error } = await clientService().rpc(fonction, parametresAppel)
    if (error) {
      // Une panne de la base : Stripe renverra l'evenement, et la base n'a
      // rien garde de cette tentative (transaction annulee).
      console.error('evenement stripe non traite', { evenement: parametresAppel.p_evenement, erreur: error.message })
      return new Response('reessayer', { status: 500 })
    }
    if (vise && (data === 'rembourse' || data === 'rembourse_plafonne' || data === 'deja_rembourse')) {
      await clientService().rpc('remboursement_solder_stripe', { p_remboursement: vise.remboursement })
    }
    console.log('evenement stripe', { evenement: parametresAppel.p_evenement, type: parametresAppel.p_type, issue: data })
    return new Response('ok', { status: 200 })
  })
}
