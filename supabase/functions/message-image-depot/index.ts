// IMAGES-MESSAGERIE (16/11/2026) : le depot d'une image dans un message, sur le
// modele de `bibliotheque-upload` : demande, lien PUT signe, confirmation HMAC.
// Ouverte avec jeton (config.toml, verify_jwt) ; l'appelant est lu dans son
// jeton, et c'est lui que la base juge (participation, droit d'ecrire, mineur,
// 20 images par heure). Contrat complet : docs/current/IMAGES-MESSAGERIE.md.
//
// action « demander »  { message_id, image: {mime, octets, largeur, hauteur,
//                        couleur_moyenne?}, miniature: {mime, octets} }
//   -> { image_id, expire_dans_secondes, image: {url, methode, en_tetes_exiges},
//        miniature: {...} } ; deux URL PUT de 10 minutes, vers R2_MESSAGING.
// action « confirmer » { image_id }
//   -> lit les 16 premiers octets des DEUX objets, compare au type annonce,
//      signe (HMAC) et la base passe l'image a « confirmee ».
// action « annuler »   { image_id } -> abandonne un depot en attente.
//
// Refus : { error, code } avec un code lisible (voir docs/current/IMAGES-MESSAGERIE.md).

import { clientService, enTetesCors, json } from '../_shared/clients.ts'
import { appelantR2 } from '../_shared/r2/client_appelant.ts'
import { stockageConfigure } from '../_shared/r2/domaines.ts'
import {
  journaliser,
  lireEnteteObjet,
  signerDepot,
  supprimerObjet,
} from '../_shared/r2/signature.ts'
import { sha256Hex } from '../_shared/r2/bibliotheque_upload.ts'
import { signatureConfirmationUpload } from '../_shared/r2/confirmation_hmac.ts'
import {
  annulerDepot,
  cleImageValide,
  DOMAINE_CONFIRMATION_IMAGE,
  DUREE_DEPOT_IMAGE_S,
  enteteConforme,
  estRefus,
  estUuid,
  lireDemande,
  type Refus,
  refusBase,
  refusDe,
  TAILLE_IMAGE_MAX_OCTETS,
  TAILLE_MINIATURE_MAX_OCTETS,
  TYPES_IMAGE_MESSAGE,
} from '../_shared/r2/message_image.ts'

type Compte = NonNullable<Awaited<ReturnType<typeof appelantR2>>>

const DOMAINE = 'pieceJointeMessage' as const

function refuser(r: Refus): Response {
  return json({ error: r.message, code: r.code }, r.statut)
}

Deno.serve(async (requete: Request) => {
  if (requete.method === 'OPTIONS') return new Response('ok', { headers: enTetesCors })
  if (requete.method !== 'POST') return json({ error: 'methode non autorisee' }, 405)

  let compte: Awaited<ReturnType<typeof appelantR2>>
  try {
    compte = await appelantR2(requete)
  } catch {
    return refuser(refusDe('stockage_indisponible'))
  }
  if (!compte) return json({ error: 'authentification requise' }, 401)

  let corps: Record<string, unknown>
  try {
    const donnees: unknown = await requete.json()
    if (!donnees || typeof donnees !== 'object' || Array.isArray(donnees)) {
      return refuser(refusDe('demande_invalide'))
    }
    corps = donnees as Record<string, unknown>
  } catch {
    return refuser(refusDe('demande_invalide'))
  }
  // Une cle ou un seau recus du client sont une demande, pas une designation.
  if ('object_key' in corps || 'cle_stockage' in corps || 'bucket' in corps || 'cle' in corps) {
    return refuser(refusDe('demande_invalide'))
  }

  switch (corps.action) {
    case 'demander':
      return await demander(compte, corps)
    case 'confirmer':
      return await confirmer(compte, corps)
    case 'annuler':
      return await annuler(compte, corps)
    default:
      return refuser(refusDe('demande_invalide'))
  }
})

