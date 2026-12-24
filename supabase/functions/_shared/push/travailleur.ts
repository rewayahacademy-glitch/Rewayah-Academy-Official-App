// PUSH-1 : le travailleur qui vide la file des push. Meme porte que
// courriels-envoi (secret partage `COURRIELS_ENVOI_SECRET`, en-tete
// `x-courriels-secret`, compare en temps constant), memes lots de 20 pendant
// 40 s au plus. Ses dependances (environnement, base, fetch, horloge) sont
// injectees : `push-envoi/index.ts` ne fait que les brancher.

import { json, refus } from '../clients.ts'
import { texteDuPush } from './textes.ts'
import { type Abonnement, type CacheJetons, envoyerPush, type Fetch, lireVapid, type Vapid } from './web_push.ts'

/// Comparaison en temps constant (reprise de courriels-envoi).
export function egal(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a)
  const y = new TextEncoder().encode(b)
  let d = x.length ^ y.length
  for (let i = 0; i < Math.max(x.length, y.length); i++) d |= (x[i] ?? 0) ^ (y[i] ?? 0)
  return d === 0
}

/// Une ligne rendue par `push_reserver`.
export interface LignePush {
  id: string
  evenement: string
  portee: string | null
  langue: string | null
  nombre: number
  tag: string | null
  destination: string
  abonnements: Abonnement[]
  /// H23 (migration 20261220300000) : le jour et l'heure de la seance chez la personne, quand la notification les
  /// porte ; absent tant que la migration n'est pas installee (le texte reste alors celui d'avant).
  debut_local?: string | null
  /// H25 (migration 20261220700000) : l'heure de debut_local est celle de La Mecque, faute de fuseau enregistre.
  heure_mecque?: boolean | null
  /// H27 (migration 20261221000000) : pourquoi une seance annulee (classe_fermee, acces_suspendu, aucun_eleve, libre) ;
  /// absent tant que la migration n'est pas installee (le texte reste alors celui d'avant).
  motif_code?: string | null
  /// CHOIX-DU-COURS (migration 20261226370800) : « individuel » pour un cours individuel ; absent sinon, et tant que la
  /// migration n'est pas installee (le texte reste alors celui d'avant).
  format?: string | null
}

export interface Resultat {
  ok: boolean
  erreur: string | null
  morts: string[]
  /// Abonnements refuses par le service (401, 403) : retires cote serveur seulement si c'est sans danger.
  refuses: string[]
}

/// La charge utile en clair : { titre, texte, destination, tag }.
export function chargeUtile(l: LignePush): Uint8Array {
  const { titre, texte } = texteDuPush(l.evenement, l.portee, l.langue, l.nombre ?? 1, l.tag, l.debut_local ?? null,
    l.heure_mecque === true, l.motif_code ?? null, l.format ?? null)
  return new TextEncoder().encode(JSON.stringify({ titre, texte, destination: l.destination, tag: l.tag ?? null }))
}

/// Envoie une ligne a tous ses abonnements. ok : au moins un 2xx ; morts : les
/// 404 et 410 ; l'erreur, courte et sans donnee personnelle, quand rien n'est
/// passe.
export async function traiterLigne(
  l: LignePush, vapid: Vapid, options: { fetch?: Fetch; maintenantMs?: number; jetons?: CacheJetons } = {},
): Promise<Resultat> {
  const abonnements = Array.isArray(l.abonnements) ? l.abonnements : []
  if (abonnements.length === 0) return { ok: false, erreur: 'aucun abonnement', morts: [], refuses: [] }
  const clair = chargeUtile(l)
  let ok = false
  const morts: string[] = []
  const refuses: string[] = []
  const erreurs = new Set<string>()
  for (const a of abonnements) {
    const r = await envoyerPush(a, clair, vapid, {
      tag: l.tag, fetch: options.fetch, maintenantMs: options.maintenantMs, jetons: options.jetons,
    })
    if (r.etat === 'ok') ok = true
    else if (r.etat === 'mort') {
      morts.push(a.id)
      erreurs.add(`abonnement retire (${r.statut})`)
    } else if (r.etat === 'refuse') {
      refuses.push(a.id)
      erreurs.add(r.raison ? `http ${r.statut} ${r.raison}` : `http ${r.statut}`)
    } else erreurs.add(r.erreur)
  }
  return { ok, erreur: ok ? null : [...erreurs].join('; ').slice(0, 200), morts, refuses }
}

