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
import { clientStripe, type ListeRemboursements, type Stripe, tousLesRemboursements, verifierEvenement } from '../_shared/stripe.ts'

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

/// S2a (24/12/2026) : ce qu'on lit d'un remboursement de Stripe.
export interface RemboursementLu {
  id: string
  montant: number | null
  statut: string | null
  demande: string | null
  cree: number
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

/// Les remboursements d'une liste Stripe, le plus recent d'abord ; celui dont
/// la somme est exactement l'ecart annonce par l'evenement passe en premier.
export function lireRemboursements(liste: unknown, ecart: number | null = null): RemboursementLu[] {
  if (!Array.isArray(liste)) return []
  const exact = (r: RemboursementLu) => (ecart !== null && r.montant === ecart ? 0 : 1)
  return liste
    .map((r) => r as Record<string, unknown>)
    .filter((r) => typeof r.id === 'string')
    .map((r) => {
      const demande = (r.metadata as Record<string, unknown> | null | undefined)?.demande
      return {
        id: r.id as string,
        montant: typeof r.amount === 'number' ? r.amount : null,
        statut: typeof r.status === 'string' ? r.status : null,
        demande: typeof demande === 'string' && UUID.test(demande) ? demande : null,
        cree: Number(r.created ?? 0),
      }
    })
    .sort((a, b) => exact(a) - exact(b) || b.cree - a.cree)
}

/// Ce que l'evenement ajoute au cumul rembourse ; nul quand il ne le dit pas.
export function ecartAnnonce(evenement: Stripe.Event | Record<string, unknown>): number | null {
  const data = (evenement as Record<string, unknown>).data as
    | { object?: { amount_refunded?: unknown }; previous_attributes?: { amount_refunded?: unknown } }
    | undefined
  const apres = data?.object?.amount_refunded
  const avant = data?.previous_attributes?.amount_refunded
  return typeof apres === 'number' && typeof avant === 'number' ? apres - avant : null
}

/// Le cumul rembourse, sans les remboursements refuses ou annules. La base
/// retire deja ces derniers : le cumul de Stripe n'est corrige que s'il y en a,
/// et seulement avec une liste entiere.
export function cumulSansEchecs(cumul: unknown, lus: RemboursementLu[], complete: boolean): unknown {
  const refuse = (r: RemboursementLu) => r.statut === 'failed' || r.statut === 'canceled'
  if (!complete || !lus.some(refuse) || lus.some((r) => r.montant === null)) return cumul
  return lus.filter((r) => !refuse(r)).reduce((somme, r) => somme + (r.montant ?? 0), 0)
}

/// Un appel a la base : `client.rpc` en production, une doublure dans les essais.
export type AppelBase = (
  fonction: string,
  parametres: Record<string, unknown>,
) => PromiseLike<{ data: unknown; error: { code?: string; message?: string } | null }>

/// La base ne connait pas la fonction (elle date d'avant ce lot) : ce n'est
/// pas une panne.
const fonctionAbsente = (e: { code?: string }) => e.code === 'PGRST202'

/// FN-115c : le profil vise par un remboursement decide dans l'application,
/// retrouve par l'identifiant du remboursement Stripe. S2a : si Stripe repond
/// avant que l'application ait note cet identifiant, la demande nommee par la
/// metadonnee n'est crue que si la base la connait, pour ce paiement et ce
/// montant (`remboursement_reconnaitre_stripe`). Nul : un remboursement fait
/// hors de l'application, rendu au prorata (FN-115b).
///
/// Une panne n'est pas une reponse « aucune demande » : si Stripe ou la base ne
/// repond pas, l'erreur remonte, rien n'est ecrit, et Stripe renvoie l'avis.
export async function lireRemboursementDeLaCharge(
  stripe: { refunds: { list: (p: { payment_intent: string; limit: number }) => PromiseLike<{ data: unknown; has_more?: boolean }> } },
  base: AppelBase,
  evenement: Stripe.Event | Record<string, unknown>,
  r: Record<string, unknown>,
): Promise<{ vise: { profil: string; remboursement: string } | null; cumul: unknown }> {
  const paiement = String(r.p_paiement)
  const ecart = ecartAnnonce(evenement)
  const objet = (evenement as { data: { object: { refunds?: { data?: unknown; has_more?: unknown } } } }).data.object
  let lus = lireRemboursements(objet.refunds?.data, ecart)
  let complete = objet.refunds?.has_more !== true
  if (lus.length === 0) {
    const liste = await stripe.refunds.list({ payment_intent: paiement, limit: 100 })
    lus = lireRemboursements(liste.data, ecart)
    complete = liste.has_more !== true
    // L'avis dit qu'une somme est rendue : une liste vide est une lecture ratee.
    if (lus.length === 0) throw new Error('liste des remboursements vide')
  }
  const cumul = cumulSansEchecs(r.p_montant, lus, complete)
  const exacts = lus.filter((lu) => ecart !== null && lu.montant === ecart)
  for (const lu of exacts.length > 0 ? exacts : lus) {
    if (lu.statut === 'failed' || lu.statut === 'canceled') continue
    let reponse = await base('remboursement_reconnaitre_stripe', {
      p_remboursement: lu.id,
      p_demande: lu.demande,
      p_paiement: paiement,
      p_montant: lu.montant,
      p_environnement: r.p_environnement,
    })
    if (reponse.error && fonctionAbsente(reponse.error)) {
      reponse = await base('remboursement_profil_stripe', { p_remboursement: lu.id })
    }
    if (reponse.error) throw new Error(`base illisible : ${reponse.error.message ?? reponse.error.code ?? '?'}`)
    if (typeof reponse.data === 'string' && reponse.data) {
      return { vise: { profil: reponse.data, remboursement: lu.id }, cumul }
    }
  }
  return { vise: null, cumul }
}

/// S2c (25/12/2026) : l'avis d'un remboursement, avec tous les remboursements
/// de ce paiement. La base ecrit la part de chaque demande a son eleve, quel
/// que soit l'ordre des avis (`remboursement_charge_stripe`). Nul : la base
/// date d'avant ce lot, on suit l'ancien chemin.
export async function ecrireRemboursements(
  stripe: ListeRemboursements,
  base: AppelBase,
  r: Record<string, unknown>,
): Promise<string | null> {
  const paiement = String(r.p_paiement)
  const bruts = await tousLesRemboursements(stripe, paiement)
  const lus = lireRemboursements(bruts)
  const somme = lus.reduce((s, x) => s + (x.montant ?? 0), 0)
  // L'avis annonce une somme : une liste qui ne la contient pas est une lecture ratee.
  if (lus.length === 0 || lus.some((x) => x.montant === null) || somme < Number(r.p_montant ?? 0)) {
    throw new Error('liste des remboursements incomplete')
  }
  const causes = new Map(bruts.map((x) => [x.id, x.failure_reason]))
  const { data, error } = await base('remboursement_charge_stripe', {
    p_evenement: r.p_evenement,
    p_environnement: r.p_environnement,
    p_paiement: paiement,
    p_devise: r.p_devise,
    p_remboursements: lus.map((x) => ({
      id: x.id,
      montant: x.montant,
      statut: x.statut,
      demande: x.demande,
      cause: typeof causes.get(x.id) === 'string' ? causes.get(x.id) : null,
    })),
  })
  // 42501 : la fonction est fermee, apres un retour en arriere de ce lot.
  if (error && (fonctionAbsente(error) || error.code === '42501')) return null
  if (error) throw new Error(`base illisible : ${error.message ?? error.code ?? '?'}`)
  return String(data)
}

/// S2j (26/12/2026) : un refus peut arriver avant que l'application ait note
/// l'identifiant du remboursement (la reponse de Stripe s'est perdue). La
/// demande nommee par la metadonnee est alors reconnue d'abord, pour que le
/// refus s'ecrive sur elle. Une base d'avant ce lot (fonction absente ou
/// fermee) ne la connait pas : le refus suit son ancien chemin. Une panne
/// remonte, et Stripe renvoie l'avis.
export async function reconnaitreDemandeDuRefus(
  base: AppelBase,
  evenement: Stripe.Event | Record<string, unknown>,
  x: Record<string, unknown>,
): Promise<void> {
  const objet = (evenement as { data?: { object?: { metadata?: Record<string, unknown> | null } } }).data?.object
  const demande = objet?.metadata?.demande
  if (typeof demande !== 'string' || !UUID.test(demande) || x.p_montant === null) return
  const { error } = await base('remboursement_reconnaitre_stripe', {
    p_remboursement: x.p_remboursement,
    p_demande: demande,
    p_paiement: x.p_paiement,
    p_montant: x.p_montant,
    p_environnement: x.p_environnement,
  })
  if (error && !fonctionAbsente(error) && error.code !== '42501') {
    throw new Error(`base illisible : ${error.message ?? error.code ?? '?'}`)
  }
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
      try {
        const issue = await ecrireRemboursements(clientStripe(cle), (fn, args) => clientService().rpc(fn, args), r)
        if (issue !== null) {
          console.log('evenement stripe', { evenement: r.p_evenement, type: r.p_type, issue })
          return new Response('ok', { status: 200 })
        }
        const lu = await lireRemboursementDeLaCharge(
          clientStripe(cle), (fn, args) => clientService().rpc(fn, args), evenement, r,
        )
        vise = lu.vise
        parametresAppel.p_montant = lu.cumul
      } catch (e) {
        // Rien n'est ecrit, pas meme l'avis : Stripe le renverra.
        console.error('remboursement illisible', { evenement: r.p_evenement, erreur: (e as Error).message })
        return new Response('reessayer', { status: 500 })
      }
      if (vise) parametresAppel.p_profil = vise.profil
    }

