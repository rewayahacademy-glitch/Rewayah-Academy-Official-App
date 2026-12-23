// DONNEES-1223 (23/12/2026) : la logique de la fonction Edge `effacement-donnees`,
// testee sans reseau (`effacement_test.ts`).
//
// La base decide ce qui est du (`effacement_lire`, vide tant que le reglage
// `conservation.effacement_actif` est faux). Ici on retire les fichiers, puis on
// dit a la base ce qui est parti (`effacement_marquer`), qui verifie elle-meme
// que chaque fichier a quitte le coffre avant de noter la fiche. Un arret au
// milieu se reprend le lendemain : un fichier deja absent n'est pas une erreur.

/// Les seaux que cette fonction a le droit de toucher, et rien d'autre.
/// `r2` : le coffre d'identite sur R2.
export const SEAUX_EFFACABLES = ['kyc', 'avatars', 'photos_enseignants', 'r2'] as const
export type SeauEffacable = (typeof SEAUX_EFFACABLES)[number]

export const LOT_EFFACEMENT = 200
export const LOTS_EFFACEMENT_MAX = 25

export interface ObjetDu {
  /// La fiche `kyc_documents`, ou `null` pour un fichier sans fiche.
  readonly piece: string | null
  readonly seau: SeauEffacable
  readonly cle: string
}

export interface DependancesEffacement {
  lire(lot: number): Promise<unknown>
  /// Retire des fichiers d'un seau et rend les cles reellement retirees.
  retirer(seau: SeauEffacable, cles: string[]): Promise<string[]>
  /// Rend le nombre de fiches notees.
  marquer(pieces: string[], autres: number, echecs: number): Promise<number>
}

export interface BilanEffacement {
  pieces: number
  autres: number
  echecs: number
  lots: number
}

/// Lit un lot rendu par la base. Une ligne d'une autre forme, ou d'un seau
/// inconnu, arrete tout : on n'efface jamais ce qu'on ne reconnait pas.
export function lireObjetsDus(brut: unknown): ObjetDu[] {
  if (!Array.isArray(brut)) throw new Error('lot illisible')
  return brut.map((x) => {
    const o = x as Record<string, unknown>
    const seau = SEAUX_EFFACABLES.find((s) => s === o?.seau)
    const cle = o?.cle
    const piece = o?.piece ?? null
    if (!seau || typeof cle !== 'string' || !cle.includes('/') || cle.startsWith('efface/')) {
      throw new Error('objet non reconnu')
    }
    if (piece !== null && typeof piece !== 'string') throw new Error('objet non reconnu')
    return { piece, seau, cle }
  })
}

export async function effacer(dep: DependancesEffacement): Promise<BilanEffacement> {
  const bilan: BilanEffacement = { pieces: 0, autres: 0, echecs: 0, lots: 0 }
  for (let i = 0; i < LOTS_EFFACEMENT_MAX; i++) {
    const lot = lireObjetsDus(await dep.lire(LOT_EFFACEMENT))
    if (lot.length === 0) break
    bilan.lots++

    const pieces: string[] = []
    let autres = 0
    let echecs = 0
    for (const seau of SEAUX_EFFACABLES) {
      const objets = lot.filter((o) => o.seau === seau)
      if (objets.length === 0) continue
      try {
        const partis = new Set(await dep.retirer(seau, objets.map((o) => o.cle)))
        for (const o of objets) {
          // Une fiche se propose meme si le fichier etait deja absent : la base
          // tranche. Un fichier sans fiche compte seulement s'il est parti.
          if (o.piece) pieces.push(o.piece)
          else if (partis.has(o.cle)) autres++
          else echecs++
        }
      } catch {
        echecs += objets.length
      }
    }

    const notees = await dep.marquer(pieces, autres, echecs)
    bilan.pieces += notees
    bilan.autres += autres
    bilan.echecs += echecs + (pieces.length - notees)
    if (notees + autres === 0 || lot.length < LOT_EFFACEMENT) break
  }
  return bilan
}
