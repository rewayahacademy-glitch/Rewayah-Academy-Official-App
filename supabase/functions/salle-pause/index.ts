// P6-MICRO-PAUSE (12/12/2026) : la pause de la salle ferme les micros des
// eleves chez LiveKit, et les rend a la reprise.
//
//   { session_id }  ->  { en_pause, fermes, rendus, echecs }
//
// L'enseignant appelle cette fonction apres avoir demarre ou termine la pause
// (`pause_seance_demarrer` / `pause_seance_terminer`). Elle ne recoit **pas**
// l'etat de la pause : elle le relit en base (`pause_seance_en_cours`), comme
// `create-room-token` relit les droits. Le corps ne decide donc rien : un
// appel en trop ou en retard donne le meme resultat que l'appel juste.
//
// Porte : la meme que la salle (`autoriser_jeton_video`) ; seul le role qui
// conduit la seance (l'enseignant effectif, remplacant compris) passe. Aucun
// jeton n'est signe ici.
//
// Le reste de la regle vit ailleurs et tient sans cette fonction : un eleve
// qui entre pendant la pause recoit un jeton sans droit de publier
// (`create-room-token`), et chaque entree ou sortie relue par le webhook ferme
// ce qui serait reste ouvert (`livekit-webhook`). Tout passe par
// `retablirPublication(route, undefined, enPause)`.

import { appelant, clientService, enTetesCors, json, refus } from '../_shared/clients.ts'
import { retablirPublication, type RouteSalle, urlDe, videoConfiguree } from '../_shared/livekit.ts'
import { ROLE_QUI_CONDUIT } from '../_shared/publication_differee.ts'
import { pauseEnCours } from '../_shared/seance_salle.ts'

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

Deno.serve(async (requete: Request) => {
  if (requete.method === 'OPTIONS') {
    return new Response('ok', { headers: enTetesCors })
  }
  if (!videoConfiguree()) {
    return refus('video non configuree', 503)
  }
  const compte = await appelant(requete)
  if (!compte) {
    return refus('authentification requise', 401)
  }
  let corps: Record<string, unknown>
  try {
    corps = await requete.json()
  } catch {
    return refus('corps illisible')
  }
  const seance = String(corps.session_id ?? '').trim()
  if (!UUID.test(seance)) {
    return refus('demande incomplete')
  }

  const service = clientService()
  const { data, error } = await service.rpc('autoriser_jeton_video', {
    p_session_id: seance,
    p_profile_id: compte.id,
    p_ws_url_cloud: urlDe('cloud'),
    p_ws_url_self_hosted: urlDe('self_hosted'),
  })
  const conduit = !error && data !== null && (data as { role?: unknown }).role === ROLE_QUI_CONDUIT
  if (!conduit) {
    console.error('salle-pause refusee', { seance, erreur: error?.message })
    return refus('pause refusee', 403)
  }
  const route = data as unknown as RouteSalle
  if (!route.room_name || !route.ws_url) {
    return json({ en_pause: false, fermes: 0, rendus: 0, echecs: 0 })
  }

  try {
    const enPause = await pauseEnCours(service, seance)
    if (enPause === null) {
      // Etat illisible : on ne ferme ni ne rend rien a l'aveugle.
      return refus('serveur indisponible', 502)
    }
    const bilan = await retablirPublication(route, undefined, enPause)
    if (bilan.echecs.length > 0) {
      // L'enseignant doit le savoir et recommencer ; le webhook et le jeton
      // tiennent la regle entre-temps.
      return refus('serveur video indisponible', 502)
    }
    return json({
      en_pause: enPause,
      fermes: bilan.fermes?.length ?? 0,
      rendus: bilan.retablis.length,
      echecs: 0,
    })
  } catch (e) {
    console.error('salle-pause impossible', { seance, erreur: (e as Error).message })
    return refus('serveur video indisponible', 502)
  }
})
