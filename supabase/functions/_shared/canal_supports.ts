// CANAL-SUPPORTS (directeur, 23/12/2026) : l'argent des supports payants de la
// Bibliotheque passe par un second compte Stripe, jamais par celui des cours.
//
// Secrets (jamais dans le depot, jamais au client) :
//   STRIPE_SUPPORTS_SECRET_KEY       cle secrete du second compte
//   STRIPE_SUPPORTS_PUBLISHABLE_KEY  cle publiable du meme compte, meme mode
//   STRIPE_SUPPORTS_WEBHOOK_SECRET   secret de signature de son endpoint
//                                    (.../stripe-webhook?canal=supports)
//
// Tant qu'ils ne sont pas poses, aucun support ne se vend : la fonction repond
// « paiement indisponible ». Elle ne se rabat JAMAIS sur le compte des cours.

import { formulaireIntegrePossible } from './stripe.ts'

export interface CanalSupports {
  secret: string
  publique: string
}

/// Le compte auquel appartient une cle : Stripe l'ecrit dans la cle elle-meme
/// (`sk_live_51` puis le debut de l'identifiant du compte). Nul : forme
/// inconnue.
export function compteDeCle(cle: string | undefined): string | null {
  return /^(?:sk|rk|pk)_(?:test|live)_51([A-Za-z0-9]{12})/.exec(cle ?? '')?.[1] ?? null
}

/// Vrai quand les deux cles sont du meme compte : les deux argents se
/// melangeraient.
export function memeCompte(a: string | undefined, b: string | undefined): boolean {
  if (!a || !b) return false
  if (a === b) return true
  const compte = compteDeCle(a)
  return compte !== null && compte === compteDeCle(b)
}

/// Les cles du second compte, ou la raison pour laquelle on ne vend pas.
export function canalSupports(
  lire: (nom: string) => string | undefined = (nom) => Deno.env.get(nom),
): CanalSupports | 'absent' | 'melange' | 'incoherent' {
  const secret = lire('STRIPE_SUPPORTS_SECRET_KEY')
  const publique = lire('STRIPE_SUPPORTS_PUBLISHABLE_KEY')
  if (!secret || !publique) return 'absent'
  if (memeCompte(secret, lire('STRIPE_SECRET_KEY')) || memeCompte(publique, lire('STRIPE_PUBLISHABLE_KEY'))) {
    return 'melange'
  }
  const deuxComptes = compteDeCle(secret) !== null && compteDeCle(publique) !== null && !memeCompte(secret, publique)
  if (deuxComptes || !formulaireIntegrePossible(secret, publique)) return 'incoherent'
  return { secret, publique }
}
