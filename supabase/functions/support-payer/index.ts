// CANAL-SUPPORTS (directeur, 23/12/2026) : ouvre le paiement d'un support ou
// d'un pack de la Bibliotheque, chez le SECOND compte Stripe.
//
// Meme formulaire et memes regles que `recharge-payer` (une seule forme, dans
// la page de l'application ; un nouveau depart ferme l'ancienne session avant
// d'en ouvrir une), mais ses propres cles et sa propre commande : aucun argent
// de cours ne passe par ici, aucun argent de support ne passe par la-bas.
//
// 1. Avec le jeton de l'appelant, `support_commander` cree (ou rend, pour la
//    meme cle) la commande : le titulaire du foyer seul, au prix de la base.
// 2. La session s'ouvre chez Stripe, puis `support_attacher_session` (cle de
//    service) la note sur la commande.
// 3. Rien ne s'ouvre sur la parole du navigateur : le webhook signe
//    (`stripe-webhook?canal=supports`) ouvre le support a la famille.
//
// - `verifier: <commande>` relit la session chez Stripe : un webhook en retard
//   ne laisse pas une famille payee devant une porte fermee.

import { clientAuthentifie, clientService, enTetesCors, json, refus } from '../_shared/clients.ts'
import { canalSupports } from '../_shared/canal_supports.ts'
import { clientStripe, creerSession, fermerAncienneSession, parametresSession, retourAutorise } from '../_shared/stripe.ts'
import { identiteVerifiee } from '../recharge-payer/index.ts'

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
const SESSION = /^cs_(test|live)_[A-Za-z0-9]+$/
const DUREE_PAGE_S = 30 * 60
const MARQUE_COMMANDE = 'COMMANDE_ID'

/// Les parametres de `support_evenement_stripe` pour une session relue chez
/// Stripe et PAYEE, ou `null`. L'identifiant est stable par session : deux
/// verifications n'ont qu'un effet.
export function parametresRattrapageSupport(
  commandeId: string,
  session: {
    id: string
    status: string | null
    payment_status?: string | null
    amount_total?: number | null
    currency?: string | null
    payment_intent?: string | { id: string } | null
    livemode: boolean
  },
): Record<string, unknown> | null {
  if (session.status !== 'complete' || session.payment_status !== 'paid') return null
  const pi = session.payment_intent
  return {
    p_evenement: `rattrapage-${session.id}`,
    p_type: 'checkout.session.completed',
    p_environnement: session.livemode ? 'live' : 'test',
    p_commande: commandeId,
    p_session: session.id,
    p_paiement: typeof pi === 'string' ? pi : pi?.id ?? null,
    p_statut: 'paid',
    p_montant: typeof session.amount_total === 'number' ? session.amount_total : null,
    p_devise: typeof session.currency === 'string' ? session.currency : null,
  }
}

