// FN-115c (pilote, 02/11/2026) : le remboursement decide par la direction,
// envoye au prestataire. Decision du directeur du 01/11/2026 (point 7) :
// « Le serveur y propose le montant juste ; la direction confirme ;
// l'application rembourse par le prestataire. »
//
// 1. Avec le jeton de l'appelant, `remboursement_a_envoyer` relit la demande
//    deja confirmee (`remboursement_confirmer`, plafonnee au montant propose
//    par le serveur) : la direction seule y arrive. Aucun montant ne vient du
//    corps de la requete.
// 2. Le remboursement part chez Stripe, idempotent par la demande : deux
//    envois (double clic, reprise apres coupure) n'en font qu'un.
// 3. `remboursement_resultat_stripe` (cle de service) note l'identifiant du
//    remboursement, ou l'echec, qui libere le paiement pour une nouvelle
//    demande.
// 4. S2c (25/12/2026) : une reponse perdue n'est pas un refus. La demande reste
//    « confirmee », notee incertaine (`remboursement_envoi_incertain`), et le
//    renvoi garde la meme cle. Stripe ne garde une cle qu'au moins 24 heures :
//    tout renvoi relit donc d'abord les remboursements du paiement, et n'en
//    cree un que si celui de cette demande n'y est pas.
//
// Rien n'est rendu aux ecritures ici : seul le webhook signe
// (`charge.refunded`) le fait, en visant le profil retrouve par cet
// identifiant.

import { clientAuthentifie, clientService, enTetesCors, json, refus } from '../_shared/clients.ts'
import { clientStripe, parametresRemboursementDirection, refusCertain, tousLesRemboursements } from '../_shared/stripe.ts'

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

Deno.serve(async (requete: Request) => {
  if (requete.method === 'OPTIONS') return new Response('ok', { headers: enTetesCors })
  if (requete.method !== 'POST') return refus('methode non autorisee', 405)

  const cleSecrete = Deno.env.get('STRIPE_SECRET_KEY')
  if (!cleSecrete) return refus('remboursement indisponible', 503)

  const utilisateur = clientAuthentifie(requete)
  if (!utilisateur) return refus('authentification requise', 401)

  let demandeId = ''
  try {
    const valeur: unknown = await requete.json()
    if (valeur && typeof valeur === 'object' && !Array.isArray(valeur)) {
      const d = (valeur as Record<string, unknown>).demandeId
      demandeId = typeof d === 'string' ? d : ''
    }
  } catch {
    return refus('corps illisible')
  }
  if (!UUID.test(demandeId)) return refus('demande invalide')

  const { data, error } = await utilisateur.rpc('remboursement_a_envoyer', { p_demande: demandeId })
  if (error) return refus('remboursement refuse', error.code === '42501' ? 403 : 400)
  const ligne = (Array.isArray(data) ? data[0] : null) as Record<string, unknown> | null
  if (!ligne) return refus('demande inconnue', 404)
  const etat = String(ligne.etat)
  // Deja envoyee ou soldee : rien a refaire ; un echec se redemande.
  if (etat !== 'confirmee') return json({ demandeId, etat })
  const paiement = typeof ligne.paiement === 'string' ? ligne.paiement : ''
  const montant = Number(ligne.montant_mineur)
  if (!paiement || !Number.isInteger(montant) || montant <= 0) return refus('demande incomplete', 409)

  const { params, cle } = parametresRemboursementDirection({
    demandeId,
    paiement,
    montant,
    profil: String(ligne.profil),
  })
  // 504, jamais 502 : l'application publiee lit un 502 comme « rien n'est parti », ce qu'on ne sait pas ici.
  const aVerifier = { error: 'remboursement a verifier', demandeId, etat: 'incertain' }
  const service = clientService()
  const debut = await service.rpc('remboursement_envoi_commencer', { p_demande: demandeId })
  // PGRST202 : la base d'avant ce lot. On ne sait pas si un envoi a deja ete tente : on relit d'abord.
  if (debut.error && debut.error.code !== 'PGRST202') {
    console.error('envoi non commence', { demandeId, erreur: debut.error.message })
    return refus('remboursement indisponible', 503)
  }
  const depart = (debut.data ?? {}) as { etat?: unknown; premier?: unknown }
  if (!debut.error && depart.etat !== 'confirmee') return json({ demandeId, etat: String(depart.etat) })

  const stripe = clientStripe(cleSecrete)
  let remboursementId: string | null = null
  let erreur: string | null = null
  let certain = true
  let lecture = false
  try {
    let refuse = false
    if (depart.premier !== true) {
      const tous = await tousLesRemboursements(stripe, paiement).catch((e) => {
        lecture = true
        throw e
      })
      const siens = tous.filter(
        (r) => (r.metadata as Record<string, unknown> | null | undefined)?.demande === demandeId,
      )
      const parti = siens.find((r) => r.status !== 'failed' && r.status !== 'canceled')
      remboursementId = parti ? String(parti.id) : null
      refuse = !parti && siens.length > 0
    }
    if (refuse) {
      erreur = 'refuse par la banque'
    } else if (!remboursementId) {
      remboursementId = (await stripe.refunds.create(params, { idempotencyKey: cle })).id
    }
  } catch (e) {
    erreur = (e as Error).message
    // Une lecture ratee, avant l'envoi, ne dit rien de l'envoi precedent.
    certain = !lecture && refusCertain(e)
    console.error('remboursement stripe sans accord', { demandeId, certain, erreur })
  }

  if (erreur && !certain) {
    const { error: note } = await service.rpc('remboursement_envoi_incertain', { p_demande: demandeId, p_erreur: erreur })
    if (note) console.error('doute non note', { demandeId, erreur: note.message })
    return json(aVerifier, 504)
  }

  const { data: issue, error: note } = await service.rpc('remboursement_resultat_stripe', {
    p_demande: demandeId,
    p_remboursement: remboursementId,
    p_erreur: erreur,
  })
  if (note) {
    // Le remboursement est parti mais la base ne l'a pas note : le webhook le
    // reconnait par sa demande, et un nouvel envoi relit d'abord Stripe.
    console.error('remboursement non note', { demandeId, remboursementId, erreur: note.message })
    return json(aVerifier, 504)
  }
  if (!remboursementId) return refus('remboursement refuse par le prestataire', 502)
  return json({ demandeId, etat: String(issue) })
})
