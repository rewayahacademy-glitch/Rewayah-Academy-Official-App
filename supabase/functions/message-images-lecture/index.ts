// IMAGES-MESSAGERIE (16/11/2026) : les liens de lecture des images d'un fil.
// Ouverte avec jeton (config.toml, verify_jwt) ; la participation au fil est
// jugee par la base (`message_images_a_signer`). Contrat : docs/current/IMAGES-MESSAGERIE.md.
//
//   { fil_id }                  -> TOUTES les miniatures du fil, en un appel
//   { fil_id, image_id }        -> l'image complete demandee
//   { fil_id, octets: true, image_ids | image_id }
//                               -> C3 (03/12/2026) : les OCTETS, en secours,
//                                  quand le navigateur ne lit pas l'URL
//                                  signee (voir `secours` plus bas)
//
// Reponse : { images: [{ id, message_id, etat, url?, mime?, expire_dans_secondes? }] }
// Les URL sont des GET signes valables 1 heure. Une image « supprimee » (retiree
// ou expiree a 90 jours) rend son etat SANS url. Jamais un appel par image.

import { enTetesCors, json } from '../_shared/clients.ts'
import { appelantR2 } from '../_shared/r2/client_appelant.ts'
import { stockageConfigure } from '../_shared/r2/domaines.ts'
import { journaliser, lireObjetBorne, signerLecture, sonderLectureSignee } from '../_shared/r2/signature.ts'
import {
  cleImageValide,
  codeErreurR2,
  diagNavigateur,
  DUREE_LECTURE_IMAGE_S,
  enBase64,
  estUuid,
  lireDemandeOctets,
  origineSure,
  refusBase,
  refusDe,
  type Refus,
  TAILLE_IMAGE_MAX_OCTETS,
  TAILLE_MINIATURE_MAX_OCTETS,
  verdictDebit,
} from '../_shared/r2/message_image.ts'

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
  if ('object_key' in corps || 'cle_stockage' in corps || 'bucket' in corps || 'cle' in corps) {
    return refuser(refusDe('demande_invalide'))
  }
  const filId = typeof corps.fil_id === 'string' ? corps.fil_id.trim().toLowerCase() : ''
  const imageId = corps.image_id === undefined || corps.image_id === null
    ? null
    : typeof corps.image_id === 'string' ? corps.image_id.trim().toLowerCase() : ''
  if (!estUuid(filId) || (imageId !== null && !estUuid(imageId))) {
    return refuser(refusDe('demande_invalide'))
  }

  // C3 PHOTOS DU CHAT (03/12/2026) : les octets en secours, quand le
  // navigateur ne lit pas l'URL signee.
  if (corps.octets === true) return await secours(compte, filId, corps, requete.headers.get('origin'))

  const { data, error } = await compte.sql.rpc('message_images_a_signer', {
    p_fil_id: filId,
    p_image_id: imageId,
  })
  if (error) return refuser(refusBase(error))
  const lignes = Array.isArray(data) ? data as Record<string, unknown>[] : []
  const aSigner = lignes.some((l) => typeof l.cle === 'string')
  if (aSigner && !stockageConfigure(DOMAINE)) return refuser(refusDe('stockage_indisponible'))

  try {
    const images = await Promise.all(lignes.map(async (l) => {
      const base: Record<string, unknown> = { id: l.id, message_id: l.message_id, etat: l.etat }
      if (typeof l.cle !== 'string') return base
      const cle = cleImageValide(l.cle, filId, imageId === null)
      if (!cle) return { ...base, etat: 'supprimee' }
      const signee = await signerLecture(DOMAINE, cle, { dureeSecondes: DUREE_LECTURE_IMAGE_S })
      return {
        ...base,
        url: signee.url,
        mime: l.mime,
        expire_dans_secondes: signee.expireDansSecondes,
      }
    }))
    journaliser({ domaine: DOMAINE, operation: 'lecture', statut: 'accorde', ressource: filId })
    return json({ images })
  } catch (erreur) {
    journaliser({
      domaine: DOMAINE,
      operation: 'lecture',
      statut: 'echec',
      ressource: filId,
      classeErreur: (erreur as Error)?.name ?? 'inconnue',
    })
    return refuser(refusDe('stockage_indisponible'))
  }
})

