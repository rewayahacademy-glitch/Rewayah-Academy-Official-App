// Stripe pour FI-BR-06, par le SDK officiel (`npm:stripe`), selon le modele
// documente par Supabase (guides/functions/examples/stripe-webhooks) :
// client en Fetch, verification des webhooks par
// `stripe.webhooks.constructEventAsync` avec le fournisseur Web Crypto.
// Rien n'est reecrit a la main : signature, encodage et idempotence sont
// ceux de la bibliotheque de Stripe.
//
// Secrets (jamais dans le depot, jamais au client) :
//   STRIPE_SECRET_KEY      cle secrete du compte (sk_test_... ou sk_live_...)
//   STRIPE_WEBHOOK_SECRET  secret de signature de l'endpoint (whsec_...)
//   STRIPE_PUBLISHABLE_KEY cle publiable du meme compte et du meme mode
//                          (pk_test_... ou pk_live_...) : sans elle, ou d'un
//                          autre mode que la cle secrete, le paiement reste
//                          sur la page hebergee de Stripe (repli).
//   APP_ORIGINES           origines autorisees pour le retour, separees par
//                          des virgules (https://app.exemple.org,...)

import Stripe from 'npm:stripe@22.6.2'

export { Stripe }

/// Le client Stripe, en Fetch (Deno).
///
/// FN-115c (pilote, 02/11/2026) : `STRIPE_API_BASE_BANC`, de banc
/// seulement, envoie les appels a un faux Stripe local (R3). Il n'est suivi
/// qu'avec une cle de test et une adresse locale ; en production, il n'existe
/// pas et rien ne change.
export function clientStripe(cleSecrete: string): Stripe {
  const banc = adresseBanc(cleSecrete, Deno.env.get('STRIPE_API_BASE_BANC'))
  return new Stripe(cleSecrete, {
    httpClient: Stripe.createFetchHttpClient(),
    ...(banc ?? {}),
  })
}

/// L'adresse du faux Stripe de banc, ou `null` : jamais avec une cle live,
/// jamais hors d'une adresse locale.
export function adresseBanc(
  cleSecrete: string,
  base: string | undefined,
): { host: string; port: number; protocol: 'http' | 'https' } | null {
  if (!base || !cleSecrete.startsWith('sk_test_')) return null
  let u: URL
  try {
    u = new URL(base)
  } catch {
    return null
  }
  const locale = ['127.0.0.1', 'localhost', 'host.docker.internal'].includes(u.hostname)
  if (!locale || (u.protocol !== 'http:' && u.protocol !== 'https:')) return null
  const protocol = u.protocol === 'https:' ? 'https' : 'http'
  return { host: u.hostname, port: Number(u.port || (protocol === 'https' ? 443 : 80)), protocol }
}

/// FN-115c : les parametres d'un remboursement decide par la direction. La
/// cle d'idempotence est la demande : deux envois de la meme demande (double
/// clic, reprise apres coupure) ne font qu'un remboursement chez Stripe.
export function parametresRemboursementDirection(d: {
  demandeId: string
  paiement: string
  montant: number
  profil: string
}): { params: Stripe.RefundCreateParams; cle: string } {
  return {
    params: {
      payment_intent: d.paiement,
      amount: d.montant,
      reason: 'requested_by_customer',
      metadata: { demande: d.demandeId, profil: d.profil },
    },
    cle: `remboursement-${d.demandeId}`,
  }
}

/// S2c (25/12/2026) : un refus certain de Stripe, ou une reponse perdue ?
/// Certain : Stripe a repondu qu'il ne rend pas (4xx). Tout le reste (coupure,
/// 5xx, 409 « la meme cle est en cours », 429, cle deja employee) laisse un
/// doute : l'argent est peut-etre parti (docs.stripe.com/error-low-level).
export function refusCertain(e: unknown): boolean {
  const x = (e ?? {}) as { type?: unknown; rawType?: unknown; statusCode?: unknown }
  const code = typeof x.statusCode === 'number' ? x.statusCode : 0
  if (x.type === 'StripeIdempotencyError' || x.rawType === 'idempotency_error') return false
  return code >= 400 && code < 500 && code !== 409 && code !== 429
}

/// Ce qu'on emploie de Stripe pour lire les remboursements d'un paiement.
export interface ListeRemboursements {
  refunds: {
    list: (p: { payment_intent: string; limit: number; starting_after?: string }) => PromiseLike<{
      data: unknown
      has_more?: boolean
    }>
  }
}

