// Google Traduction pour les ANNONCES de l'application seulement (la cloche ; ANNONCES-SERVEUR, decision du
// directeur du 21/11/2026, DECISION-ANNONCES-NOTIFS-2026-11-21.md, regle 6).
//
// COURRIELS-SANS-GOOGLE (directeur, 11/12/2026 : « Pour les emails, on doit desactiver Google Traduction parce que
// ca coute trop cher ») : plus AUCUN courriel ne passe par ici. Ce fichier vivait dans `_shared/courriel/` ; il en
// est sorti pour qu'aucun module des courriels ne puisse plus l'importer (garde : `courriel/sans_google_test.ts`).
// Il ne sert plus qu'a `traduire_annonces.ts`, qui traduit le titre et le texte d'une annonce affichee dans
// l'application. Sans le secret `GOOGLE_TRADUCTION_CLE`, aucun appel ne part : l'annonce reste dans sa langue
// d'ecriture (le lecteur recoit l'original, jamais un vide).
//
// Les passages en ecriture arabe d'un texte qui n'est pas traduit vers l'arabe (versets, invocations, noms) sont
// proteges : jamais traduits automatiquement (competence mots-rewayah, §6). Le nom de la marque (« Rewayah
// Academy », « Rewayah ») est protege de meme, vers toutes les langues.

const API = 'https://translation.googleapis.com/language/translate/v2'
const ARABE = /[؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿][؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿\sً-ٰٟ]*/g

const MARQUE = /Rewayah(?: Academy)?/g
const proteger = (m: string) => `<span translate="no" class="notranslate">${m}</span>`

export function versHtml(t: string, protegerArabe: boolean): string {
  const e = t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/\n/g, '<br>')
  const marque = e.replace(MARQUE, proteger)
  return protegerArabe ? marque.replace(ARABE, proteger) : marque
}

export function depuisHtml(h: string): string {
  return h.replace(/<span translate="no" class="notranslate">(.*?)<\/span>/gs, '$1')
    .replace(/<br\s*\/?>/gi, '\n').replace(/&#39;/g, "'").replace(/&quot;/g, '"')
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&')
}

export type Traducteur = (textes: string[], source: string, cible: string) => Promise<string[]>

/// Vrai quand les passages en arabe sont a proteger : ni le texte ni sa traduction ne sont en arabe.
export const protegerArabe = (source: string, cible: string): boolean => cible !== 'ar' && source !== 'ar'

/// Rend la langue d'ecriture d'un texte (code ISO 639-1, `fr`, `en`, `ar`...).
export type Detecteur = (texte: string) => Promise<string>

/// Le detecteur Google (meme cle). Une erreur remonte : la traduction est rejouee plus tard.
export const detecteurGoogle: Detecteur = async (texte) => {
  const cle = Deno.env.get('GOOGLE_TRADUCTION_CLE')
  if (!cle) throw new Error('configuration absente : GOOGLE_TRADUCTION_CLE')
  const r = await fetch(`${API}/detect?key=${encodeURIComponent(cle)}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ q: [texte] }),
  })
  if (!r.ok) throw new Error(`detection ${r.status}`)
  const corps = await r.json()
  const langue = corps?.data?.detections?.[0]?.[0]?.language
  if (typeof langue !== 'string' || langue === '' || langue === 'und') throw new Error('langue non detectee')
  return langue.toLowerCase().split('-')[0]
}

/// Le traducteur Google. Une erreur remonte : l'envoi est rejoue plus tard
/// (5 essais), jamais parti dans une autre langue que celle du destinataire.
export const traducteurGoogle: Traducteur = async (textes, source, cible) => {
  const cle = Deno.env.get('GOOGLE_TRADUCTION_CLE')
  if (!cle) throw new Error('configuration absente : GOOGLE_TRADUCTION_CLE')
  const r = await fetch(`${API}?key=${encodeURIComponent(cle)}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    // L'arabe n'est protege que dans un texte qui n'est pas ecrit en arabe (ANNONCES-SERVEUR, 21/11/2026 :
    // une annonce ecrite en arabe se traduit vers le francais et l'anglais, sinon rien ne serait traduit).
    body: JSON.stringify({
      q: textes.map((t) => versHtml(t, protegerArabe(source, cible))), source, target: cible, format: 'html',
    }),
  })
  if (!r.ok) throw new Error(`traduction ${r.status}`)
  const corps = await r.json()
  const sortie = (corps?.data?.translations ?? []).map((x: { translatedText: string }) => depuisHtml(x.translatedText))
  if (sortie.length !== textes.length) throw new Error('traduction incomplete')
  return sortie
}