export async function gerer(requete: Request): Promise<Response> {
  if (requete.method === 'OPTIONS') return new Response('ok', { headers: enTetesCors })
  if (requete.method !== 'POST') return refus('methode non autorisee', 405)

  const canal = canalSupports()
  if (typeof canal === 'string') {
    // Jamais de repli sur le compte des cours.
    if (canal !== 'absent') console.error('canal des supports refuse', { cause: canal })
    return refus('paiement indisponible', 503)
  }
  const utilisateur = clientAuthentifie(requete)
  if (!utilisateur) return refus('authentification requise', 401)

  let corps: Record<string, unknown>
  try {
    const valeur: unknown = await requete.json()
    if (!valeur || typeof valeur !== 'object' || Array.isArray(valeur)) return refus('corps invalide')
    corps = valeur as Record<string, unknown>
  } catch {
    return refus('corps illisible')
  }
  if (corps.chauffer === true) return json({ chaud: true })

  const qui = await identiteVerifiee(utilisateur.auth, requete.headers.get('Authorization'))
  if (!qui) return refus('authentification requise', 401)
  const stripe = clientStripe(canal.secret)

  if (corps.verifier !== undefined) {
    const commandeId = typeof corps.verifier === 'string' ? corps.verifier : ''
    if (!UUID.test(commandeId)) return refus('commande invalide')
    const { data: c, error } = await clientService()
      .rpc('support_commande_service', { p_commande: commandeId, p_acheteur: qui.id })
    if (error) return refus('paiement indisponible', 502)
    if (!c) return refus('commande introuvable', 404)
    if (['attente', 'perimee'].includes(String(c.etat)) && SESSION.test(String(c.session ?? ''))) {
      try {
        const p = parametresRattrapageSupport(commandeId, await stripe.checkout.sessions.retrieve(String(c.session)))
        if (p) {
          const { data: issue, error: credit } = await clientService().rpc('support_evenement_stripe', p)
          if (credit) throw new Error(credit.message)
          console.log('rattrapage support', { commandeId, issue })
        }
      } catch (e) {
        console.error('session de support illisible', { commandeId, erreur: (e as Error).message })
        return refus('paiement indisponible', 502)
      }
      const { data: relue } = await clientService()
        .rpc('support_commande_service', { p_commande: commandeId, p_acheteur: qui.id })
      if (relue) return json({ ...relue, session: undefined })
    }
    return json({ ...c, session: undefined })
  }

  const offre = typeof corps.offre === 'string' ? corps.offre : ''
  const cle = typeof corps.cle === 'string' ? corps.cle : ''
  const retourBase = typeof corps.retour === 'string' ? corps.retour : ''
  if (!UUID.test(offre) || !UUID.test(cle)) return refus('offre ou cle invalide')
  if (!retourBase.includes(MARQUE_COMMANDE) || !retourAutorise(retourBase, Deno.env.get('APP_ORIGINES'))) {
    return refus('adresse de retour refusee')
  }

  const { data, error } = await utilisateur.rpc('support_commander', {
    p_offre: offre,
    p_cle: cle,
    p_acces_immediat: corps.accesImmediat === true,
  })
  if (error || !data || typeof data !== 'object') {
    const statut = error?.code === '42501' ? 403 : error?.code === 'P0002' ? 404 : error?.code === '23505' ? 409 : 400
    return refus(statut === 409 ? 'deja achete' : 'achat refuse', statut)
  }
  const c = data as Record<string, unknown>
  const commandeId = String(c.commandeId)
  if (!['preparation', 'attente', 'perimee'].includes(String(c.etat))) {
    return json({ commandeId, etat: c.etat })
  }

  let ancienne: string | null = null
  if (typeof c.session === 'string' && SESSION.test(c.session)) {
    try {
      const depart = await fermerAncienneSession(stripe.checkout.sessions, c.session)
      if (depart !== 'remplacer') {
        return json({ commandeId, etat: c.etat, payee: depart === 'payee' })
      }
    } catch (e) {
      console.error('ancienne session de support non fermee', { commandeId, erreur: (e as Error).message })
      return refus('ancienne session non fermee', 409)
    }
    ancienne = c.session
  }

  let session
  try {
    session = await creerSession(
      stripe,
      parametresSession({
        commandeId,
        reference: String(c.reference),
        devise: String(c.devise),
        lignes: [{ prenom: '', mineur: Number(c.prixMineur) }],
        retour: retourBase.replace(MARQUE_COMMANDE, commandeId),
        libelle: () => String(c.titre),
        expireA: Math.floor(Date.now() / 1000) + DUREE_PAGE_S,
      }),
      ancienne === null ? `support-${commandeId}-v1` : `support-${commandeId}-apres-${ancienne}`,
    )
  } catch (e) {
    console.error('session de support refusee', { commandeId, erreur: (e as Error).message })
    return refus('paiement indisponible', 502)
  }
  const { error: attache } = await clientService().rpc('support_attacher_session', {
    p_commande: commandeId,
    p_acheteur: qui.id,
    p_ancienne: ancienne,
    p_session: session.id,
    p_environnement: session.environnement,
  })
  if (attache) {
    console.error('session de support non attachee', { commandeId, erreur: attache.message })
    return refus('paiement indisponible', 502)
  }
  return json({
    commandeId,
    secretClient: session.secretClient,
    clePublique: canal.publique,
    ...(qui.email ? { email: qui.email } : {}),
  })
}

if (import.meta.main) Deno.serve(gerer)
