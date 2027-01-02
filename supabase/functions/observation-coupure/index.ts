// Lot O1 (02/11/2026) : coupe, cote serveur, les visites d'observation
// echues. Appelee chaque minute par pg_cron (tache `observation-coupure`,
// migration 20261105500000), sur le modele de `courriels-envoi`. Ouverte sans
// JWT (config.toml) : la porte est le secret partage
// `OBSERVATION_COUPURE_SECRET`, en en-tete `x-observation-secret`, compare en
// temps constant. Sans ce secret, tout est refuse.
//
// 1. `couper_visites_observation_echues()` clot en base chaque visite de
//    tuteur dont la duree permise par la politique est atteinte, et rend la
//    route LiveKit des coupures recentes.
// 2. Chaque participant est retire de sa salle (`removeParticipant`) : un
//    jeton expire n'ejecte pas un participant deja connecte. Un participant
//    deja parti n'est pas une erreur.
//
// FERMETURE-SALLE (directeur, 11/11/2026, seconde moitie de SEC-1, journal
// D-018) : le meme passage tient aussi la regle des salles, CHAQUE FOIS QUE
// CETTE FONCTION EST APPELEE. C'est la voie qui ne depend de la bonne foi
// d'aucun client.
//
// FERMETURE-15 (directeur, 03/12/2026) : la tache planifiee appelle cette
// fonction chaque minute tant qu'un cours d'une classe peut avoir sa salle
// ouverte (`private.fermeture_salles_a_passer`, migration
// 20261210215000), et plus seulement quand un tuteur observe une seance
// (clause d'origine de la migration 20261105500000, lignes 266 a 279). La
// salle d'un cours est fermee a la fin prevue plus le depassement autorise,
// meme avec l'enseignant : la seconde voie, `verifier_salle` (application),
// le fait a la seconde ; ce passage-ci au plus une minute apres.
// Avant cette migration, ce passage n'a lieu qu'avec un tuteur en
// observation.
//
// 3. Les salles ouvertes chez LiveKit sont relues une a une
//    (`_shared/fermeture_salle.ts`) : enseignant parti depuis le delai de
//    grace, les micros des eleves sont fermes ; seance finie et enseignant
//    parti, la salle est fermee pour tous.
//
// 4. VISITE-REGLE-FEMMES (02/01/2027) : les visiteurs invisibles que la regle
//    n'autorise plus (un cours passe a une enseignante) sortent ici si le geste
//    de la direction ou l'entree de l'enseignante ne les a pas fait sortir.
//
// Ces travaux sont independants : l'echec de l'un n'empeche pas l'autre,
// et la reponse garde le statut des visites (c'est lui que la tache lit).

import { clientService, json, refus } from '../_shared/clients.ts'
import { estAbsent, lireSorties, porteOuverte } from '../_shared/coupure_observation.ts'
import {
  appliquerGeste,
  type BilanSurveillance,
  surveillerSalles,
  urlDe,
  videoConfiguree,
} from '../_shared/livekit.ts'
import { annonceurDeFermeture, sallesASurveiller, sortirVisitesHorsRegle } from '../_shared/seance_salle.ts'

Deno.serve(async (req) => {
  if (req.method !== 'POST') return refus('methode', 405)
  if (!porteOuverte(req.headers.get('x-observation-secret'), Deno.env.get('OBSERVATION_COUPURE_SECRET'))) {
    return refus('acces refuse', 401)
  }

  const db = clientService()
  const [visites, salles, hors_regle] = await Promise.all([
    couperVisites(db),
    surveiller(db),
    videoConfiguree() ? sortirVisitesHorsRegle(db) : null,
  ])
  return json({ ...visites.corps, salles, hors_regle }, visites.statut)
})

/// Les visites d'observation echues (lot O1) : inchange, seulement range
/// dans une fonction pour que la surveillance des salles tourne a cote.
async function couperVisites(
  db: ReturnType<typeof clientService>,
): Promise<{ statut: number; corps: Record<string, unknown> }> {
  const { data, error } = await db.rpc('couper_visites_observation_echues', {
    p_ws_url_cloud: urlDe('cloud'),
    p_ws_url_self_hosted: urlDe('self_hosted'),
  })
  if (error) return { statut: 500, corps: { error: `coupure : ${error.message}` } }

  const sorties = lireSorties(data)
  if (sorties.length > 0 && !videoConfiguree()) {
    // Les visites sont closes en base ; seule la sortie LiveKit manque.
    return { statut: 503, corps: { error: 'video non configuree' } }
  }

  let sortis = 0
  let absents = 0
  const echecs: string[] = []
  for (const s of sorties) {
    try {
      if (await appliquerGeste(s, 'faire_sortir')) sortis++
      else absents++
    } catch (e) {
      const message = String((e as Error).message)
      if (estAbsent(message)) {
        absents++
      } else {
        console.error('sortie impossible', { visite: s.visite_id, erreur: message })
        echecs.push(s.visite_id)
      }
    }
  }
  return { statut: 200, corps: { coupures: sorties.length, sortis, absents, echecs: echecs.length } }
}

/// FERMETURE-SALLE : le passage sur les salles ouvertes. Jamais une erreur
/// pour l'appelant : ce qui ne passe pas est consigne, et le passage de la
/// minute suivante recommence.
async function surveiller(
  db: ReturnType<typeof clientService>,
): Promise<BilanSurveillance | null> {
  if (!videoConfiguree()) return null
  try {
    return await surveillerSalles(await sallesASurveiller(db), Date.now(), annonceurDeFermeture(db))
  } catch (e) {
    console.error('surveillance des salles en echec', { erreur: (e as Error).message })
    return null
  }
}
