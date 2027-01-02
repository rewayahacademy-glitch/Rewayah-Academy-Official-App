// FERMETURE-SALLE (directeur, 11/11/2026, D-018) : ce que la base sait de la
// seance d'une salle LiveKit.
//
// Lectures seules, sous la cle de service (ces tables n'ont aucune policy :
// « personne, sauf la cle de service », migration 0010). Rien n'est rendu a
// un appelant : ces valeurs ne servent qu'a decider de fermer ou non une
// salle (`fermeture_salle.ts`).
//
// Aucune migration : les tables et le reglage existent deja
// (`session_video_route`, `sessions`, `app_config.grace_after_end_minutes`,
// le meme reglage que la porte d'entree de `autoriser_jeton_video`).
//
// **Une lecture qui echoue ne ferme jamais rien** : elle rend `null` ou une
// liste vide, et la salle reste comme elle est.

import type { SupabaseClient } from 'jsr:@supabase/supabase-js@2'
import {
  lireDepassement,
  lireSallesASurveiller,
  lireSeance,
  type SalleASurveiller,
  type SeanceVue,
} from './fermeture_salle.ts'
import { type Fournisseur, type RouteSalle, sortirAnciensEnseignants, sortirDeLaSalle } from './livekit.ts'
import { profilDeLIdentite } from './publication_differee.ts'
import { type BilanVisites, faireSortirVisites } from './visites_hors_regle.ts'

/// Le depassement autorise apres la fin prevue (`grace_after_end_minutes`),
/// en minutes. Illisible : la valeur par defaut de la base (15).
export async function depassementAutorise(service: SupabaseClient): Promise<number> {
  try {
    const { data, error } = await service
      .from('app_config')
      .select('value')
      .eq('key', 'grace_after_end_minutes')
      .maybeSingle()
    if (error) {
      console.error('depassement autorise illisible', { erreur: error.message })
      return lireDepassement(undefined)
    }
    return lireDepassement(data?.value)
  } catch (e) {
    console.error('depassement autorise en echec', { erreur: (e as Error).message })
    return lireDepassement(undefined)
  }
}

/// La salle d'une seance et ce que la base sait d'elle, par le nom de la
/// salle LiveKit ([salle]) ou par la seance ([seanceId]). `route` est `null`
/// si aucune salle n'a ete ouverte ; `seance` est `null` si elle ne se lit
/// pas.
export async function seanceDeLaSalle(
  service: SupabaseClient,
  cle: { salle: string } | { seanceId: string },
): Promise<{ route: RouteSalle | null; seance: SeanceVue | null }> {
  try {
    const requete = service
      .from('session_video_route')
      .select('provider, ws_url, room_name, sessions!inner(status, session_type, ended_at, deleted_at)')
    const { data, error } = await ('salle' in cle
      ? requete.eq('room_name', cle.salle)
      : requete.eq('session_id', cle.seanceId)).maybeSingle()
    if (error || !data) {
      if (error) console.error('seance de la salle illisible', { erreur: error.message })
      return { route: null, seance: null }
    }
    const l = data as Record<string, unknown>
    const route = typeof l.ws_url === 'string' && l.ws_url !== '' &&
        typeof l.room_name === 'string' && l.room_name !== '' &&
        (l.provider === 'cloud' || l.provider === 'self_hosted')
      ? { provider: l.provider as Fournisseur, ws_url: l.ws_url, room_name: l.room_name }
      : null
    const seance = lireSeance(
      Array.isArray(l.sessions) ? l.sessions[0] : l.sessions,
      await depassementAutorise(service),
    )
    return { route, seance }
  } catch (e) {
    console.error('seance de la salle en echec', { erreur: (e as Error).message })
    return { route: null, seance: null }
  }
}

/// Les heures pendant lesquelles une salle peut encore etre ouverte apres la
/// fin prevue de sa seance : au-dela, la tache planifiee ne la cherche plus.
const HEURES_APRES_LA_FIN = 12

/// Les salles que la tache planifiee doit examiner : celles des seances dont
/// la fin prevue n'est pas passee depuis plus de douze heures et dont la
/// porte a pu s'ouvrir (debut dans moins d'une heure). Les seances a venir
/// plus tard et les vieilles seances n'ont personne en salle.
export async function sallesASurveiller(
  service: SupabaseClient,
  maintenantMs = Date.now(),
): Promise<SalleASurveiller[]> {
  try {
    const { data, error } = await service
      .from('session_video_route')
      .select('provider, ws_url, room_name, sessions!inner(status, session_type, started_at, ended_at, deleted_at)')
      .gte('sessions.ended_at', new Date(maintenantMs - HEURES_APRES_LA_FIN * 3_600_000).toISOString())
      .lte('sessions.started_at', new Date(maintenantMs + 3_600_000).toISOString())
      .limit(1000)
    if (error) {
      console.error('salles a surveiller illisibles', { erreur: error.message })
      return []
    }
    return lireSallesASurveiller(data, await depassementAutorise(service))
  } catch (e) {
    console.error('salles a surveiller en echec', { erreur: (e as Error).message })
    return []
  }
}

