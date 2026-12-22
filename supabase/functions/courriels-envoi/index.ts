// COURRIELS-1 : vide la file des e-mails. Appelee chaque minute par pg_cron
// (migration 20261023120000), ou a la main par la direction apres un envoi
// manuel. Ouverte sans JWT (config.toml) : la porte est le secret partage
// `COURRIELS_ENVOI_SECRET`, en en-tete `x-courriels-secret`, compare en temps
// constant. La cle de service ne sert qu'aux deux RPC du travailleur.
//
// COURRIELS-SANS-GOOGLE et ANNONCES-SANS-GOOGLE (directeur, 11/12/2026) : plus rien n'est traduit par Google, ni
// les courriels ni les annonces de l'application. Ce travailleur n'importe aucun traducteur ; garde :
// `_shared/courriel/sans_google_test.ts`.

import { clientService, json, refus } from '../_shared/clients.ts'
import { composer } from '../_shared/courriel/gabarit.ts'
import { rendre } from '../_shared/courriel/modeles.ts'
import { porteLiberationReelle, preparerAdresseInvitee } from '../_shared/invitation/liberer_adresse.ts'
import { type Envoi, envoyerLot, lienUnClic } from '../_shared/courriel/transport.ts'

function egal(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a)
  const y = new TextEncoder().encode(b)
  let d = x.length ^ y.length
  for (let i = 0; i < Math.max(x.length, y.length); i++) d |= (x[i] ?? 0) ^ (y[i] ?? 0)
  return d === 0
}

/// Le numero WhatsApp n'est au pied que des courriels des familles et des enseignants admis (directeur, 22/12/2026 :
/// « non les candidats actuels, sinon ce sera du spam »). « inscription », « compte » et « direction » en atteignent.
const AVEC_WHATSAPP = new Set(['classes', 'facturation'])

interface Ligne {
  id: string
  modele: string
  categorie: string
  a: string
  donnees: Record<string, unknown>
  de: string
  de_nom: string
  repondre_a: string
  essentielle: boolean
  langue?: string
  droite_a_gauche?: boolean
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return refus('methode', 405)
  const secret = Deno.env.get('COURRIELS_ENVOI_SECRET')
  if (!secret || !egal(req.headers.get('x-courriels-secret') ?? '', secret)) return refus('acces refuse', 401)

  const db = clientService()
  const liberation = porteLiberationReelle(db)
  const urlDesinscription = `${Deno.env.get('SUPABASE_URL')}/functions/v1/courriel-desinscription`
  const debut = Date.now()
  let envoyes = 0
  let echecs = 0

  // Des lots tant qu'il en reste, sans depasser 40 s (la fonction en a 150). H3 (17/12/2026) : avec Resend, jusqu'a
  // 100 messages par appel de l'API d'envoi groupe (une diffusion de 800 personnes = 8 appels, pas 800) ; avec les
  // autres transports, 20 a la fois comme avant.
  const taille = (Deno.env.get('COURRIEL_TRANSPORT') ?? 'smtp') === 'resend' ? 100 : 20
  while (Date.now() - debut < 40_000) {
    const { data, error } = await db.rpc('courriels_reserver', { p_lot: taille })
    if (error) return refus(`reserver : ${error.message}`, 500)
    const lot = (data ?? []) as Ligne[]
    if (lot.length === 0) break

    // 1. La preparation de chaque ligne (adresse invitee, rendu dans la langue) : un echec n'arrete pas les autres.
    const pretes: { ligne: Ligne; envoi: Envoi }[] = []
    const resultats = new Map<string, { ok: boolean; id?: string; erreur?: string }>()
    for (const l of lot) {
      try {
        // ADRESSE-LIBEREE (14/11/2026) : pour toute invitation d'equipe ou de candidat
        // valide, l'ancienne adresse d'un compte supprime est liberee et le compte
        // neuf (sans profil) cree AVANT l'envoi : Google, lien et code marchent tous.
        // Si l'adresse tient encore, le courriel ne part pas (ligne a reessayer).
        // PE-A1 : le compte neuf recoit la langue du courriel (lien de connexion dans cette langue).
        if ((await preparerAdresseInvitee(l.modele, l.donnees, l.a, liberation, l.langue)) === 'echec') {
          throw new Error('adresse invitee non preparee')
        }
        // COURRIELS-SANS-GOOGLE (11/12/2026) : un modele part dans la langue du destinataire (sinon l'anglais, puis
        // le francais) ; un texte ecrit par une personne part dans sa langue d'ecriture, cadre dans celle du
        // destinataire. Rien n'est traduit.
        const langue = l.langue ?? 'fr'
        const c = rendre({ modele: l.modele, categorie: l.categorie, donnees: l.donnees, essentielle: l.essentielle }, langue).contenu
        const { html, texte } = composer({ ...c, whatsapp: AVEC_WHATSAPP.has(l.categorie) })
        const jeton = typeof l.donnees.jeton_desinscription === 'string' ? l.donnees.jeton_desinscription : null
        pretes.push({
          ligne: l,
          envoi: {
            de: l.de, deNom: l.de_nom, repondreA: l.repondre_a, a: l.a,
            sujet: c.sujet, html, texte, idMessage: l.id,
            desinscriptionUnClic: lienUnClic({
              lettre: c.lettre, essentielle: l.essentielle, jeton, base: urlDesinscription,
            }),
          },
        })
      } catch (e) {
        resultats.set(l.id, { ok: false, erreur: String((e as Error).message ?? e) })
      }
    }

    // 2. L'envoi, groupe quand le transport le permet.
    if (pretes.length > 0) {
      let sorties: { ok: boolean; id?: string; erreur?: string }[]
      try {
        sorties = await envoyerLot(pretes.map((p) => p.envoi))
      } catch (e) {
        const erreur = String((e as Error).message ?? e)
        sorties = pretes.map(() => ({ ok: false, erreur }))
      }
      pretes.forEach((p, i) => resultats.set(p.ligne.id, sorties[i] ?? { ok: false, erreur: 'resultat absent' }))
    }

    // 3. Le compte rendu de chaque ligne.
    for (const l of lot) {
      const r = resultats.get(l.id) ?? { ok: false, erreur: 'resultat absent' }
      r.ok ? envoyes++ : echecs++
      const { error: e2 } = await db.rpc('courriel_consigner', {
        p_id: l.id, p_ok: r.ok, p_fournisseur_id: r.id ?? null, p_erreur: r.erreur ?? null,
      })
      if (e2) console.error(`consigner ${l.id} : ${e2.message}`)
    }
  }
  return json({ envoyes, echecs })
})
