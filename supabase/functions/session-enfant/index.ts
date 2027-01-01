// Ouvre une session pour l'appareil d'un enfant.
//
// Trois entrees :
//
//   { reference }                                          -> ou en est la demande du QR, sans rien ouvrir
//   { code, reference?, device_fingerprint, platform }     -> premier appairage
//   { device_token }                                       -> reouverture
//
// La reference est dans l'adresse du QR, qu'une photo suffit a lire : elle ne connecte rien. Le code, lui, reste sur
// l'ecran du tuteur.
//
// Cette fonction est la seule du produit qui accepte un appel **sans session**,
// par construction : l'appareil qui presente un code n'en a pas encore.
//
// Ce qu'elle ne fait pas : elle ne rend jamais de jeton d'acces tout fait. Elle
// rend un jeton a usage unique que le client echange lui-meme, pour qu'aucun
// jeton d'acces ne transite dans un corps de reponse qu'un intermediaire
// pourrait journaliser.
//
// Sur la force brute : la base compte (`valider_code_appareil`, 20261226401300). Cinq mauvais codes ferment la demande
// d'un QR ; sans QR, les codes inconnus de tous les appareils sont comptes ensemble sur dix minutes.

import { clientService, enTetesCors, json, refus } from '../_shared/clients.ts'

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i

Deno.serve(async (requete: Request) => {
  if (requete.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetesCors })
  }

  let corps: Record<string, unknown>
  try {
    corps = await requete.json()
  } catch {
    return refus('corps illisible')
  }

  const service = clientService()

  const reference = typeof corps.reference === 'string' && UUID.test(corps.reference) ? corps.reference : null
  let profilId: string | null = null
  let jetonAppareil: string | null = null

  if (typeof corps.code === 'string' && corps.code.trim() !== '') {
    const empreinte = String(corps.device_fingerprint ?? '').trim()
    const plateforme = String(corps.platform ?? '').trim()
    if (!empreinte || !['windows', 'android', 'ios', 'web'].includes(plateforme)) {
      return refus('appareil non decrit')
    }

    const { data, error } = await service.rpc('valider_code_appareil', {
      p_reference: reference,
      p_code: corps.code,
      p_device_fingerprint: empreinte,
      p_platform: plateforme,
    })
    if (error || !data) {
      return refus(error?.message ?? 'code refuse', 403)
    }
    if (data.refus) {
      return json(
        { error: data.refus, ...(data.restants ? { restants: data.restants } : {}) },
        data.refus === "trop d'essais" ? 429 : 403,
      )
    }
    profilId = data.profile_id
    jetonAppareil = data.device_token
  } else if (typeof corps.device_token === 'string' && corps.device_token !== '') {
    const { data, error } = await service.rpc('profil_du_jeton_appareil', {
      p_token: corps.device_token,
    })
    if (error || !data) {
      return refus(error?.message ?? 'jeton refuse', 403)
    }
    profilId = data as string
    // Le jeton ne change pas a la reouverture : il n'est rendu qu'a l'appairage.
    jetonAppareil = null
  } else if (reference) {
    const { data, error } = await service.rpc('etat_code_appareil', { p_reference: reference })
    if (error || !data) {
      return refus('etat indisponible', 500)
    }
    return json({ etat: data.etat, ...(data.prenom ? { first_name: data.prenom } : {}) })
  } else {
    return refus('ni code ni jeton')
  }

  if (!profilId) {
    return refus('profil introuvable', 403)
  }

  const { data: compte, error: erreurCompte } = await service.auth.admin.getUserById(profilId)
  if (erreurCompte || !compte.user?.email) {
    return refus('compte introuvable', 500)
  }

  const { data: lien, error: erreurLien } = await service.auth.admin.generateLink({
    type: 'magiclink',
    email: compte.user.email,
  })
  if (erreurLien || !lien.properties?.hashed_token) {
    return refus('session impossible', 500)
  }

  const { data: profil } = await service
    .from('profiles')
    .select('first_name')
    .eq('id', profilId)
    .maybeSingle()

  return json({
    profile_id: profilId,
    first_name: profil?.first_name ?? '',
    token_hash: lien.properties.hashed_token,
    ...(jetonAppareil ? { device_token: jetonAppareil } : {}),
  })
})
