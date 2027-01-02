// VISITE-REGLE-FEMMES (02/01/2027) : le cours d'une enseignante n'est visite
// sans etre vu que par une femme (regle A7). Quand un cours change de main, la
// base dit quels visiteurs invisibles doivent sortir (`visites_hors_regle`,
// migration 20261227100110) ; ici, on les fait sortir.
//
// Logique pure, testee sans reseau (`visites_hors_regle_test.ts`) : les appels a
// la base et a LiveKit sont donnes par l'appelant.
//
// **Rien n'est decide ici, et rien ne se tait** : chaque echec est reessaye, puis
// consigne ; la tache de chaque minute (`observation-coupure`) recommence tant que
// le cours dure.

import { lireSorties, type SortieObservation } from './coupure_observation.ts'

/// Ce que le passage a fait.
export interface BilanVisites {
  /// Sortis de la salle a l'instant.
  sortis: number
  /// Deja partis : rien a faire.
  absents: number
  /// Encore dans la salle, peut-etre : l'echec est consigne.
  echecs: number
}

/// Les acces du passage.
export interface AccesVisites {
  /// Lit qui doit sortir ; leve quand la base ne repond pas.
  lire: () => Promise<unknown>
  /// Fait sortir ; `false` quand la personne n'est plus la.
  sortir: (sortie: SortieObservation) => Promise<boolean>
  /// Consigne un echec.
  consigner: (message: string, detail: Record<string, unknown>) => void
  /// Attend entre deux essais.
  attendre?: (ms: number) => Promise<void>
}

/// Les essais, et l'attente entre deux. Peu et court : l'enseignante qui entre
/// attend la fin de ce passage.
export const ESSAIS = 2
export const PAUSE_MS = 300

const attendreVraiment = (ms: number) => new Promise<void>((fini) => setTimeout(fini, ms))

async function essayer<T>(faire: () => Promise<T>, attendre: (ms: number) => Promise<void>): Promise<T> {
  for (let n = 1;; n++) {
    try {
      return await faire()
    } catch (e) {
      if (n >= ESSAIS) throw e
      await attendre(PAUSE_MS)
    }
  }
}

/// Fait sortir chaque visiteur que la regle n'autorise plus. Ne leve jamais : ni
/// l'entree d'un enseignant, ni le geste de la direction n'en dependent.
export async function faireSortirVisites(acces: AccesVisites): Promise<BilanVisites> {
  const attendre = acces.attendre ?? attendreVraiment
  const bilan: BilanVisites = { sortis: 0, absents: 0, echecs: 0 }
  let sorties: SortieObservation[]
  try {
    const lu = await essayer(acces.lire, attendre)
    sorties = lireSorties(lu)
    const illisibles = (Array.isArray(lu) ? lu.length : 1) - sorties.length
    if (illisibles > 0) {
      bilan.echecs += illisibles
      acces.consigner('visites hors regle : reponse illisible', { illisibles })
    }
  } catch (e) {
    bilan.echecs++
    acces.consigner('visites hors regle : lecture impossible', { erreur: (e as Error).message })
    return bilan
  }
  // L'une n'attend pas l'autre : un serveur lent ne garde personne dans la salle.
  await Promise.all(sorties.map(async (s) => {
    try {
      if (await essayer(() => acces.sortir(s), attendre)) bilan.sortis++
      else bilan.absents++
    } catch (e) {
      bilan.echecs++
      acces.consigner('visite hors regle : sortie impossible', {
        visite: s.visite_id,
        erreur: (e as Error).message,
      })
    }
  }))
  return bilan
}