/// S2c : tous les remboursements d'un paiement, page apres page. Une liste
/// illisible ou sans fin leve une erreur : jamais une liste partielle.
export async function tousLesRemboursements(
  stripe: ListeRemboursements,
  paiement: string,
): Promise<Record<string, unknown>[]> {
  const tous: Record<string, unknown>[] = []
  for (let page = 0; page < 20; page++) {
    const apres = tous.at(-1)?.id as string | undefined
    const liste = await stripe.refunds.list({
      payment_intent: paiement,
      limit: 100,
      ...(apres ? { starting_after: apres } : {}),
    })
    if (!Array.isArray(liste.data)) throw new Error('liste des remboursements illisible')
    tous.push(...(liste.data as Record<string, unknown>[]))
    if (liste.has_more !== true) return tous
    if (liste.data.length === 0) break
  }
  throw new Error('liste des remboursements incomplete')
}

const fournisseurCrypto = Stripe.createSubtleCryptoProvider()

/// Verifie l'en-tete `Stripe-Signature` et rend l'evenement ; leve une
/// erreur si la signature manque, est fausse ou trop ancienne.
export function verifierEvenement(
  stripe: Stripe,
  corps: string,
  entete: string | null,
  secret: string,
): Promise<Stripe.Event> {
  if (!entete) return Promise.reject(new Error('signature absente'))
  return stripe.webhooks.constructEventAsync(corps, entete, secret, undefined, fournisseurCrypto)
}

/// Une ligne de la page de paiement : le prenom du profil et sa part.
export interface LignePaiement {
  prenom: string
  mineur: number
  /// PAY-UX (migration 20261105900000) : la formule de la part (`libre`,
  /// `mois`, `trimestriel`, `annuel`) et le mois de facturation
  /// (AAAA-MM-01). Absents d'une base d'avant ce lot.
  formule?: string
  mois?: string
  /// PAIEMENT-FAMILLE-PRIX (migration 20261203000000) : les mois d'avance de
  /// la part (1 a 12), absents d'une base d'avant ce lot.
  nbMois?: number
}

const MOIS_FR = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre',
  'octobre', 'novembre', 'décembre']
const MOIS_AR = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر',
  'أكتوبر', 'نوفمبر', 'ديسمبر']
const MOIS_EN = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September',
  'October', 'November', 'December']
const MOIS_ES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre',
  'octubre', 'noviembre', 'diciembre']
const MOIS_PT = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro',
  'outubro', 'novembro', 'dezembro']

/// Les langues des lignes de paiement : celles de l'application.
export type LangueLigne = 'fr' | 'ar' | 'en' | 'es' | 'pt'

/// La langue demandee par l'application ; le francais pour toute autre valeur.
export function langueLigne(brute: unknown): LangueLigne {
  return brute === 'ar' || brute === 'en' || brute === 'es' || brute === 'pt' ? brute : 'fr'
}

/// Les mots d'une ligne de paiement, ecrits dans chaque langue.
const MOTS_LIGNE: Record<LangueLigne, {
  mois: (rang: number, an: string) => string
  mensualite: string
  avance: (n: number) => string
  annee: string
  trimestre: string
  cours: string
  dette: string
}> = {
  fr: {
    mois: (i, an) => `Mensualité ${/^[aeiouyâàéèêëîïôûù]/i.test(MOIS_FR[i]) ? 'd’' : 'de '}${MOIS_FR[i]} ${an}`,
    mensualite: 'Mensualité',
    avance: (n) => n === 1 ? 'Un mois payé d’avance' : `${n} mois payés d’avance`,
    annee: 'Une année payée d’avance',
    trimestre: 'Trois mois payés d’avance',
    cours: 'Paiement des cours',
    dette: 'Frais dus par la famille',
  },
  ar: {
    mois: (i, an) => `رسوم شهر ${MOIS_AR[i]} ${an}`,
    mensualite: 'رسوم الشهر',
    avance: (n) => n === 1 ? 'شهر مدفوع مسبقًا' : `${n} أشهر مدفوعة مسبقًا`,
    annee: 'سنة مدفوعة مسبقًا',
    trimestre: 'ثلاثة أشهر مدفوعة مسبقًا',
    cours: 'رسوم الدروس',
    dette: 'رسوم مستحقة على الأسرة',
  },
  en: {
    mois: (i, an) => `Classes for ${MOIS_EN[i]} ${an}`,
    mensualite: 'Monthly fee',
    avance: (n) => n === 1 ? 'One month paid in advance' : `${n} months paid in advance`,
    annee: 'One year paid in advance',
    trimestre: 'Three months paid in advance',
    cours: 'Class fees',
    dette: 'Amount owed by the family',
  },
  es: {
    mois: (i, an) => `Mensualidad de ${MOIS_ES[i]} de ${an}`,
    mensualite: 'Mensualidad',
    avance: (n) => n === 1 ? 'Un mes pagado por adelantado' : `${n} meses pagados por adelantado`,
    annee: 'Un año pagado por adelantado',
    trimestre: 'Tres meses pagados por adelantado',
    cours: 'Pago de las clases',
    dette: 'Importe pendiente de la familia',
  },
  pt: {
    mois: (i, an) => `Mensalidade de ${MOIS_PT[i]} de ${an}`,
    mensualite: 'Mensalidade',
    avance: (n) => n === 1 ? 'Um mês pago antecipadamente' : `${n} meses pagos antecipadamente`,
    annee: 'Um ano pago antecipadamente',
    trimestre: 'Três meses pagos antecipadamente',
    cours: 'Pagamento das aulas',
    dette: 'Valor em dívida da família',
  },
}