    if (x) {
      try {
        await reconnaitreDemandeDuRefus((fn, args) => clientService().rpc(fn, args), evenement, x)
      } catch (e) {
        console.error('remboursement illisible', { evenement: x.p_evenement, erreur: (e as Error).message })
        return new Response('reessayer', { status: 500 })
      }
    }

    const { data, error } = await clientService().rpc(fonction, parametresAppel)
    if (error) {
      // Une panne de la base : Stripe renverra l'evenement, et la base n'a
      // rien garde de cette tentative (transaction annulee).
      console.error('evenement stripe non traite', { evenement: parametresAppel.p_evenement, erreur: error.message })
      return new Response('reessayer', { status: 500 })
    }
    // « doublon » : l'avis revient parce que la ligne d'apres avait echoue.
    if (vise && (data === 'rembourse' || data === 'rembourse_plafonne' || data === 'deja_rembourse' || data === 'doublon')) {
      const solde = await clientService().rpc('remboursement_solder_stripe', { p_remboursement: vise.remboursement })
      if (solde.error) {
        // Non soldee, la demande resterait « envoyee » et bloquerait ce paiement : Stripe renvoie l'avis.
        console.error('remboursement non solde', { evenement: parametresAppel.p_evenement, erreur: solde.error.message })
        return new Response('reessayer', { status: 500 })
      }
    }
    console.log('evenement stripe', { evenement: parametresAppel.p_evenement, type: parametresAppel.p_type, issue: data })
    return new Response('ok', { status: 200 })
  })
}