async function demander(compte: Compte, corps: Record<string, unknown>): Promise<Response> {
  const demande = lireDemande(corps)
  if (estRefus(demande)) return refuser(demande)
  if (!stockageConfigure(DOMAINE)) return refuser(refusDe('stockage_indisponible'))

  const { data, error } = await compte.sql.rpc('message_image_demander', {
    p_message_id: demande.messageId,
    p_mime: demande.mime,
    p_octets: demande.octets,
    p_mime_miniature: demande.mimeMiniature,
    p_octets_miniature: demande.octetsMiniature,
    p_largeur: demande.largeur,
    p_hauteur: demande.hauteur,
    p_couleur_moyenne: demande.couleurMoyenne,
  })
  if (error) return refuser(refusBase(error))
  const ligne = data as Record<string, unknown> | null
  if (!ligne || !estUuid(ligne.image_id) || !estUuid(ligne.fil_id)) {
    return refuser(refusDe('depot_impossible'))
  }
  // Les cles viennent de la base ; on les confronte quand meme a la convention.
  const cleImage = cleImageValide(ligne.cle_r2, ligne.fil_id, false)
  const cleMiniature = cleImageValide(ligne.cle_miniature, ligne.fil_id, true)
  if (!cleImage || !cleMiniature) return refuser(refusDe('depot_impossible'))
  try {
    const image = await signerDepot(DOMAINE, cleImage, {
      typeMime: demande.mime,
      tailleOctets: Number(ligne.octets),
      typesAutorises: TYPES_IMAGE_MESSAGE,
      tailleMaximaleOctets: TAILLE_IMAGE_MAX_OCTETS,
      dureeSecondes: DUREE_DEPOT_IMAGE_S,
    })
    const miniature = await signerDepot(DOMAINE, cleMiniature, {
      typeMime: demande.mimeMiniature,
      tailleOctets: Number(ligne.octets_miniature),
      typesAutorises: TYPES_IMAGE_MESSAGE,
      tailleMaximaleOctets: TAILLE_MINIATURE_MAX_OCTETS,
      dureeSecondes: DUREE_DEPOT_IMAGE_S,
    })
    journaliser({ domaine: DOMAINE, operation: 'depot', statut: 'accorde', ressource: ligne.image_id })
    return json({
      image_id: ligne.image_id,
      expire_dans_secondes: DUREE_DEPOT_IMAGE_S,
      image: { url: image.url, methode: 'PUT', en_tetes_exiges: image.enTetesExiges },
      miniature: { url: miniature.url, methode: 'PUT', en_tetes_exiges: miniature.enTetesExiges },
    })
  } catch (erreur) {
    journaliser({
      domaine: DOMAINE,
      operation: 'depot',
      statut: 'echec',
      ressource: ligne.image_id,
      classeErreur: (erreur as Error)?.name ?? 'inconnue',
    })
    return refuser(refusDe('stockage_indisponible'))
  }
}