/// PAY-UX (constat du directeur du 02/11/2026 : « Rewayah Academy · H ») : le
/// nom d'une ligne chez Stripe dit seulement ce qu'on paie, jamais un
/// prenom ; le montant est affiche par Stripe a cote. Le mois vient du
/// serveur (`private.fac_mois_courant()`), jamais de l'horloge de la fonction.
export function nomLigne(l: LignePaiement, langue: LangueLigne = 'fr'): string {
  const mots = MOTS_LIGNE[langue]
  const m = typeof l.mois === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(l.mois)
    ? { an: l.mois.slice(0, 4), i: Number(l.mois.slice(5, 7)) - 1 }
    : null
  switch (l.formule) {
    case 'mois':
      return m && m.i >= 0 && m.i < 12 ? mots.mois(m.i, m.an) : mots.mensualite
    case 'avance':
    case 'trimestriel':
    case 'annuel': {
      const n = l.nbMois
      if (typeof n === 'number' && Number.isInteger(n) && n >= 1 && n <= 12) {
        return n === 12 ? mots.annee : mots.avance(n)
      }
      if (l.formule === 'annuel') return mots.annee
      if (l.formule === 'trimestriel') return mots.trimestre
      return mots.cours
    }
    case 'dette_famille':
      // PAIEMENT-CORRECTIF (28/11/2026) : la dette de la famille payee avec les mois d'avance.
      return mots.dette
    default:
      return mots.cours
  }
}

/// Les parametres de la session Checkout : une ligne par profil, la
/// commande en metadonnees (relue par le webhook).
///
/// PAIEMENT-UNIFIE P3 (directeur, 23/11/2026 : « une seule forme de formulaire
/// Stripe ») : une seule forme, `ui_mode: elements`, celle que l'application
/// monte depuis le 06/11 (LINK-CHOIX) : l'element de paiement de Stripe dans la
/// page de l'application, la carte, Link et les portefeuilles en choix visibles,
/// Link ne s'ouvrant que sur le bouton de la personne. Les deux autres formes
/// (page hebergee, `embedded_page`) sont retirees. Ni `branding_settings` ni
/// `redirect_on_completion` : Stripe les refuse en `elements` (la page confirme
/// avec `redirect: 'if_required'`, l'apparence se regle dans la page).
///
/// P2 (preparation) : avec [taxe], Stripe Tax calcule la taxe du pays du payeur
/// (`automatic_tax`), les prix restent hors taxes (`tax_behavior: exclusive`) et
/// l'adresse est exigee. Le reglage `paiement.taxe_stripe_active` n'est allume
/// qu'une fois les enregistrements fiscaux faits dans le tableau de bord.
export function parametresSession(p: {
  commandeId: string
  reference: string
  devise: string
  lignes: LignePaiement[]
  retour: string
  libelle: (ligne: LignePaiement) => string
  expireA: number
  taxe?: boolean
}): Stripe.Checkout.SessionCreateParams {
  return {
    mode: 'payment',
    client_reference_id: p.commandeId,
    metadata: { commande: p.commandeId, reference: p.reference },
    payment_intent_data: { metadata: { commande: p.commandeId }, description: p.reference },
    expires_at: p.expireA,
    ui_mode: 'elements',
    return_url: p.retour,
    line_items: p.lignes.map((l) => ({
      quantity: 1,
      price_data: {
        currency: p.devise.toLowerCase(),
        unit_amount: l.mineur,
        // PAIEMENT-CORRECTIF : des frais de contestation ne sont jamais taxables, meme avec Stripe Tax allume
        // (code de taxe « non imposable » de Stripe).
        product_data: { name: p.libelle(l), ...(l.formule === 'dette_famille' ? { tax_code: 'txcd_00000000' } : {}) },
        ...(p.taxe ? { tax_behavior: 'exclusive' as const } : {}),
      },
    })),
    ...(p.taxe ? { automatic_tax: { enabled: true }, billing_address_collection: 'required' as const } : {}),
  }
}

