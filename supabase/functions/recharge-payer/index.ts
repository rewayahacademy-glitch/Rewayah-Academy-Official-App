// Ouvre le paiement d'une recharge chez le prestataire (FI-BR-06, guide
// Finance V4 §1.6 : `WEB_STRIPE` actif au lancement).
//
// Depuis le 01/11/2026 (directeur : « le paiement doit se faire sur l'app,
// pas de sortir ailleurs »), le formulaire de Stripe se monte dans la page
// de l'application : la reponse porte le secret client et la cle publiable.
// PAIEMENT-UNIFIE P3 (23/11/2026) : une seule forme (`elements`) ; plus de page
// hebergee ni d'`embedded_page`. Sans cle publiable du meme mode
// (`STRIPE_PUBLISHABLE_KEY`), le paiement est indisponible (503), jamais
// une autre forme. Seule une commande deja ouverte en page hebergee avant
// ce lot rend encore son adresse (reprise, jamais deux paiements).
// P2 : le reglage `paiement.taxe_stripe_active` (eteint par defaut) allume
// Stripe Tax sur les sessions neuves.
//
// 1. Avec le jeton de l'appelant, `recharge_payer` cree (ou rend, pour la
//    meme cle) la commande : seul le titulaire du foyer y arrive, et le
//    montant de chaque part a ete arrete par le serveur.
// 2. Si la commande attend deja le prestataire, le meme paiement est rendu
//    (reprise apres une coupure : jamais deux paiements) : la page hebergee
//    telle quelle, ou le secret client de la meme session integree, relu
//    chez Stripe tant qu'elle est ouverte.
//    S1a (24/12/2026) : avant d'ouvrir, les autres paiements ouverts du foyer
//    sont fermes chez Stripe ; un foyer n'a qu'un formulaire payable.
// 3. Sinon, la session Checkout s'ouvre chez Stripe, idempotente par
//    l'identifiant de la commande, puis `recharge_attacher_session` (cle de
//    service) la note sur la commande, qui attend alors la confirmation.
//
// PAY-UX (constats du directeur du 02/11/2026) : chaque nouveau depart
// ouvre un formulaire NEUF. Une commande qui attend deja le prestataire avec
// une session integree : l'ancienne session est relue ; payee (`complete`),
// rien ne change et la page de resultat dit l'etat ; ouverte, elle est
// expiree chez Stripe AVANT qu'une nouvelle soit creee et notee sur la
// commande (`recharge_remplacer_session`) ; si l'expiration echoue, rien
// n'est cree et la reponse le dit (jamais deux sessions ouvertes). Le webhook
// ne credite que la session notee sur la commande, une seule fois.
// Le nom des lignes dit ce qu'on paie (`nomLigne`), jamais un prenom, et le
// formulaire prend le fond de la page de l'application (`fond`).
//
// Rien n'est credite ici sur la parole du navigateur : le webhook signe
// (`stripe-webhook`) credite, et le retour du navigateur ramene a la page de
// resultat, qui relit l'etat.
//
// H1 (harmonisation du 17/12/2026, « qui doit payer peut payer ») : trois
// demandes de plus, sur la MEME fonction et le MEME circuit (aucun second) :
// - `verifier: <commande>` : la page de resultat demande l'etat d'une commande
//   qui attend encore. La fonction relit la session CHEZ STRIPE avec la cle
//   secrete (jamais ce que dit le navigateur) ; payee, elle passe par la meme
//   porte que le webhook (`recharge_evenement_stripe`, idempotente, memes
//   controles de montant, de devise, de session et d'environnement). Un
//   webhook en retard ou perdu ne laisse donc plus une famille payee sans
//   acces ; le webhook qui arrive ensuite lit « deja credite ».
// - `reprendre: <commande>` : un formulaire neuf pour une commande en attente,
//   meme apres un rechargement de la page (la cle de la commande est relue en
//   base, plus dans la memoire du navigateur) : plus d'impasse de 30 minutes.
// - `signaler: {...}` : le formulaire dit au serveur qu'il n'a pas pu envoyer
//   un paiement (erreur de Stripe.js) ; la ligne va au journal de la fonction.

