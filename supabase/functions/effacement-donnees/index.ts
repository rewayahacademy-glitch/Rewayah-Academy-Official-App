// DONNEES-1223 (23/12/2026) : retire les fichiers dont la duree de conservation
// est passee (pieces d'identite, depots jamais termines, fichiers d'un compte
// efface). Appelee UNE FOIS PAR JOUR, la nuit, par la tache pg_cron
// `effacement-donnees` (migration 20261226200000), seulement quand la direction a
// active l'effacement. Meme porte que message-images-purge : le secret partage
// COURRIELS_ENVOI_SECRET, en-tete `x-courriels-secret`, compare en temps constant.
//
// La regle vit en base, la logique dans `_shared/r2/effacement.ts`. Les fichiers
// partent par l'API Storage : effacer la ligne en SQL laisserait le fichier.
// Aucune cle de fichier n'est journalisee : elle porte l'identifiant du compte.

import { clientService, json, refus } from '../_shared/clients.ts'
import { porteOuverte } from '../_shared/coupure_observation.ts'
import { verifierCle } from '../_shared/r2/cles.ts'
import { stockageConfigure } from '../_shared/r2/domaines.ts'
import { effacer } from '../_shared/r2/effacement.ts'
import { supprimerObjet } from '../_shared/r2/signature.ts'

Deno.serve(async (requete: Request) => {
  if (requete.method !== 'POST') return refus('methode', 405)
  if (!porteOuverte(requete.headers.get('x-courriels-secret'), Deno.env.get('COURRIELS_ENVOI_SECRET'))) {
    return refus('acces refuse', 401)
  }
  let passage: unknown
  try {
    passage = ((await requete.json()) as Record<string, unknown>).passage
  } catch {
    return refus('corps illisible')
  }
  if (typeof passage !== 'number' || !Number.isSafeInteger(passage)) return refus('passage non precise')

  const base = clientService()
  try {
    const bilan = await effacer({
      lire: async (lot) => {
        const { data, error } = await base.rpc('effacement_lire', { p_lot: lot })
        if (error) throw new Error('lecture du lot impossible')
        return data
      },
      retirer: async (seau, cles) => {
        if (seau === 'r2') {
          if (!stockageConfigure('pieceIdentite')) throw new Error('coffre non configure')
          for (const cle of cles) await supprimerObjet('pieceIdentite', verifierCle('pieceIdentite', cle))
          return cles
        }
        const { data, error } = await base.storage.from(seau).remove(cles)
        if (error) throw new Error('retrait impossible')
        return (data ?? []).map((f) => f.name)
      },
      marquer: async (pieces, autres, echecs) => {
        const { data, error } = await base.rpc('effacement_marquer', {
          p_passage: passage,
          p_pieces: pieces,
          p_autres: autres,
          p_echecs: echecs,
        })
        if (error) throw new Error('marquage impossible')
        return data as number
      },
    })
    console.log('effacement', bilan)
    return json(bilan)
  } catch (erreur) {
    console.error('effacement impossible', { motif: (erreur as Error)?.message ?? 'inconnu' })
    return refus('effacement impossible', 500)
  }
})