async function confirmer(compte: Compte, corps: Record<string, unknown>): Promise<Response> {
  const id = typeof corps.image_id === 'string' ? corps.image_id.trim().toLowerCase() : ''
  if (!estUuid(id)) return refuser(refusDe('demande_invalide'))
  let secret = ''
  try {
    secret = Deno.env.get('LIBRARY_UPLOAD_CONFIRMATION_HMAC_KEY') ?? ''
  } catch {
    return refuser(refusDe('confirmation_indisponible'))
  }
  if (new TextEncoder().encode(secret).byteLength < 32 || secret.trim() !== secret) {
    return refuser(refusDe('confirmation_indisponible'))
  }
  if (!stockageConfigure(DOMAINE)) return refuser(refusDe('stockage_indisponible'))

  const lu = await compte.sql.rpc('message_image_lire_depot', { p_image_id: id })
  if (lu.error) return refuser(refusBase(lu.error))
  const depot = lu.data as Record<string, unknown> | null
  if (!depot || !estUuid(depot.fil_id)) return refuser(refusDe('depot_impossible'))
  // Revue adverse finale 2 du 04/12, point 1 : l'auteur a demande l'abandon
  // de ce depot ; il ne sera jamais confirme (message_image_confirmer le
  // refuse aussi, sous le verrou de la ligne). Sans la migration
  // 20261210212000, le champ est absent et rien ne change.
  if (depot.abandon_demande === true) return refuser(refusDe('depot_indisponible'))
  const cleImage = cleImageValide(depot.cle_r2, depot.fil_id, false)
  const cleMiniature = cleImageValide(depot.cle_miniature, depot.fil_id, true)
  if (!cleImage || !cleMiniature) return refuser(refusDe('depot_impossible'))
  const mime = String(depot.mime)
  const mimeMiniature = String(depot.mime_miniature)

  const debut = Date.now()
  try {
    // Les 16 premiers octets de chaque objet, jamais l'objet entier. La taille
    // exacte est tenue par le Content-Length SIGNE du depot : R2 refuse un envoi
    // d'une autre taille que celle accordee.
    const teteImage = await lireEnteteObjet(DOMAINE, cleImage)
    const teteMiniature = await lireEnteteObjet(DOMAINE, cleMiniature)
    if (!teteImage || !teteMiniature) return refuser(refusDe('objet_introuvable'))
    if (!enteteConforme(mime, teteImage.octets) || !enteteConforme(mimeMiniature, teteMiniature.octets)) {
      // Un contenu qui n'est pas l'image annoncee : le serveur l'a prouve en
      // lisant lui-meme l'en-tete. Le depot est abandonne SANS le delai de 10
      // minutes (ce n'est pas un envoi en cours), par la RPC reservee a la cle
      // de service, puis les deux objets sont retires. Revue adverse finale du
      // 04/12, point 1 : chaque echec est lu et journalise.
      await abandonnerContenuRefuse(compte.id, id, cleImage, cleMiniature)
      journaliser({ domaine: DOMAINE, operation: 'depot', statut: 'refuse', ressource: id, dureeMs: Date.now() - debut })
      return refuser(refusDe('contenu_different'))
    }
    const tete = new Uint8Array(teteImage.octets.length + teteMiniature.octets.length)
    tete.set(teteImage.octets, 0)
    tete.set(teteMiniature.octets, teteImage.octets.length)
    const empreinte = await sha256Hex(tete)
    const signature = await signatureConfirmationUpload(
      secret,
      id,
      empreinte,
      Number(depot.octets),
      DOMAINE_CONFIRMATION_IMAGE,
    )
    const confirme = await compte.sql.rpc('message_image_confirmer', {
      p_image_id: id,
      p_tete_sha256: empreinte,
      p_mime_reel: mime,
      p_mime_miniature_reel: mimeMiniature,
      p_confirmation_signature: signature,
    })
    if (confirme.error) return refuser(refusBase(confirme.error))
    journaliser({ domaine: DOMAINE, operation: 'depot', statut: 'accorde', ressource: id, dureeMs: Date.now() - debut })
    return json({ phase: 'pret', image_id: id, etat: 'confirmee' })
  } catch (erreur) {
    journaliser({
      domaine: DOMAINE,
      operation: 'depot',
      statut: 'echec',
      ressource: id,
      classeErreur: (erreur as Error)?.name ?? 'inconnue',
      dureeMs: Date.now() - debut,
    })
    return refuser(refusDe('stockage_indisponible'))
  }
}

/// Abandonne un depot dont le serveur a prouve que le contenu n'est pas
/// l'image annoncee. Revue adverse finale 2 du 04/12, point 3 : la ligne passe
/// d'abord a « supprimee » par la RPC reservee a la cle de service (auteur lu
/// dans le jeton, jamais dans le corps), sous son verrou ; les objets ne sont
/// retires que si elle rend vrai. Point 4 : le lien PUT signe reste valable
/// 600 s apres ce retrait, et un envoi arrive entre-temps laisserait un objet ;
/// la purge de nuit repasse donc sur la ligne une fois le lien expire
/// (`message_images_purge_lire`, migration 20261210212000), comme quand le
/// retrait ci-dessous echoue. Chaque echec est journalise avec sa cause.
async function abandonnerContenuRefuse(
  auteur: string,
  id: string,
  cleImage: string,
  cleMiniature: string,
): Promise<void> {
  let abandonne = false
  try {
    const { data, error } = await clientService().rpc('message_image_abandonner_contenu_refuse', {
      p_image_id: id,
      p_auteur: auteur,
    })
    if (error) {
      console.error('message-image-depot : abandon du contenu refuse en echec', {
        ressource: id,
        code: error.code,
        message: error.message,
      })
    } else if (data !== true) {
      console.error('message-image-depot : abandon du contenu refuse sans ligne en attente', { ressource: id })
    }
    abandonne = !error && data === true
  } catch (erreur) {
    console.error('message-image-depot : abandon du contenu refuse impossible', {
      ressource: id,
      classeErreur: (erreur as Error)?.name ?? 'inconnue',
      message: (erreur as Error)?.message ?? '',
    })
  }
  if (abandonne) await retirerObjets(id, cleImage, cleMiniature)
}