/// Vrai pour une session dont l'application recoit un secret client.
export function sessionIntegreeParams(parametres: Stripe.Checkout.SessionCreateParams): boolean {
  return parametres.ui_mode === 'embedded_page' || parametres.ui_mode === 'elements'
}

/// Une session ouverte : son adresse (page hebergee) ou son secret client
/// (formulaire integre), l'un ou l'autre.
export interface SessionOuverte {
  id: string
  url: string | null
  secretClient: string | null
  environnement: 'test' | 'live'
}

/// Ouvre la session Checkout ; [idempotence] rend un second appel pour la
/// meme commande sans effet chez Stripe.
export async function creerSession(
  stripe: Stripe,
  parametres: Stripe.Checkout.SessionCreateParams,
  idempotence: string,
): Promise<SessionOuverte> {
  const session = await stripe.checkout.sessions.create(parametres, { idempotencyKey: idempotence })
  const integre = sessionIntegreeParams(parametres)
  if (integre ? !session.client_secret : !session.url) throw new Error('session incomplete')
  return {
    id: session.id,
    url: integre ? null : session.url,
    secretClient: integre ? session.client_secret : null,
    environnement: session.livemode ? 'live' : 'test',
  }
}

/// La marque qu'une session integree laisse dans `url_paiement` : aucune
/// adresse n'existe pour elle, la commande garde l'identifiant de la session,
/// que la reprise relit chez Stripe pour rendre son secret client. Aucune
/// migration : la colonne garde son sens, « ou reprendre ce paiement ».
export const MARQUE_INTEGRE = 'stripe-integre:'

/// L'identifiant de session d'une reprise integree, ou `null` (adresse d'une
/// page hebergee).
export function sessionIntegree(urlPaiement: string): string | null {
  if (!urlPaiement.startsWith(MARQUE_INTEGRE)) return null
  const id = urlPaiement.slice(MARQUE_INTEGRE.length)
  return /^cs_(test|live)_[A-Za-z0-9]+$/.test(id) ? id : null
}

/// Vrai quand le formulaire integre peut s'ouvrir : une cle publiable du meme
/// mode que la cle secrete (test avec test, reel avec reel).
export function formulaireIntegrePossible(cleSecrete: string, clePublique: string | undefined): boolean {
  const mode = (cle: string, prefixes: string[]) => prefixes.find((x) => cle.startsWith(x))?.split('_')[1]
  const secret = mode(cleSecrete, ['sk_test_', 'sk_live_', 'rk_test_', 'rk_live_'])
  const publique = mode(clePublique ?? '', ['pk_test_', 'pk_live_'])
  return secret !== undefined && secret === publique
}

/// Vrai quand [adresse] a pour origine l'une des origines autorisees.
export function retourAutorise(adresse: string, origines: string | undefined): boolean {
  let url: URL
  try {
    url = new URL(adresse)
  } catch {
    return false
  }
  const liste = (origines ?? '').split(',').map((o) => o.trim()).filter((o) => o.length > 0)
  return liste.some((o) => url.origin === o)
}

/// PAY-UX : ce qu'un nouveau depart fait d'une session integree deja notee
/// sur la commande. `payee` : la session est `complete` et l'argent est la, rien
/// n'est expire ni cree. `en_cours` : le formulaire est valide mais la banque n'a
/// pas encore repondu (moyen de paiement differe) ; rien n'est cree non plus, et
/// personne ne dit « paye ». `remplacer` : la session etait ouverte et vient d'etre expiree chez
/// Stripe, ou elle l'etait deja ; une nouvelle peut etre creee. Une
/// expiration refusee leve l'erreur : l'appelant ne cree alors rien.
export interface SessionsCheckout {
  retrieve(id: string): Promise<{ status: string | null; payment_status?: string | null }>
  expire(id: string): Promise<unknown>
}

export async function fermerAncienneSession(
  sessions: SessionsCheckout,
  sessionId: string,
): Promise<'payee' | 'en_cours' | 'remplacer'> {
  const session = await sessions.retrieve(sessionId)
  if (session.status === 'complete') return session.payment_status === 'unpaid' ? 'en_cours' : 'payee'
  if (session.status === 'open') await sessions.expire(sessionId)
  return 'remplacer'
}