import { clientAuthentifie, clientService, enTetesCors, json, refus } from '../_shared/clients.ts'
import {
  clientStripe,
  creerSession,
  fermerAncienneSession,
  formulaireIntegrePossible,
  type LignePaiement,
  MARQUE_INTEGRE,
  langueLigne,
  nomLigne,
  parametresSession,
  retourAutorise,
  type SessionsCheckout,
  sessionIntegree,
} from '../_shared/stripe.ts'

/// GAINS (pilote et garde-cap, 06/11/2026) : l'appelant lu dans son jeton,
/// signature verifiee par `auth.getClaims` (supabase.com/docs/reference/
/// javascript/auth-getclaims : verification locale par le JWKS en cache avec
/// une cle asymetrique ; avec une cle symetrique HS256, `getClaims` appelle
/// lui-meme `getUser`, sans gain mais sans perte). Jamais un decodage sans
/// verification. Le compte reste controle par le serveur (`recharge_payer`
/// et ses gardes), comme avant.
export async function identiteVerifiee(
  auth: {
    getClaims(jeton: string): Promise<{
      data: { claims: { sub?: unknown; email?: unknown } } | null
      error: unknown
    }>
  },
  entete: string | null,
): Promise<{ id: string; email: string | null } | null> {
  if (!entete?.startsWith('Bearer ')) return null
  const jeton = entete.slice('Bearer '.length).trim()
  if (!jeton) return null
  const { data, error } = await auth.getClaims(jeton)
  if (error || !data) return null
  const { sub, email } = data.claims
  if (typeof sub !== 'string' || sub.length === 0) return null
  return { id: sub, email: typeof email === 'string' && email.length > 0 ? email : null }
}

/// P2 : Stripe Tax est-il allume ? Reglage `paiement.taxe_stripe_active`
/// (jsonb), faux par defaut ; une lecture impossible vaut faux (jamais une
/// taxe calculee sans que la direction l'ait voulu).
export async function taxeStripeActive(): Promise<boolean> {
  try {
    const { data } = await clientService().from('app_config').select('value')
      .eq('key', 'paiement.taxe_stripe_active').maybeSingle()
    return data?.value === true
  } catch {
    return false
  }
}

/// H1 : le signalement d'une erreur du formulaire, borne et sans retour a la
/// ligne (une ligne de journal, jamais une donnee de carte : Stripe.js ne les
/// donne pas a la page).
export function signalementLisible(corps: unknown): { commande: string; etape: string; message: string } | null {
  if (!corps || typeof corps !== 'object' || Array.isArray(corps)) return null
  const c = corps as Record<string, unknown>
  const propre = (v: unknown, max: number) =>
    typeof v === 'string' ? v.replace(/[\u0000-\u001f\u007f]+/g, ' ').trim().slice(0, max) : ''
  const commande = typeof c.commandeId === 'string' && UUID.test(c.commandeId) ? c.commandeId : ''
  const etape = propre(c.etape, 40)
  const message = propre(c.message, 400)
  if (!etape || !message) return null
  return { commande, etape, message }
}

/// H1 : les parametres de `recharge_evenement_stripe` pour une session relue
/// chez Stripe et PAYEE, ou `null` (ouverte, expiree, paiement en attente).
/// L'identifiant d'evenement est stable par session : deux verifications ne
/// creditent qu'une fois (cle de `paiement_webhooks`), et le webhook reel, qui
/// a son propre identifiant, lit ensuite « deja credite ».
export function parametresRattrapage(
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
    p_statut_paiement: 'paid',
    p_montant: typeof session.amount_total === 'number' ? session.amount_total : null,
    p_devise: typeof session.currency === 'string' ? session.currency : null,
  }
}

/// S1a : un autre paiement du meme foyer que Stripe peut encore encaisser.
export interface AutrePaiement {
  commandeId: string
  session: string
}