/// C3 PHOTOS DU CHAT (03/12/2026) : `{ fil_id, octets: true, image_ids }`
/// (miniatures, 12 au plus) ou `{ fil_id, octets: true, image_id }` (image
/// complete), avec `diag` (ce que le navigateur a vu, facultatif). Memes droits
/// que la lecture des URL (`message_images_a_signer`), plus le plafond horaire
/// du compte (`message_images_octets_debit`, 300 images par heure ; 429
/// `limite_lecture` au-dela). Reponse : `{ images: [{ id, mime, octets_base64 }] }`
/// ; une image absente, retiree ou illisible n'y figure pas.
///
/// Deux sondes, dans un seul journal `images-secours sonde` :
/// - `diag` : la lecture de l'adresse PAR LE NAVIGATEUR (statut HTTP, ou classe
///   d'erreur : une erreur sans statut est un refus du navigateur, CORS ou
///   reseau) ;
/// - `statut`, `code_r2`, `cors` : la meme adresse relue PAR LE SERVEUR avec
///   l'origine du navigateur (ce que R2 repond : signature, droits, regle CORS).
///   Elle part en parallele des lectures, 5 s au plus.
async function secours(
  compte: NonNullable<Awaited<ReturnType<typeof appelantR2>>>,
  filId: string,
  corps: Record<string, unknown>,
  origine: string | null,
): Promise<Response> {
  const demande = lireDemandeOctets(corps)
  if (!demande) return refuser(refusDe('demande_invalide'))
  const { data, error } = await compte.sql.rpc('message_images_a_signer', {
    p_fil_id: filId,
    p_image_id: demande.complete ? demande.ids[0] : null,
  })
  if (error) return refuser(refusBase(error))
  const voulues = new Set(demande.ids)
  const lignes = (Array.isArray(data) ? data as Record<string, unknown>[] : [])
    .filter((l) => typeof l.id === 'string' && voulues.has(l.id) && typeof l.cle === 'string')
  if (lignes.length === 0) return json({ images: [] })
  if (!stockageConfigure(DOMAINE)) return refuser(refusDe('stockage_indisponible'))

  const debit = await compte.sql.rpc('message_images_octets_debit', { p_nombre: lignes.length })
  const verdict = debit.error ? 'panne' : verdictDebit(debit.data)
  if (verdict === 'plafond') return refuser(refusDe('limite_lecture'))
  if (verdict === 'panne') return refuser(refusDe('stockage_indisponible'))

  const debut = Date.now()
  const diag = diagNavigateur(corps.diag)
  const origineRejouee = origineSure(origine)
  const premiere = cleImageValide(lignes[0].cle, filId, !demande.complete)
  const sonde: Promise<void> = (async () => {
    if (!premiere) return
    try {
      const signee = await signerLecture(DOMAINE, premiere, { dureeSecondes: DUREE_LECTURE_IMAGE_S })
      const r = await sonderLectureSignee(signee.url, origineRejouee, codeErreurR2)
      console.log('images-secours sonde', {
        diag,
        statut: r.statut,
        code_r2: r.codeR2,
        cors: r.corsAutorise,
        type: r.typeContenu,
        origine: origineRejouee,
      })
    } catch (e) {
      console.log('images-secours sonde', {
        diag,
        sonde_serveur: (e as Error)?.name ?? 'inconnue',
        origine: origineRejouee,
      })
    }
  })()

  try {
    const max = demande.complete ? TAILLE_IMAGE_MAX_OCTETS : TAILLE_MINIATURE_MAX_OCTETS
    const images = (await Promise.all(lignes.map(async (l) => {
      const cle = cleImageValide(l.cle, filId, !demande.complete)
      if (!cle) return null
      // Une image illisible ou trop lourde ne prive pas les autres du lot.
      const objet = await lireObjetBorne(DOMAINE, cle, max).catch(() => null)
      if (!objet || objet.octets.length === 0) return null
      return { id: l.id, mime: l.mime, octets_base64: enBase64(objet.octets) }
    }))).filter((x) => x !== null)
    await sonde
    journaliser({
      domaine: DOMAINE,
      operation: 'lecture',
      statut: 'accorde',
      ressource: filId,
      dureeMs: Date.now() - debut,
    })
    return json({ images })
  } catch (erreur) {
    await sonde
    journaliser({
      domaine: DOMAINE,
      operation: 'lecture',
      statut: 'echec',
      ressource: filId,
      classeErreur: (erreur as Error)?.name ?? 'inconnue',
    })
    return refuser(refusDe('stockage_indisponible'))
  }
}