export interface Base {
  rpc(nom: string, args: Record<string, unknown>): PromiseLike<{ data: unknown; error: { message: string } | null }>
}

export interface Dependances {
  env: (nom: string) => string | undefined
  base: () => Base
  fetch?: Fetch
  maintenant?: () => number
  lot?: number
  dureeMs?: number
  maxParPassage?: number
}

export function creerTravailleur(dep: Dependances): (req: Request) => Promise<Response> {
  const maintenant = dep.maintenant ?? (() => Date.now())
  // H14 : un en-tete VAPID par service de push et par heure, tant que la fonction reste en memoire (Apple).
  const jetons: CacheJetons = new Map()
  return async (req) => {
    if (req.method !== 'POST') return refus('methode', 405)
    const secret = dep.env('COURRIELS_ENVOI_SECRET')
    if (!secret || !egal(req.headers.get('x-courriels-secret') ?? '', secret)) return refus('acces refuse', 401)

    // Les secrets VAPID avant toute reservation : sans eux, rien n'est consomme.
    let vapid: Vapid | null
    try {
      vapid = lireVapid(dep.env)
    } catch (e) {
      // Le detail (longueurs seulement, jamais une valeur) va au journal.
      console.error((e as Error).message)
      return refus('vapid invalide', 500)
    }
    if (!vapid) return refus('vapid absent', 500)
    // H14 : la forme du sujet, jamais sa valeur. « corrige » ou « remplace » : le secret VAPID_SUBJECT est a reposer
    // sous la forme « mailto:adresse@domaine » (sans espace ni chevrons) ou « https://rewayahacademy.com ».
    const sujet = vapid.formeSujet ?? 'tel_quel'
    if (sujet !== 'tel_quel') console.warn(`vapid : sujet ${sujet} (forme refusee par Apple), secret VAPID_SUBJECT a reposer`)

    const db = dep.base()
    const debut = maintenant()
    let envoyes = 0
    let echecs = 0
    let retires = 0

    // H3 (17/12/2026) : des lots de 50 envoyes en parallele (une diffusion de 2 000 personnes n'attend plus 2 000 envois
    // l'un derriere l'autre), 500 lignes au plus par passage ; le reste est repris au passage suivant.
    let traitees = 0
    while (maintenant() - debut < (dep.dureeMs ?? 40_000) && traitees < (dep.maxParPassage ?? 500)) {
      const { data, error } = await db.rpc('push_reserver', { p_lot: dep.lot ?? 50 })
      if (error) return refus(`reserver : ${error.message}`, 500)
      const lot = (data ?? []) as LignePush[]
      if (lot.length === 0) break
      traitees += lot.length

      const resultats = await Promise.all(lot.map(async (l): Promise<Resultat> => {
        try {
          return await traiterLigne(l, vapid, { fetch: dep.fetch, maintenantMs: maintenant(), jetons })
        } catch (e) {
          return { ok: false, erreur: String((e as Error).message ?? e).slice(0, 200), morts: [], refuses: [] }
        }
      }))
      for (let i = 0; i < lot.length; i++) {
        const l = lot[i]
        const r = resultats[i]
        r.ok ? envoyes++ : echecs++
        retires += r.morts.length
        const { error: e2 } = await db.rpc('push_consigner', {
          p_id: l.id, p_ok: r.ok, p_erreur: r.erreur, p_abonnements_morts: r.morts,
        })
        if (e2) console.error(`consigner ${l.id} : ${e2.message}`)
        if (r.refuses.length > 0) {
          const { data: n, error: e3 } = await db.rpc('push_consigner_refus', {
            p_id: l.id, p_abonnements_refuses: r.refuses, p_ok: r.ok,
          })
          if (e3) console.error(`refus ${l.id} : ${e3.message}`)
          else retires += typeof n === 'number' ? n : 0
        }
      }
    }
    return json({ envoyes, echecs, abonnements_retires: retires, sujet })
  }
}