/// FERMETURE-15 (directeur, 03/12/2026) : avant de fermer une salle, le
/// serveur inscrit la fin de la presence de chacun (`annoncer_fermeture_salle`,
/// source `server`), sur le modele de « Quitter » (`quitter_salle`, source
/// `user_action`). Sans elle, le webhook de sortie de chaque participant
/// noterait toute la classe « deconnectee ». Les minutes de presence ne
/// changent pas : elles sont bornees a la fin prevue (`presence_temps_reel`).
///
/// Rend une fonction a passer a `tenirFermeture` ; une erreur remonte a
/// l'appelant, qui la consigne et ferme quand meme.
export function annonceurDeFermeture(
  service: SupabaseClient,
): (salle: string, identites: string[]) => Promise<void> {
  return async (salle: string, identites: string[]) => {
    // Revue finale du 04/12 (point 8) : les identites que LiveKit voit dans
    // la salle (l'identite EST le profile_id) ; la base ignore celles qui ne
    // sont pas des profils.
    const { error } = await service.rpc('annoncer_fermeture_salle', {
      p_room_name: salle,
      p_identites: identites.map((i) => profilDeLIdentite(i) ?? i),
    })
    if (error) throw new Error(error.message)
  }
}

/// VISITE-REGLE-FEMMES (02/01/2027) : fait sortir les visiteurs invisibles que la
/// regle n'autorise plus, d'un cours ou ([seanceId] absent) de toutes les salles
/// ouvertes. Ne leve jamais ; un echec est consigne.
export function sortirVisitesHorsRegle(
  service: SupabaseClient,
  seanceId?: string,
): Promise<BilanVisites> {
  return faireSortirVisites({
    lire: async () => {
      const { data, error } = await service.rpc('visites_hors_regle', { p_session_id: seanceId ?? null })
      if (error) throw new Error(error.message)
      return data
    },
    sortir: sortirDeLaSalle,
    consigner: (message, detail) => console.error(message, { seance: seanceId ?? 'toutes', ...detail }),
  })
}

/// COURS EN DIRECT (directeur, 01/01/2027) : la salle suit la decision de la
/// direction. La base dit a qui elle a confie ce cours (`enseignant_du_cours`,
/// `null` sans decision de la direction : rien n'est touche) ; celui qui le
/// tenait avant sort de la salle. Rejouable : sans ancien, rien ne se passe.
/// D'abord, et meme sans decision de la direction (un enseignant prend le cours
/// de lui-meme) : les visiteurs invisibles que la regle n'autorise plus.
export async function suivreLaDecision(
  service: SupabaseClient,
  seanceId: string,
  route: RouteSalle,
): Promise<string[]> {
  await sortirVisitesHorsRegle(service, seanceId)
  const { data, error } = await service.rpc('enseignant_du_cours', { p_session_id: seanceId })
  if (error) throw new Error(error.message)
  return typeof data === 'string' ? await sortirAnciensEnseignants(route, data) : []
}

/// P6-MICRO-PAUSE : la pause de la seance dure-t-elle ? Lue en base
/// (`pause_seance_en_cours`, cle de service seule).
///
/// **`null` quand la base ne repond pas** : l'appelant qui rend ou retire des
/// droits ne bascule pas a l'aveugle ; l'appelant qui signe un jeton ou
/// reagit a un webhook tient `null` pour « pas de pause » (la classe parle,
/// comme pour la presence de l'enseignant) et le journal le dit.
export async function pauseEnCours(
  service: SupabaseClient,
  seanceId: string,
): Promise<boolean | null> {
  try {
    const { data, error } = await service.rpc('pause_seance_en_cours', { p_seance_id: seanceId })
    if (error) {
      console.error('etat de la pause illisible', { seanceId, erreur: error.message })
      return null
    }
    return data === true
  } catch (e) {
    console.error('etat de la pause en echec', { seanceId, erreur: (e as Error).message })
    return null
  }
}

/// P6-MICRO-PAUSE : comme [pauseEnCours], par le nom de la salle LiveKit (le
/// webhook ne connait que lui).
export async function pauseEnCoursDeLaSalle(
  service: SupabaseClient,
  salle: string,
): Promise<boolean | null> {
  try {
    const { data, error } = await service
      .from('session_video_route')
      .select('session_id')
      .eq('room_name', salle)
      .maybeSingle()
    if (error) {
      console.error('seance de la salle illisible (pause)', { erreur: error.message })
      return null
    }
    const id = (data as { session_id?: unknown } | null)?.session_id
    return typeof id === 'string' ? await pauseEnCours(service, id) : false
  } catch (e) {
    console.error('pause de la salle en echec', { erreur: (e as Error).message })
    return null
  }
}