/// Les autres paiements nommes par `recharge_payer` ; une base d'avant le lot n'en nomme aucun.
export function autresPaiementsOuverts(v: unknown): AutrePaiement[] {
  if (!Array.isArray(v)) return []
  return v.filter((o): o is AutrePaiement =>
    !!o && typeof o === 'object' && typeof o.commandeId === 'string' && typeof o.session === 'string'
  )
}

/// Ferme un autre paiement du foyer. Une session que Stripe ne connait pas compte comme fermee.
export async function fermerAutrePaiement(
  sessions: SessionsCheckout,
  sessionId: string,
): Promise<'payee' | 'en_cours' | 'remplacer'> {
  try {
    return await fermerAncienneSession(sessions, sessionId)
  } catch (e) {
    if ((e as { code?: unknown }).code === 'resource_missing') return 'remplacer'
    throw e
  }
}

/// S1a : un paiement differe que la banque a refuse, lu chez Stripe quand son avis s'est perdu ; nul sinon.
export function parametresRefus(
  commandeId: string,
  session: {
    id: string
    status: string | null
    payment_status?: string | null
    payment_intent?: string | { id: string; status?: string | null } | null
    livemode: boolean
  },
): Record<string, unknown> | null {
  if (session.status !== 'complete' || session.payment_status !== 'unpaid') return null
  const pi = session.payment_intent
  if (!pi || typeof pi === 'string' || !['requires_payment_method', 'canceled'].includes(String(pi.status))) return null
  return {
    p_evenement: `refus-${session.id}`,
    p_type: 'checkout.session.async_payment_failed',
    p_environnement: session.livemode ? 'live' : 'test',
    p_commande: commandeId,
    p_session: session.id,
    p_paiement: pi.id,
    p_statut_paiement: 'unpaid',
    p_montant: null,
    p_devise: null,
  }
}

/// S1a : une session terminee chez Stripe et que la base croit encore ouverte. Payee, elle se credite par la meme porte
/// que l'avis de Stripe (jamais deux fois) ; refusee par la banque, elle libere le foyer. Une panne remonte.
export async function noterSessionTerminee(
  retrouver: () => Promise<Parameters<typeof parametresRattrapage>[1]>,
  noter: (p: Record<string, unknown>) => PromiseLike<{ data: unknown; error: { message: string } | null }>,
  commandeId: string,
): Promise<'payee' | 'en_cours' | 'refusee'> {
  const session = await retrouver()
  const paye = parametresRattrapage(commandeId, session)
  const p = paye ?? parametresRefus(commandeId, session)
  if (!p) return session.payment_status === 'unpaid' ? 'en_cours' : 'payee'
  const { data: issue, error } = await noter(p)
  if (error) throw new Error(error.message)
  console.log('rattrapage stripe', { commandeId, issue })
  return paye ? 'payee' : 'refusee'
}

