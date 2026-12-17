// H3 (17/12/2026) : l'envoi groupe du fournisseur (Resend, `POST /emails/batch`, 100 messages au plus par appel).
// Sans dependance reseau lourde : `fetch` est injecte, les tests le simulent.
//
// Regles de l'API (documentation Resend, relevee le 17/12/2026) : l'appel est atomique cote validation (un message
// invalide fait echouer tout l'appel, reponse 4xx) ; pas de piece jointe ; la reponse `{ data: [{ id }] }` suit l'ordre
// des messages ; `Idempotency-Key` (256 caracteres au plus, valable 24 h) evite un doublon si l'appel est rejoue.
// Donc : un echec de validation (4xx) se rejoue message par message pour isoler le fautif ; un echec de serveur ou
// de reseau (5xx, coupure) laisse tous les messages en echec, a reessayer avec la MEME cle (aucun doublon).

import { type Envoi, entetes } from './entetes.ts'

export interface ResultatEnvoi {
  ok: boolean
  id?: string
  erreur?: string
}

export type Fetch = (url: string, init: RequestInit) => Promise<Response>

export const TAILLE_LOT_MAX = 100

/// Le corps d'un message, identique pour l'envoi seul et l'envoi groupe.
export function corpsResend(e: Envoi): Record<string, unknown> {
  return {
    from: `${e.deNom} <${e.de}>`,
    reply_to: e.repondreA,
    to: [e.a],
    subject: e.sujet,
    html: e.html,
    text: e.texte,
    headers: entetes(e),
  }
}

/// Empreinte stable d'un lot : les memes messages donnent la meme cle, quel que soit l'ordre.
export async function cleDuLot(envois: Envoi[]): Promise<string> {
  const ids = envois.map((e) => e.idMessage).sort().join(',')
  const h = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(ids))
  return 'lot-' + [...new Uint8Array(h)].map((b) => b.toString(16).padStart(2, '0')).join('')
}

async function envoyerSeul(e: Envoi, cle: string, f: Fetch, base: string): Promise<ResultatEnvoi> {
  try {
    const r = await f(`${base}/emails`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${cle}`, 'Content-Type': 'application/json', 'Idempotency-Key': e.idMessage },
      body: JSON.stringify(corpsResend(e)),
    })
    const corps = await r.json().catch(() => ({}))
    return r.ok
      ? { ok: true, id: corps.id }
      : { ok: false, erreur: `resend ${r.status} ${JSON.stringify(corps).slice(0, 250)}` }
  } catch (err) {
    return { ok: false, erreur: `reseau : ${String((err as Error).message ?? err).slice(0, 200)}` }
  }
}

/// Envoie les messages par lots de 100 ; rend un resultat par message, dans l'ordre. Jamais d'exception.
export async function envoyerEnLotResend(
  envois: Envoi[],
  options: { cle: string; fetch?: Fetch; base?: string },
): Promise<ResultatEnvoi[]> {
  const f = options.fetch ?? ((u, i) => fetch(u, i))
  const base = options.base ?? 'https://api.resend.com'
  const sorties: ResultatEnvoi[] = []
  for (let i = 0; i < envois.length; i += TAILLE_LOT_MAX) {
    const tranche = envois.slice(i, i + TAILLE_LOT_MAX)
    if (tranche.length === 1) {
      sorties.push(await envoyerSeul(tranche[0], options.cle, f, base))
      continue
    }
    let r: Response
    try {
      r = await f(`${base}/emails/batch`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${options.cle}`,
          'Content-Type': 'application/json',
          'Idempotency-Key': await cleDuLot(tranche),
        },
        body: JSON.stringify(tranche.map(corpsResend)),
      })
    } catch (err) {
      const erreur = `reseau : ${String((err as Error).message ?? err).slice(0, 200)}`
      for (const _ of tranche) sorties.push({ ok: false, erreur })
      continue
    }
    const corps = await r.json().catch(() => ({}))
    const data = Array.isArray(corps?.data) ? corps.data : null
    if (r.ok && data && data.length === tranche.length) {
      for (const d of data) sorties.push({ ok: true, id: d?.id })
    } else if (r.status >= 400 && r.status < 500 && r.status !== 429) {
      // Validation atomique : un message fautif fait echouer tout l'appel. On les rejoue un par un.
      for (const e of tranche) sorties.push(await envoyerSeul(e, options.cle, f, base))
    } else {
      const erreur = `resend lot ${r.status} ${JSON.stringify(corps).slice(0, 200)}`
      for (const _ of tranche) sorties.push({ ok: false, erreur })
    }
  }
  return sorties
}