/// Retire les deux objets d'un depot deja passe a « supprimee ». Un objet
/// absent n'est pas une erreur (supprimerObjet lit 404 comme un succes). Un
/// echec est journalise et n'est pas rendu a l'appelant : la ligne est deja
/// « supprimee », la purge de nuit repasse sur elle une fois son dernier lien
/// signe expire (revue adverse finale 2 du 04/12, points 3 et 4).
async function retirerObjets(id: string, cleImage: string, cleMiniature: string): Promise<void> {
  if (!stockageConfigure(DOMAINE)) return
  try {
    await supprimerObjet(DOMAINE, cleImage)
    await supprimerObjet(DOMAINE, cleMiniature)
  } catch (erreur) {
    journaliser({
      domaine: DOMAINE,
      operation: 'suppression',
      statut: 'echec',
      ressource: id,
      classeErreur: (erreur as Error)?.name ?? 'inconnue',
    })
  }
}

/// « Supprimer » apres 10 minutes : la relance du client, qui accelere la
/// purge (l'intention est deja posee en base par `message_image_poser_abandon`).
/// Revue adverse finale 2 du 04/12, point 3 : la RPC d'abandon passe d'abord ;
/// elle verrouille la ligne, juge l'age depuis le dernier lien signe et la
/// passe a « supprimee ». Les objets ne sont retires que si elle rend vrai :
/// une confirmation passee avant la fait rendre faux (rien n'est retire), une
/// confirmation tardive trouve une ligne qui n'est plus en attente.
/// Ancien client face a la nouvelle base (revue adverse finale 3, point 1) :
/// l'application d'avant la revue 2 appelle `annuler` seule, des le premier
/// « Supprimer », sans poser l'intention. Sous 10 minutes, la RPC refuse
/// (ImageDepotEnCours) : l'intention est alors posee ici, au nom du meme
/// appelant (`message_image_poser_abandon`, meme jeton, meme controle
/// d'auteur), et la reponse est `{ annule: false, abandon_pose: true }` au lieu
/// du 409. Le depot n'est plus rendu a son auteur et la purge le retire passe
/// la borne, comme sur main ou l'annulation marchait a tout age.
/// Sans la migration 20261210212000 : le `message_image_annuler` de production
/// abandonne a tout age (rien ne refuse un abandon recent, comme sur main),
/// puis les objets sont retires.
async function annuler(compte: Compte, corps: Record<string, unknown>): Promise<Response> {
  const id = typeof corps.image_id === 'string' ? corps.image_id.trim().toLowerCase() : ''
  if (!estUuid(id)) return refuser(refusDe('demande_invalide'))
  const lu = await compte.sql.rpc('message_image_lire_depot', { p_image_id: id })
  if (lu.error) return refuser(refusBase(lu.error))
  const depot = lu.data as Record<string, unknown> | null
  if (!depot || !estUuid(depot.fil_id)) return refuser(refusDe('depot_impossible'))
  const cleImage = cleImageValide(depot.cle_r2, depot.fil_id, false)
  const cleMiniature = cleImageValide(depot.cle_miniature, depot.fil_id, true)
  if (!cleImage || !cleMiniature) return refuser(refusDe('depot_impossible'))
  const issue = await annulerDepot(
    () => compte.sql.rpc('message_image_annuler', { p_image_id: id }),
    () => compte.sql.rpc('message_image_poser_abandon', { p_image_id: id }),
  )
  if ('refus' in issue) return refuser(issue.refus)
  if (issue.retirer) await retirerObjets(id, cleImage, cleMiniature)
  return json(issue.corps)
}