/// La fermeture notee en base par la meme porte que l'avis de Stripe, avec un identifiant stable par session.
export function parametresFermeture(o: AutrePaiement): Record<string, unknown> {
  return {
    p_evenement: `fermeture-${o.session}`,
    p_type: 'checkout.session.expired',
    p_environnement: o.session.startsWith('cs_live_') ? 'live' : 'test',
    p_commande: o.commandeId,
    p_session: o.session,
    p_paiement: null,
    p_statut_paiement: null,
    p_montant: null,
    p_devise: null,
  }
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

/// La page de paiement expire au bout de 30 minutes (minimum de Stripe) : une
/// commande abandonnee se lit ensuite « perimee », jamais « en cours ».
const DUREE_PAGE_S = 30 * 60

/// La marque que l'adresse de retour porte a la place de la commande.
const MARQUE_COMMANDE = 'COMMANDE_ID'

/// Le traitement d'une requete ; exporte pour les tests (aucun serveur lance
/// a l'import, comme `stripe-webhook`).
export async function gerer(requete: Request): Promise<Response> {
  if (requete.method === 'OPTIONS') return new Response('ok', { headers: enTetesCors })
  if (requete.method !== 'POST') return refus('methode non autorisee', 405)

  const cleSecrete = Deno.env.get('STRIPE_SECRET_KEY')
  if (!cleSecrete) return refus('paiement indisponible', 503)
  const clePublique = Deno.env.get('STRIPE_PUBLISHABLE_KEY')
  const integre = formulaireIntegrePossible(cleSecrete, clePublique)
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
  // GAINS : un appel de chauffe a l'ouverture de la page de recharge. Il
  // reveille la fonction (le pre-vol et le demarrage a froid coutaient 2,6 s
  // le 06/11 a 13:28) et ne cree rien : ni commande, ni session Stripe.
  if (corps.chauffer === true) return json({ chaud: true })

  // H1 : le formulaire signale qu'il n'a pas pu envoyer un paiement.
  if (corps.signaler !== undefined) {
    const qui = await identiteVerifiee(utilisateur.auth, requete.headers.get('Authorization'))
    if (!qui) return refus('authentification requise', 401)
    const s = signalementLisible(corps.signaler)
    if (!s) return refus('signalement invalide')
    console.error('formulaire de paiement en erreur', { compte: qui.id, ...s })
    return json({ note: true })
  }

  // H1 : l'etat d'une commande en attente, relu chez Stripe.
  if (corps.verifier !== undefined) {
    const commandeId = typeof corps.verifier === 'string' ? corps.verifier : ''
    if (!UUID.test(commandeId)) return refus('commande invalide')
    const qui = await identiteVerifiee(utilisateur.auth, requete.headers.get('Authorization'))
    if (!qui) return refus('authentification requise', 401)
    const { data: ligne, error: lecture } = await clientService()
      .rpc('recharge_commande_service', { p_commande: commandeId, p_titulaire: qui.id })
    if (lecture) return refus('paiement indisponible', 502)
    if (!ligne) return refus('commande introuvable', 404)
    const sessionId = typeof ligne.session === 'string' ? ligne.session : ''
    if (!['awaiting_confirmation', 'stale'].includes(String(ligne.etat)) || !/^cs_(test|live)_[A-Za-z0-9]+$/.test(sessionId)) {
      return json({ commandeId, verifie: false })
    }
    try {
      const session = await clientStripe(cleSecrete).checkout.sessions.retrieve(sessionId)
      const p = parametresRattrapage(commandeId, session)
      if (!p) return json({ commandeId, verifie: true, session: session.status })
      const { data: issue, error: credit } = await clientService().rpc('recharge_evenement_stripe', p)
      if (credit) {
        console.error('rattrapage non traite', { commandeId, erreur: credit.message })
        return refus('paiement indisponible', 502)
      }
      console.log('rattrapage stripe', { commandeId, issue })
      return json({ commandeId, verifie: true, session: session.status, issue })
    } catch (e) {
      console.error('session stripe illisible', { commandeId, erreur: (e as Error).message })
      return refus('paiement indisponible', 502)
    }
  }

  let recapitulatif = typeof corps.recapitulatifId === 'string' ? corps.recapitulatifId : ''
  let cle = typeof corps.cle === 'string' ? corps.cle : ''
  // H1 : reprendre une commande en attente sans la memoire du navigateur ; le recapitulatif et la cle
  // sont ceux de la commande, relus en base pour son seul titulaire. La suite est le depart ordinaire.
  if (corps.reprendre !== undefined) {
    const commandeId = typeof corps.reprendre === 'string' ? corps.reprendre : ''
    if (!UUID.test(commandeId)) return refus('commande invalide')
    const qui = await identiteVerifiee(utilisateur.auth, requete.headers.get('Authorization'))
    if (!qui) return refus('authentification requise', 401)
    const { data: ligne, error: lecture } = await clientService()
      .rpc('recharge_commande_service', { p_commande: commandeId, p_titulaire: qui.id })
    if (lecture) return refus('paiement indisponible', 502)
    if (!ligne) return refus('commande introuvable', 404)
    recapitulatif = String(ligne.recapitulatifId)
    cle = String(ligne.cle)
  }
  const retourBase = typeof corps.retour === 'string' ? corps.retour : ''
  // PAY-UX : la langue des lignes de paiement.
  const langue = langueLigne(corps.langue)
  // P3 : une seule forme de formulaire ; sans cle publiable du meme mode, aucune commande n'est ouverte.
  if (!integre) return refus('paiement indisponible', 503)
  if (!UUID.test(recapitulatif) || !UUID.test(cle)) return refus('recapitulatif ou cle invalide')
  if (!retourBase.includes(MARQUE_COMMANDE) || !retourAutorise(retourBase, Deno.env.get('APP_ORIGINES'))) {
    return refus('adresse de retour refusee')
  }

  const { data, error } = await utilisateur.rpc('recharge_payer', {
    p_recapitulatif: recapitulatif,
    p_cle: cle,
  })
  if (error && error.code === '22023' && /le montant a chang/.test(error.message ?? '')) {
    // PAIEMENT-FAMILLE-PRIX : la dette ou les mois ont change depuis la verification ; rien n'est envoye a
    // Stripe. 422 : l'application dit « le montant a change, verifiez a nouveau ».
    return refus('le montant a changé, vérifiez à nouveau', 422)
  }
  if (error || !data || typeof data !== 'object') {
    const statut = error?.code === '42501' ? 403 : error?.code === 'P0002' ? 404 : 400
    return refus('recharge refusee', statut)
  }
  const commande = data as Record<string, unknown>
  const commandeId = String(commande.commandeId)
  const etat = String(commande.etat)

  const terminee = (id: string, session: string) =>
    noterSessionTerminee(
      () => clientStripe(cleSecrete).checkout.sessions.retrieve(session, { expand: ['payment_intent'] }),
      (p) => clientService().rpc('recharge_evenement_stripe', p),
      id,
    )

  // S1a (24/12/2026) : un foyer n'a qu'un paiement ouvert a la fois. Les autres se ferment chez Stripe d'abord ; si
  // l'un d'eux est deja paye, il est credite et on montre ce paiement-la ; refuse par la banque, il ne bloque plus.
  // Sur une base d'avant le lot, `ouvertes` est absent : rien ne change.
  if (etat === 'preparing' || etat === 'awaiting_confirmation') {
    for (const o of autresPaiementsOuverts(commande.ouvertes)) {
      try {
        const depart = await fermerAutrePaiement(clientStripe(cleSecrete).checkout.sessions, o.session)
        if (depart !== 'remplacer') {
          const fin = await terminee(o.commandeId, o.session)
          if (fin === 'refusee') continue
          return json({ commandeId: o.commandeId, url: null, payee: fin === 'payee' })
        }
      } catch (e) {
        console.error('autre paiement non ferme', { commandeId, autre: o.commandeId, erreur: (e as Error).message })
        return refus('ancienne session non fermee', 409)
      }
      const { error: cloture } = await clientService().rpc('recharge_evenement_stripe', parametresFermeture(o))
      if (cloture) {
        console.error('fermeture non notee', { commandeId, autre: o.commandeId, erreur: cloture.message })
        return refus('paiement indisponible', 502)
      }
    }
  }

  // La session a remplacer, pour un nouveau depart sur une commande deja en
  // attente du prestataire (formulaire integre seulement).
  let ancienne: string | null = null
  if (etat === 'awaiting_confirmation' && typeof commande.urlPaiement === 'string') {
    const sessionId = sessionIntegree(commande.urlPaiement)
    if (sessionId === null) {
      if (commande.urlPaiement.startsWith(MARQUE_INTEGRE)) return json({ commandeId, url: null })
      return json({ commandeId, url: commande.urlPaiement })
    }
    if (!integre || !clePublique) return json({ commandeId, url: null })
    try {
      const depart = await fermerAncienneSession(clientStripe(cleSecrete).checkout.sessions, sessionId)
      if (depart !== 'remplacer') {
        // Deja payee, ou la banque n'a pas encore repondu : jamais d'expiration
        // ni de nouvelle session ; la page de resultat relit l'etat. S1a : payee
        // et l'avis de Stripe perdu, elle est creditee ici.
        const fin = await terminee(commandeId, sessionId)
        return json({ commandeId, url: null, payee: fin === 'payee' })
      }
    } catch (e) {
      // Expiration refusee (la session vient d'etre payee, ou Stripe ne
      // repond pas) : rien n'est cree, aucune seconde session ouverte.
      console.error('ancienne session non fermee', { commandeId, erreur: (e as Error).message })
      return refus('ancienne session non fermee', 409)
    }
    ancienne = sessionId
  } else if (etat !== 'preparing') {
    // Deja confirmee, echouee ou perimee : la page de resultat le dit.
    return json({ commandeId, url: null })
  }

  // P3 : une seule forme, qui exige la cle publiable du meme mode.
  if (!integre || !clePublique) return refus('paiement indisponible', 503)

  const qui = await identiteVerifiee(utilisateur.auth, requete.headers.get('Authorization'))
  if (!qui) return refus('authentification requise', 401)

  // P2 : Stripe Tax, seulement quand le reglage est allume (faux par defaut).
  const taxe = await taxeStripeActive()

  const total = commande.total as { devise: string }
  const lignes = (commande.lignesPaiement as LignePaiement[] | null) ?? []
  // L'application envoie l'adresse de sa page de resultat avec la marque
  // COMMANDE_ID a la place de la commande, qu'elle ne connait pas encore.
  const retour = retourBase.replace(MARQUE_COMMANDE, commandeId)

  const expireA = Math.floor(Date.now() / 1000) + DUREE_PAGE_S
  let session
  try {
    session = await creerSession(
      clientStripe(cleSecrete),
      parametresSession({
        commandeId,
        reference: String(commande.reference),
        devise: total.devise,
        lignes,
        retour,
        libelle: (ligne) => nomLigne(ligne, langue),
        expireA,
        taxe,
      }),
      // S1a : l'heure d'expiration fait partie du contenu envoye, donc de la cle (Stripe refuse une cle connue avec
      // un autre contenu). Le secret du formulaire ne sort qu'une fois la session notee en base. La taxe est dans la cle :
      // allumer Stripe Tax ne rejoue jamais une session creee sans elle.
      ancienne !== null
        ? `recharge-${commandeId}-elements${taxe ? '-taxe' : ''}-apres-${ancienne}-${expireA}`
        : `recharge-${commandeId}-elements${taxe ? '-taxe' : ''}-v1-${expireA}`,
    )
  } catch (e) {
    console.error('session stripe refusee', { commandeId, erreur: (e as Error).message })
    return refus('paiement indisponible', 502)
  }

  const { error: attache } = ancienne !== null
    ? await clientService().rpc('recharge_remplacer_session', {
      p_commande: commandeId,
      p_titulaire: qui.id,
      p_ancienne: ancienne,
      p_session: session.id,
      p_url: `${MARQUE_INTEGRE}${session.id}`,
      p_environnement: session.environnement,
    })
    : await clientService().rpc('recharge_attacher_session', {
      p_commande: commandeId,
      p_titulaire: qui.id,
      p_session: session.id,
      p_url: session.url ?? `${MARQUE_INTEGRE}${session.id}`,
      p_environnement: session.environnement,
    })
  if (attache) {
    console.error('session non attachee', { commandeId, erreur: attache.message })
    // S1a : la porte de la base a refuse, le secret du formulaire ne sort pas. 23505 : un autre paiement du foyer
    // vient de s'ouvrir ; 22023 : le mois vient d'etre paye, ou son prix a change.
    if (attache.code === '23505') return refus('ancienne session non fermee', 409)
    if (attache.code === '22023') return refus('le montant a changé, vérifiez à nouveau', 422)
    return refus('paiement indisponible', 502)
  }
  if (session.secretClient) {
    // Stripe exige une adresse a la confirmation : celle du compte, que la
    // page ne passe qu'au moment de payer (jamais a l'ouverture, pour que
    // Link ne reconnaisse personne avant un choix).
    return json({
      commandeId,
      url: null,
      secretClient: session.secretClient,
      clePublique,
      ...(qui.email ? { email: qui.email } : {}),
    })
  }
  return json({ commandeId, url: session.url })
}

if (import.meta.main) Deno.serve(gerer)
