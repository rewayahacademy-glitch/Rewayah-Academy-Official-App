// PUSH-1 : chiffrement (RFC 8291, vecteur de l'annexe A compris), VAPID
// (RFC 8292), envoi avec un fetch simule, textes et porte du travailleur.
// Aucun appel reseau.

import { assert, assertEquals, assertMatch, assertNotEquals } from 'jsr:@std/assert@1'
import {
  autorisationVapid,
  autorisationVapidEnCache,
  type CacheJetons,
  chiffrer,
  clePubliqueBrute,
  dechiffrer,
  depuisBase64Url,
  envoyerPush,
  type Fetch,
  hoteAutorise,
  jwkP256,
  lireVapid,
  SUJET_DE_SECOURS,
  sujetVapid,
  topicDe,
  type Vapid,
  versBase64Url,
} from './web_push.ts'
import { GENERIQUE, MOTIFS_ANNULATION, nombreAr, quandDuPush, TEXTES, TEXTES_INDIVIDUEL, texteDuPush } from './textes.ts'
import { chargeUtile, creerTravailleur, type LignePush, traiterLigne } from './travailleur.ts'
import { repondreCle } from './cle.ts'

const td = new TextDecoder()
const te = new TextEncoder()

async function paireEcdh() {
  const p = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveBits']) as CryptoKeyPair
  return { prive: p.privateKey, publique: await clePubliqueBrute(p.publicKey) }
}

async function vapidDeTest(): Promise<Vapid> {
  const p = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']) as CryptoKeyPair
  const jwk = await crypto.subtle.exportKey('jwk', p.privateKey)
  return {
    publique: await clePubliqueBrute(p.publicKey),
    prive: depuisBase64Url(jwk.d!),
    sujet: 'mailto:direction@example.org',
  }
}

async function abonne() {
  const ua = await paireEcdh()
  const auth = crypto.getRandomValues(new Uint8Array(16))
  return { ua, auth, p256dh: versBase64Url(ua.publique), authB64: versBase64Url(auth) }
}

// ---------------------------------------------------------------------------
// VAPID

Deno.test('VAPID : JWT ES256 signe, verifie par Web Crypto, aud/exp/sub justes', async () => {
  const vapid = await vapidDeTest()
  const maintenant = Date.UTC(2026, 10, 7, 12, 0, 0)
  const entete = await autorisationVapid(vapid, 'https://fcm.googleapis.com/fcm/send/abc?x=1', maintenant)
  const m = entete.match(/^vapid t=([A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+), k=([A-Za-z0-9_-]+)$/)
  assert(m, 'format de l en-tete Authorization')
  const [jwt, k] = [m[1], m[2]]
  assertEquals(k, versBase64Url(vapid.publique))

  const [h, c, s] = jwt.split('.')
  assertEquals(JSON.parse(td.decode(depuisBase64Url(h))), { typ: 'JWT', alg: 'ES256' })
  const charge = JSON.parse(td.decode(depuisBase64Url(c)))
  assertEquals(charge.aud, 'https://fcm.googleapis.com')
  assertEquals(charge.exp, maintenant / 1000 + 12 * 3600)
  assertEquals(charge.sub, 'mailto:direction@example.org')

  const signature = depuisBase64Url(s)
  assertEquals(signature.length, 64, 'signature brute r||s')
  const pub = await crypto.subtle.importKey('jwk', jwkP256(vapid.publique), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify'])
  assert(await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, pub, signature, te.encode(`${h}.${c}`)))
  // Une charge alteree ne verifie plus.
  assert(!(await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, pub, signature, te.encode(`${h}.${c}x`))))
})

// ---------------------------------------------------------------------------
// Chiffrement

Deno.test('chiffrement aes128gcm : l abonne dechiffre et retrouve le texte clair', async () => {
  const a = await abonne()
  const clair = te.encode(JSON.stringify({ titre: 'Rewayah Academy', texte: 'Un signalement attend votre décision dans l\'application.', destination: '/admin', tag: null }))
  const corps = await chiffrer(clair, a.p256dh, a.authB64)
  // En-tete : sel 16, rs 4096, idlen 65, keyid 65.
  assertEquals(new DataView(corps.buffer, corps.byteOffset + 16, 4).getUint32(0), 4096)
  assertEquals(corps[20], 65)
  assertEquals(corps[21], 0x04)
  assertEquals(corps.length, 16 + 4 + 1 + 65 + clair.length + 1 + 16)
  assertEquals(td.decode(await dechiffrer(corps, a.ua.prive, a.ua.publique, a.auth)), td.decode(clair))
  // Deux envois du meme message ne se ressemblent pas (sel et cle ephemere).
  assertNotEquals(versBase64Url(await chiffrer(clair, a.p256dh, a.authB64)), versBase64Url(corps))
})

Deno.test('chiffrement : vecteur de l annexe A de RFC 8291', async () => {
  const asPublique = depuisBase64Url('BP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A8')
  const asPrive = depuisBase64Url('yfWPiYE-n46HLnH0KqZOF1fJJU3MYrct3AELtAQ-oRw')
  const uaPublique = depuisBase64Url('BCVxsr7N_eNgVRqvHtD0zTZsEc6-VV-JvLexhqUzORcxaOzi6-AYWXvTBHm4bjyPjs7Vd8pZGH6SRpkNtoIAiw4')
  const uaPrive = depuisBase64Url('q1dXpw3UpT5VOmu_cf_v6ih07Aems3njxI-JWgLcM94')
  const sel = depuisBase64Url('DGv6ra1nlYgDCS1FRnbzlw')
  const auth = 'BTBZMqHH6r4Tts7J_aSIgg'
  const attendu = 'DGv6ra1nlYgDCS1FRnbzlwAAEABBBP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A_yl95bQpu6cVPTpK4Mqgkf1CXztLVBSt2Ks3oZwbuwXPXLWyouBWLVWGNWQexSgSxsj_Qulcy4a-fN'

  const prive = await crypto.subtle.importKey('jwk', jwkP256(asPublique, asPrive), { name: 'ECDH', namedCurve: 'P-256' }, false, ['deriveBits'])
  const corps = await chiffrer(te.encode('When I grow up, I want to be a watermelon'), versBase64Url(uaPublique), auth, {
    sel, ephemere: { prive, publique: asPublique },
  })
  assertEquals(versBase64Url(corps), attendu)

  const uaCle = await crypto.subtle.importKey('jwk', jwkP256(uaPublique, uaPrive), { name: 'ECDH', namedCurve: 'P-256' }, false, ['deriveBits'])
  assertEquals(td.decode(await dechiffrer(depuisBase64Url(attendu), uaCle, uaPublique, depuisBase64Url(auth))), 'When I grow up, I want to be a watermelon')
})

Deno.test('Topic : etiquette courte gardee, longue ou hors alphabet hachee en 32 caracteres', async () => {
  assertEquals(await topicDe('candidatures'), 'candidatures')
  assertEquals(await topicDe(null), null)
  const long = await topicDe('une etiquette beaucoup trop longue pour un Topic')
  assertEquals(long!.length, 32)
  assertMatch(long!, /^[A-Za-z0-9_-]{32}$/)
  assertEquals(await topicDe('une etiquette beaucoup trop longue pour un Topic'), long)
})

// ---------------------------------------------------------------------------
// Envoi avec un fetch simule

function fetchSimule(statut: number | 'reseau', vus: { url: string; init: RequestInit }[] = []): Fetch {
  return (url, init) => {
    vus.push({ url, init })
    if (statut === 'reseau') return Promise.reject(new TypeError('connexion refusee'))
    return Promise.resolve(new Response(statut === 201 ? null : 'corps de reponse', { status: statut }))
  }
}

Deno.test('envoi : 201 ok, 404 et 410 mort, 500 et reseau en echec non mort', async () => {
  const vapid = await vapidDeTest()
  const a = await abonne()
  const ab = { id: 'a1', endpoint: 'https://fcm.googleapis.com/fcm/send/x', p256dh: a.p256dh, auth: a.authB64 }
  const clair = te.encode('{}')

  const vus: { url: string; init: RequestInit }[] = []
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(201, vus), tag: 'candidatures' }), { etat: 'ok' })
  const h = vus[0].init.headers as Record<string, string>
  assertEquals(vus[0].url, ab.endpoint)
  assertEquals(vus[0].init.method, 'POST')
  assertEquals(h['Content-Encoding'], 'aes128gcm')
  assertEquals(h['TTL'], '86400')
  assertEquals(h['Urgency'], 'high')
  assertEquals(h['Topic'], 'candidatures')
  assertMatch(h['Authorization'], /^vapid t=.+, k=.+$/)

  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(404) }), { etat: 'mort', statut: 404 })
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(410) }), { etat: 'mort', statut: 410 })
  // H3 : 401 et 403 = abonnement refuse (le serveur decide s'il le retire) ; 429 et 500 = echec, jamais mort.
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(403) }), { etat: 'refuse', statut: 403 })
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(401) }), { etat: 'refuse', statut: 401 })
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(429) }), { etat: 'echec', erreur: 'http 429' })
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(500) }), { etat: 'echec', erreur: 'http 500' })
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: fetchSimule('reseau') }), { etat: 'echec', erreur: 'reseau' })

  const sansTopic: { url: string; init: RequestInit }[] = []
  await envoyerPush(ab, clair, vapid, { fetch: fetchSimule(201, sansTopic) })
  assertEquals((sansTopic[0].init.headers as Record<string, string>)['Topic'], undefined)
})

function ligne(abonnements: LignePush['abonnements'], extra: Partial<LignePush> = {}): LignePush {
  return {
    id: 'n1', evenement: 'signalement_eleve_recu', portee: 'direction', langue: 'fr', nombre: 1,
    tag: null, destination: '/admin/signalements', abonnements, ...extra,
  }
}

Deno.test('ligne : ok si un abonnement recoit, morts listes, erreur courte sinon', async () => {
  const vapid = await vapidDeTest()
  const a = await abonne()
  const ab = (id: string, hote: string) => ({ id, endpoint: `https://${hote}/p`, p256dh: a.p256dh, auth: a.authB64 })
  const parHote: Fetch = (url) => {
    const s = url.includes('ok.') ? 201 : url.includes('parti.') ? 410 : 503
    return Promise.resolve(new Response(null, { status: s }))
  }
  const r1 = await traiterLigne(ligne([ab('x', 'ok.notify.windows.com'), ab('y', 'parti.notify.windows.com'), ab('z', 'panne.notify.windows.com')]), vapid, { fetch: parHote })
  assertEquals(r1, { ok: true, erreur: null, morts: ['y'], refuses: [] })

  const r2 = await traiterLigne(ligne([ab('y', 'parti.notify.windows.com'), ab('z', 'panne.notify.windows.com')]), vapid, { fetch: parHote })
  assertEquals(r2.ok, false)
  assertEquals(r2.morts, ['y'])
  assert(r2.erreur!.includes('http 503'))
  assert(!r2.erreur!.includes('panne.notify.windows.com'), 'aucun endpoint dans l erreur')

  assertEquals(await traiterLigne(ligne([]), vapid, { fetch: parHote }), { ok: false, erreur: 'aucun abonnement', morts: [], refuses: [] })
})

Deno.test('charge utile : titre, texte, destination, tag', () => {
  const c = JSON.parse(td.decode(chargeUtile(ligne([], { evenement: 'admission_recue', nombre: 3, tag: 'candidatures', destination: '/admin/personnes/candidatures' }))))
  assertEquals(c, { titre: 'Rewayah Academy', texte: '3 nouvelles candidatures à examiner.', destination: '/admin/personnes/candidatures', tag: 'candidatures' })
})

// ---------------------------------------------------------------------------
// Textes

const NOUVEAUX = [
  'admission_recue', 'candidature_enseignant_a_examiner', 'demande_horaire_recue', 'creneau_personnalise_demande',
  'piece_identite_deposee', 'signalement_eleve_recu', 'suppression_compte_demandee', 'remplacement_personne_en_salle',
  'paiement_echoue', 'versement_coordonnees_a_valider', 'versement_coordonnees_validees', 'remboursement_demande',
  'remboursement_echec', 'cahier_en_retard', 'message_candidat_recu', 'message_recu',
]
// PUSH-TEXTES (07/11/2026) : les evenements du recrutement. Leur contrainte
// `notifications_evenement_check` est posee par des migrations qui lisent la
// contrainte en place (pas de liste litterale) : la liste est donc ecrite ici.
const RECRUTEMENT = [
  'bienvenue_equipe', 'retenu_entretien', 'entretien_reserve', 'entretien_rappel', 'entretien_tenu', 'entretien_a_replanifier',
  // H4-BIS (18/12/2026, migration 20261218200100).
  'candidature_refusee', 'candidature_en_pause',
]
// CY-S1 / CY-S2 (03/12/2026) : le cycle d'une demande de creneau. Leur contrainte est posee par une migration qui
// relit la contrainte en place (CY-S1, 20261210207000 : `%s OR evenement = ANY (ARRAY[...])`) : la liste est donc ecrite
// ici, comme celle du recrutement.
const CYCLE_DIRECTION = [
  'creneaux_nouvelles_demandes', 'creneaux_classe_peut_ouvrir', 'creneaux_demande_attend', 'creneaux_resume_matin',
  'creneaux_reponse_famille', 'creneaux_demande_annulee',
]
// ALERTES-SERVEUR (11/12/2026, migration 20261211294700) : a la direction, poses par le serveur.
const ALERTES_SERVEUR = ['enseignant_sorti_salle', 'paie_versement_manquant', 'remboursement_du', 'application_souci', 'studio']
const H13_PAIE = ['paie_contestation_deposee', 'paie_cours_retenu', 'paie_examen_decide']
// H16-TER (19/12/2026, migration 20261221200000) : la somme qui manquait a un remboursement, a la direction.
const H16TER = ['somme_a_remettre']
const H18_REPORTS = ['remplacant_arrive', 'seance_reportee_fixee', 'seance_reportee_sans_date']
// Un contrat à signer : sa contrainte est relue en place par sa migration, la liste est donc écrite ici.
const CONTRATS = ['contrat_a_signer']
// RAPPEL-COURS (02/01/2027, migration 20261226403000).
const RAPPELS = ['rappel_cours', 'eleve_absent_annonce']
const CYCLE_FAMILLE = ['demande_prise_en_charge', 'creneau_contre_propose', 'places_disponibles', 'premier_cours_demain']
const EVENEMENTS = [
  'seance_annulee', 'seance_deplacee', 'enseignante_absente', 'remplacement_propose', 'remplacement_pris',
  'remplacement_designe_admin', 'remplacement_pre_alerte', 'remplacement_avertissement', 'remplacement_inutile',
  'creneau_change', 'titulaire_en_retard', 'seance_reportee', 'classe_validee', 'classe_creee', 'classe_changee',
  'classe_supprimee', 'enseignant_affecte', 'tout_est_pret', 'premier_cours_demain', 'enseignant_change', 'eleve_inscrit', 'eleve_retire', 'demande_recue',
  'demande_close', 'demande_presentation', 'controle_mission_attribuee', 'controle_mission_non_controlee',
  'paiement_relance', 'acces_suspendu_paiement', 'acces_retabli_paiement', 'paiement_recu', 'paiement_a_verifier', 'paiement_verifie', 'remboursement_effectue',
  'litige_ouvert', 'litige_clos', 'message_academie_eleve', ...NOUVEAUX, ...RECRUTEMENT, ...CYCLE_DIRECTION,
  ...CYCLE_FAMILLE.filter((e) => e !== 'premier_cours_demain'), ...ALERTES_SERVEUR, ...H13_PAIE, ...H16TER, ...H18_REPORTS,
  ...CONTRATS, ...RAPPELS,
]
const PORTEES = ['direction', 'comptable', 'soi', 'foyer', 'classe', 'heure_ete', 'heure_hiver', 'heure_classe', 'conversion_refusee',
  'moment_ouvert', 'sans_moment', 'remplacant_maintenant', 'remplacant', 'remplace', 'tenu_direction', 'sans_eleve', null]
const EMOJI = /\p{Extended_Pictographic}/u

function tousLesTextes(): { cle: string; titre: string; texte: string }[] {
  const r: { cle: string; titre: string; texte: string }[] = []
  for (const e of [...EVENEMENTS, 'inconnu']) {
    for (const p of PORTEES) {
      // H25 : l'anglais aussi. H28 : l'espagnol et le portugais (leurs lignes, ou le francais).
      for (const l of ['fr', 'ar', 'en', 'es', 'pt']) {
        for (const n of [1, 2, 3, 11, 100]) {
          const t = texteDuPush(e, p, l, n, n > 1 ? 'tag' : null)
          r.push({ cle: `${e}/${p}/${l}/${n}`, ...t })
        }
      }
    }
  }
  return r
}

Deno.test('textes : aucun mot interdit, aucun tiret long, aucun emoji, aucun code, longueurs tenues', () => {
  for (const { cle, titre, texte } of tousLesTextes()) {
    for (const s of [titre, texte]) {
      assert(!/groupe|admin|enseignante|mode enfant|échec/i.test(s), `${cle} : mot interdit dans « ${s} »`)
      assert(!/[—–]/.test(s), `${cle} : tiret long`)
      assert(!EMOJI.test(s), `${cle} : emoji`)
      // « #Ra_staff » est le nom de l'equipe (directeur, 14/11/2026), pas un code.
      assert(!/_/.test(s.replaceAll('#Ra_staff', '')), `${cle} : code interne`)
      assert(!/[$€]|\d+[.,]\d\d/.test(s), `${cle} : montant`)
    }
    assert(titre.length <= 40, `${cle} : titre trop long`)
    assert(texte.length <= 120, `${cle} : texte trop long (${texte.length}) « ${texte} »`)
  }
})

Deno.test('textes : chaque evenement a son texte, non generique, en FR et en AR', () => {
  for (const e of EVENEMENTS) {
    assert(TEXTES[e], `${e} sans texte`)
    for (const p of PORTEES) {
      assertNotEquals(texteDuPush(e, p, 'fr', 1).texte, GENERIQUE.fr, e)
      assertNotEquals(texteDuPush(e, p, 'ar', 1).texte, GENERIQUE.ar, e)
      assertNotEquals(texteDuPush(e, p, 'en', 1).texte, GENERIQUE.en, e)
    }
  }
  assertEquals(texteDuPush('evenement_inconnu', null, 'fr', 1).texte, 'Une nouvelle notification vous attend dans l\'application.')
  assertEquals(texteDuPush('evenement_inconnu', null, 'en', 1).texte, GENERIQUE.en)
  // Toute langue autre que l'arabe et l'anglais (H25) : francais. H28 : l'espagnol et le portugais ont les lignes du
  // remplacement et de l'annulation (test H28 ci-dessous) ; le peul, toujours le francais.
  assertEquals(texteDuPush('seance_annulee', null, 'ff', 1), texteDuPush('seance_annulee', null, 'fr', 1))
  assertEquals(texteDuPush('paiement_recu', null, 'es', 1), texteDuPush('paiement_recu', null, 'fr', 1))
  assertEquals(texteDuPush('seance_annulee', null, 'ar', 1).titre, 'Rewayah Academy')
})

// H23 (18/12/2026, migration 20261220300000) : la proposition de remplacement dit le jour et l'heure chez la personne.
Deno.test('H23 : la proposition de remplacement dit le jour et l\'heure', () => {
  assertEquals(
    texteDuPush('remplacement_propose', null, 'fr', 1, null, '2026-12-19T19:00:00').texte,
    'Un remplacement vous est proposé le samedi 19 décembre à 19:00 : répondez dans l\'application.',
  )
  assertEquals(
    texteDuPush('remplacement_propose', null, 'ar', 1, null, '2026-12-19T19:00:00').texte,
    'عُرض عليكم تعويض حصة يوم السبت 19 ديسمبر الساعة 19:00: أجيبوا في التطبيق.',
  )
  // Sans date lisible (migration pas encore installee, valeur abimee) : la phrase d'avant.
  for (const v of [null, '', 'demain', '2026-02-30T10:00:00', '2026-13-01T10:00:00', '2026-12-19T25:00:00']) {
    assertEquals(texteDuPush('remplacement_propose', null, 'fr', 1, null, v), texteDuPush('remplacement_propose', null, 'fr', 1))
  }
  // Les autres evenements gardent leur phrase, meme avec une date. H25 : sauf le remplacant retenu d'une seance a
  // venir (remplacement_pris, portee « remplacant »), qui lit desormais le jour et l'heure (test H25 ci-dessous).
  for (const e of ['remplacement_pris', 'remplacement_pre_alerte', 'seance_annulee']) {
    for (const p of [null, 'foyer', 'remplacant']) {
      if (e === 'remplacement_pris' && p === 'remplacant') continue
      assertEquals(texteDuPush(e, p, 'fr', 1, null, '2026-12-19T19:00:00'), texteDuPush(e, p, 'fr', 1))
    }
  }
  // Toute date d'une annee tient dans la longueur, sans mot interdit ni code.
  for (let jour = 0; jour < 366; jour++) {
    const d = new Date(Date.UTC(2028, 0, 1 + jour)).toISOString().slice(0, 10)
    for (const l of ['fr', 'ar']) {
      const { texte } = texteDuPush('remplacement_propose', null, l, 1, null, `${d}T23:59:00`)
      assert(texte.length <= 120, `${d}/${l} : ${texte.length}`)
      assert(!/groupe|admin|enseignante|_|[—–]/i.test(texte), texte)
      assert(texte.includes('23:59'), texte)
    }
  }
  assertEquals(quandDuPush('2026-12-21T08:05:00', 'fr'), 'lundi 21 décembre à 08:05')
})

// H25 (18/12/2026, migration 20261220700000) : le remplacant retenu lit le jour et l'heure ; « a La Mecque » quand
// l'heure est celle de La Mecque faute de fuseau ; l'anglais pour une personne de langue anglaise.
Deno.test('H25 : le remplacant retenu lit le jour et l\'heure, en FR, AR et EN', () => {
  const d = '2026-12-19T19:00:00'
  assertEquals(texteDuPush('remplacement_pris', 'remplacant', 'fr', 1, null, d).texte,
    'Une séance vous est confiée en remplacement le samedi 19 décembre à 19:00 : consultez votre journée.')
  assertEquals(texteDuPush('remplacement_pris', 'remplacant', 'ar', 1, null, d).texte,
    'أُسندت إليكم حصة تعويض يوم السبت 19 ديسمبر الساعة 19:00: اطّلعوا على يومكم في التطبيق.')
  assertEquals(texteDuPush('remplacement_pris', 'remplacant', 'en', 1, null, d).texte,
    'A session is assigned to you as a replacement on Saturday 19 December at 19:00: see your day in the app.')
  assertEquals(texteDuPush('remplacement_designe_admin', null, 'fr', 1, null, d).texte,
    'La direction vous a désigné pour un remplacement le samedi 19 décembre à 19:00 : consultez la séance.')
  // « Maintenant » (la seance a commence) reste sans date, meme si une date arrivait ; l'equipe aussi.
  for (const l of ['fr', 'ar', 'en']) {
    for (const p of ['remplacant_maintenant', null]) {
      assertEquals(texteDuPush('remplacement_pris', p, l, 1, null, d, true), texteDuPush('remplacement_pris', p, l, 1))
    }
  }
  // Sans date lisible : la phrase d'avant.
  assertEquals(texteDuPush('remplacement_pris', 'remplacant', 'fr', 1, null, null, true),
    texteDuPush('remplacement_pris', 'remplacant', 'fr', 1))
})

Deno.test('H25 : l\'heure de La Mecque est dite quand elle remplace un fuseau manquant', () => {
  const d = '2026-12-19T19:00:00'
  assertEquals(texteDuPush('remplacement_propose', null, 'fr', 1, null, d, true).texte,
    'Un remplacement vous est proposé le samedi 19 décembre à 19:00 à La Mecque : répondez dans l\'application.')
  assertEquals(texteDuPush('remplacement_propose', null, 'ar', 1, null, d, true).texte,
    'عُرض عليكم تعويض حصة يوم السبت 19 ديسمبر الساعة 19:00 بتوقيت مكة المكرمة: أجيبوا في التطبيق.')
  assertEquals(texteDuPush('remplacement_propose', null, 'en', 1, null, d, true).texte,
    'A replacement is offered to you on Saturday 19 December at 19:00 Makkah time: reply in the app.')
  assertEquals(texteDuPush('remplacement_pris', 'remplacant', 'fr', 1, null, d, true).texte,
    'Une séance vous est confiée en remplacement le samedi 19 décembre à 19:00 à La Mecque : consultez votre journée.')
  assertEquals(quandDuPush(d, 'en'), 'Saturday 19 December at 19:00')
  assertEquals(quandDuPush(d, 'fr', true), 'samedi 19 décembre à 19:00 à La Mecque')
  // Toute date d'une annee, chaque langue, chaque texte date, avec ou sans La Mecque : longueur tenue, aucun mot interdit.
  for (let jour = 0; jour < 366; jour++) {
    const j = new Date(Date.UTC(2028, 0, 1 + jour)).toISOString().slice(0, 10)
    for (const l of ['fr', 'ar', 'en']) {
      for (const [e, p] of [['remplacement_propose', null], ['remplacement_pris', 'remplacant'],
        ['remplacement_designe_admin', null]] as [string, string | null][]) {
        for (const mecque of [false, true]) {
          const { texte } = texteDuPush(e, p, l, 1, null, `${j}T23:59:00`, mecque)
          assert(texte.length <= 120, `${j}/${l}/${e}/${mecque} : ${texte.length} « ${texte} »`)
          assert(!/groupe|admin|enseignante|_|[—–]/i.test(texte), texte)
          assert(texte.includes('23:59'), texte)
          assertEquals(/La Mecque|مكة|Makkah/.test(texte), mecque, texte)
        }
      }
    }
  }
})

Deno.test('H25 : chaque evenement a son texte anglais, en anglais', () => {
  for (const e of EVENEMENTS) {
    for (const p of PORTEES) {
      const en = texteDuPush(e, p, 'en', 1).texte
      assertNotEquals(en, texteDuPush(e, p, 'fr', 1).texte, `${e}/${p}`)
      // Ni accent francais ni lettre arabe : seuls l'ASCII et les marques d'isolement de #Ra_staff.
      assert(/^[\x20-\x7E\u2066\u2069]+$/.test(en), `${e}/${p} : « ${en} »`)
    }
  }
  assertEquals(texteDuPush('admission_recue', 'direction', 'en', 3, 'candidatures').texte, '3 new applications to review.')
  assertEquals(texteDuPush('seance_annulee', null, 'en', 1).texte, 'A session is cancelled: check the schedule in the app.')
})

Deno.test('H25 : la charge utile dit La Mecque quand la ligne le porte', () => {
  const c = JSON.parse(td.decode(chargeUtile(ligne([], {
    evenement: 'remplacement_pris', portee: 'remplacant', debut_local: '2026-12-19T19:00:00', heure_mecque: true,
  }))))
  assertEquals(c.texte,
    'Une séance vous est confiée en remplacement le samedi 19 décembre à 19:00 à La Mecque : consultez votre journée.')
  const sans = JSON.parse(td.decode(chargeUtile(ligne([], {
    evenement: 'remplacement_pris', portee: 'remplacant', debut_local: '2026-12-19T19:00:00',
  }))))
  assertEquals(sans.texte,
    'Une séance vous est confiée en remplacement le samedi 19 décembre à 19:00 : consultez votre journée.')
})

Deno.test('H23 : la charge utile porte la date de la ligne', () => {
  const c = JSON.parse(td.decode(chargeUtile(ligne([], { evenement: 'remplacement_propose', debut_local: '2026-12-19T19:00:00' }))))
  assertEquals(c.texte, 'Un remplacement vous est proposé le samedi 19 décembre à 19:00 : répondez dans l\'application.')
  const sans = JSON.parse(td.decode(chargeUtile(ligne([], { evenement: 'remplacement_propose' }))))
  assertEquals(sans.texte, 'Un remplacement vous est proposé : répondez dans l\'application.')
})

Deno.test('textes imposes : signalement, paiement echoue selon la portee', () => {
  assertEquals(texteDuPush('signalement_eleve_recu', 'direction', 'fr', 1).texte, 'Un signalement attend votre décision dans l\'application.')
  assert(texteDuPush('paiement_echoue', 'direction', 'fr', 1).texte.startsWith('Un paiement a échoué'))
  assert(texteDuPush('paiement_echoue', 'comptable', 'fr', 1).texte.startsWith('Un paiement a échoué'))
  const soi = texteDuPush('paiement_echoue', 'soi', 'fr', 1).texte
  assert(soi.startsWith('Votre paiement n\'a pas abouti') && soi.includes('Recharger'))
  assert(texteDuPush('enseignante_absente', 'foyer', 'fr', 1).texte.includes('enseignant est absent'))
})

Deno.test('regroupement : le nombre apparait, accord arabe 2 / 3-10 / 11-99 / 100', () => {
  assertEquals(texteDuPush('admission_recue', 'direction', 'fr', 3, 'candidatures').texte, '3 nouvelles candidatures à examiner.')
  assertEquals(texteDuPush('candidature_enseignant_a_examiner', 'direction', 'fr', 12, 'candidatures').texte, '12 nouvelles candidatures à examiner.')
  assertEquals(texteDuPush('admission_recue', 'direction', 'ar', 2, 'candidatures').texte, 'طلبان جديدان بانتظار الدراسة.')
  assertEquals(texteDuPush('admission_recue', 'direction', 'ar', 3, 'candidatures').texte, '3 طلبات جديدة بانتظار الدراسة.')
  assertEquals(texteDuPush('admission_recue', 'direction', 'ar', 11, 'candidatures').texte, '11 طلبًا جديدًا بانتظار الدراسة.')
  assertEquals(texteDuPush('admission_recue', 'direction', 'ar', 100, 'candidatures').texte, '100 طلب جديد بانتظار الدراسة.')
  assertEquals(texteDuPush('piece_identite_deposee', 'direction', 'fr', 4, 'pieces').texte, '4 pièces d\'identité à vérifier.')
  // MESSAGERIE-PUSH (14/11/2026) : une alerte par fil, regroupees par etiquette.
  assertEquals(texteDuPush('message_candidat_recu', 'direction', 'fr', 1).texte,
    'Un candidat vous a écrit : lisez son message dans l\'application.')
  assertEquals(texteDuPush('message_candidat_recu', 'direction', 'fr', 3, 'messages_candidats').texte,
    '3 candidats vous ont écrit : lisez leurs messages dans l\'application.')
  assertEquals(texteDuPush('message_candidat_recu', 'direction', 'ar', 2, 'messages_candidats').texte,
    'كتب إليكم مرشّحان: اقرؤوا رسائلهما في التطبيق.')
  // Sans etiquette, pas de regroupement : le texte reste au singulier.
  assertEquals(texteDuPush('admission_recue', 'direction', 'fr', 3, null), texteDuPush('admission_recue', 'direction', 'fr', 1))
  // Un evenement sans pluriel propre prend le pluriel generique, avec le nombre.
  assert(texteDuPush('seance_annulee', 'foyer', 'fr', 5, 'seances').texte.startsWith('5 '))
  assertEquals(nombreAr(110, { deux: 'd', pluriel: () => 'p', accusatif: () => 'a', genitif: () => 'g' }), 'p')
  assertEquals(nombreAr(115, { deux: 'd', pluriel: () => 'p', accusatif: () => 'a', genitif: () => 'g' }), 'a')
})

// ---------------------------------------------------------------------------
// Porte du travailleur

function requete(secret?: string, methode = 'POST'): Request {
  const h = new Headers()
  if (secret !== undefined) h.set('x-courriels-secret', secret)
  return new Request('http://local/push-envoi', { method: methode, headers: h })
}

function baseEspion(lots: LignePush[][] = []) {
  const appels: { nom: string; args: Record<string, unknown> }[] = []
  return {
    appels,
    base: () => ({
      rpc(nom: string, args: Record<string, unknown>) {
        appels.push({ nom, args })
        if (nom === 'push_reserver') return Promise.resolve({ data: lots.shift() ?? [], error: null })
        return Promise.resolve({ data: null, error: null })
      },
    }),
  }
}

async function envVapid(): Promise<Record<string, string>> {
  const v = await vapidDeTest()
  return {
    COURRIELS_ENVOI_SECRET: 'secret-de-test',
    VAPID_PUBLIC_KEY: versBase64Url(v.publique),
    VAPID_PRIVATE_KEY: versBase64Url(v.prive),
    VAPID_SUBJECT: v.sujet,
  }
}

Deno.test('porte : sans secret, mauvais secret ou secret non configure : 401', async () => {
  const env = await envVapid()
  const espion = baseEspion()
  const t = creerTravailleur({ env: (n) => env[n], base: espion.base })
  assertEquals((await t(requete())).status, 401)
  assertEquals((await t(requete('mauvais'))).status, 401)
  assertEquals((await t(requete('secret-de-test', 'GET'))).status, 405)
  const sansSecret = creerTravailleur({ env: (n) => (n === 'COURRIELS_ENVOI_SECRET' ? undefined : env[n]), base: espion.base })
  assertEquals((await sansSecret(requete(''))).status, 401)
  assertEquals(espion.appels.length, 0)
})

Deno.test('porte : VAPID absent ou invalide : 500, rien n est reserve', async () => {
  const env = await envVapid()
  for (const manque of ['VAPID_PUBLIC_KEY', 'VAPID_PRIVATE_KEY', 'VAPID_SUBJECT']) {
    const espion = baseEspion()
    const t = creerTravailleur({ env: (n) => (n === manque ? undefined : env[n]), base: espion.base })
    const r = await t(requete('secret-de-test'))
    assertEquals(r.status, 500)
    assertEquals((await r.json()).error, 'vapid absent')
    assertEquals(espion.appels.length, 0)
  }
  const espion = baseEspion()
  const t = creerTravailleur({ env: (n) => (n === 'VAPID_PRIVATE_KEY' ? 'abc' : env[n]), base: espion.base })
  assertEquals((await t(requete('secret-de-test'))).status, 500)
  assertEquals(espion.appels.length, 0)
})

Deno.test('liste blanche : aucun envoi hors des services de push connus', async () => {
  const vapid = await vapidDeTest()
  const a = await abonne()
  for (const ok of [
    'https://fcm.googleapis.com/fcm/send/abc',
    'https://updates.push.services.mozilla.com/wpush/v2/abc',
    'https://web.push.apple.com/QGx',
    'https://wns2-par02p.notify.windows.com/w/?token=abc',
  ]) assert(hoteAutorise(ok), ok)
  for (const non of [
    'https://attaquant.example/collecte',
    'https://fcm.googleapis.com.attaquant.example/x',
    'https://notify.windows.com.attaquant.example/x',
    'http://fcm.googleapis.com/x',
    'https://fcm.googleapis.com:8443/x',
    'https://user@fcm.googleapis.com/x',
    'https://169.254.169.254/latest/meta-data',
    'pas une adresse',
  ]) assert(!hoteAutorise(non), non)

  let appels = 0
  const f: Fetch = () => {
    appels++
    return Promise.resolve(new Response(null, { status: 201 }))
  }
  const r = await envoyerPush(
    { id: 'x', endpoint: 'https://attaquant.example/collecte', p256dh: a.p256dh, auth: a.authB64 },
    new TextEncoder().encode('{}'), vapid, { fetch: f },
  )
  assertEquals(r, { etat: 'echec', erreur: 'hote refuse' })
  assertEquals(appels, 0, 'aucune requete vers un hote hors liste')
})

Deno.test('travailleur : reserve par lots de 50, envoie, consigne ok et morts', async () => {
  const env = await envVapid()
  const a = await abonne()
  const lots = [[
    ligne([{ id: 'vivant', endpoint: 'https://ok.notify.windows.com/p', p256dh: a.p256dh, auth: a.authB64 },
      { id: 'parti', endpoint: 'https://parti.notify.windows.com/p', p256dh: a.p256dh, auth: a.authB64 }]),
  ]]
  const espion = baseEspion(lots)
  const f: Fetch = (url) => Promise.resolve(new Response(null, { status: url.includes('ok.') ? 201 : 410 }))
  const t = creerTravailleur({ env: (n) => env[n], base: espion.base, fetch: f })
  const r = await t(requete('secret-de-test'))
  assertEquals(r.status, 200)
  assertEquals(await r.json(), { envoyes: 1, echecs: 0, abonnements_retires: 1, sujet: 'tel_quel' })
  assertEquals(espion.appels.map((x) => x.nom), ['push_reserver', 'push_consigner', 'push_reserver'])
  assertEquals(espion.appels[0].args, { p_lot: 50 })
  assertEquals(espion.appels[1].args, { p_id: 'n1', p_ok: true, p_erreur: null, p_abonnements_morts: ['parti'] })
})

Deno.test('H3 refus : seule la raison courte du service est gardee, jamais le corps ni l endpoint', async () => {
  const vapid = await vapidDeTest()
  const a = await abonne()
  const clair = new TextEncoder().encode('{}')
  const ab = { id: 'a1', endpoint: 'https://web.push.apple.com/QGx', p256dh: a.p256dh, auth: a.authB64 }
  const avec = (corps: string, statut = 403): Fetch => () => Promise.resolve(new Response(corps, { status: statut }))
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: avec('{"reason":"BadJwtToken"}') }),
    { etat: 'refuse', statut: 403, raison: 'BadJwtToken' })
  // Un corps qui porte l'endpoint ou une phrase : rien n'en sort.
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: avec('{"reason":"https://web.push.apple.com/QGx"}') }),
    { etat: 'refuse', statut: 403 })
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: avec('the key does not match https://fcm.googleapis.com/x') }),
    { etat: 'refuse', statut: 403 })
  assertEquals(await envoyerPush(ab, clair, vapid, { fetch: avec('{"reason":"BadTopic"}', 400) }),
    { etat: 'echec', erreur: 'http 400 BadTopic' })
  const l = await traiterLigne(ligne([ab]), vapid, { fetch: avec('{"reason":"BadJwtToken"}') })
  assertEquals(l, { ok: false, erreur: 'http 403 BadJwtToken', morts: [], refuses: ['a1'] })
})

Deno.test('H3 ligne : un abonnement refuse (403) est listé, l erreur reste « http 403 » sans endpoint', async () => {
  const vapid = await vapidDeTest()
  const a = await abonne()
  const ab = (id: string, hote: string) => ({ id, endpoint: `https://${hote}/p`, p256dh: a.p256dh, auth: a.authB64 })
  const f: Fetch = (url) => Promise.resolve(new Response(null, { status: url.includes('ok.') ? 201 : 403 }))
  const r1 = await traiterLigne(ligne([ab('x', 'ok.notify.windows.com'), ab('r', 'refus.notify.windows.com')]), vapid, { fetch: f })
  assertEquals(r1, { ok: true, erreur: null, morts: [], refuses: ['r'] })
  const r2 = await traiterLigne(ligne([ab('r', 'refus.notify.windows.com')]), vapid, { fetch: f })
  assertEquals(r2, { ok: false, erreur: 'http 403', morts: [], refuses: ['r'] })
})

Deno.test('H3 travailleur : les refus 403 partent vers push_consigner_refus, avec le succes de la ligne', async () => {
  const env = await envVapid()
  const a = await abonne()
  const lots = [[
    ligne([{ id: 'vivant', endpoint: 'https://ok.notify.windows.com/p', p256dh: a.p256dh, auth: a.authB64 },
      { id: 'refuse', endpoint: 'https://refus.notify.windows.com/p', p256dh: a.p256dh, auth: a.authB64 }]),
  ]]
  const espion = baseEspion(lots)
  const f: Fetch = (url) => Promise.resolve(new Response(null, { status: url.includes('ok.') ? 201 : 403 }))
  const t = creerTravailleur({ env: (n) => env[n], base: espion.base, fetch: f })
  const r = await t(requete('secret-de-test'))
  assertEquals(r.status, 200)
  assertEquals(espion.appels.map((x) => x.nom), ['push_reserver', 'push_consigner', 'push_consigner_refus', 'push_reserver'])
  assertEquals(espion.appels[2].args, { p_id: 'n1', p_abonnements_refuses: ['refuse'], p_ok: true })
})

Deno.test('H3 travailleur : 500 lignes au plus par passage, envoyees par lots en parallele', async () => {
  const env = await envVapid()
  const a = await abonne()
  const une = (i: number) => ligne([{ id: `v${i}`, endpoint: 'https://ok.notify.windows.com/p', p256dh: a.p256dh, auth: a.authB64 }], { id: `n${i}` })
  const lots = Array.from({ length: 20 }, (_, k) => Array.from({ length: 50 }, (_, j) => une(k * 50 + j)))
  const espion = baseEspion(lots)
  const f: Fetch = () => Promise.resolve(new Response(null, { status: 201 }))
  const t = creerTravailleur({ env: (n) => env[n], base: espion.base, fetch: f })
  const r = await (await t(requete('secret-de-test'))).json()
  assertEquals(r.envoyes, 500)
  assertEquals(espion.appels.filter((x) => x.nom === 'push_reserver').length, 10)
})

// ---------------------------------------------------------------------------
// push-cle

Deno.test('lireVapid : base64url et base64 standard, erreurs claires sans valeur, mailto: ajoute', async () => {
  const env = await envVapid()
  const std = (u: string) => {
    const t = u.replace(/-/g, '+').replace(/_/g, '/')
    return t + '='.repeat((4 - (t.length % 4)) % 4)
  }
  const ref = lireVapid((n) => env[n])!
  // Base64 standard, avec « = », espaces et retour a la ligne : meme cle.
  const enStd = lireVapid((n) => ({
    ...env,
    VAPID_PUBLIC_KEY: ` ${std(env.VAPID_PUBLIC_KEY).slice(0, 40)}\n${std(env.VAPID_PUBLIC_KEY).slice(40)} `,
    VAPID_PRIVATE_KEY: std(env.VAPID_PRIVATE_KEY),
  } as Record<string, string>)[n])!
  assertEquals(versBase64Url(enStd.publique), versBase64Url(ref.publique))
  assertEquals(versBase64Url(enStd.prive), versBase64Url(ref.prive))
  // Une adresse nue recoit « mailto: ».
  assertEquals(lireVapid((n) => ({ ...env, VAPID_SUBJECT: 'contact@example.org' } as Record<string, string>)[n])!.sujet,
    'mailto:contact@example.org')
  // Erreurs claires, sans la valeur.
  const erreur = (e: Record<string, string>) => {
    try {
      lireVapid((n) => e[n])
      return ''
    } catch (x) {
      return (x as Error).message
    }
  }
  const courte = erreur({ ...env, VAPID_PUBLIC_KEY: env.VAPID_PUBLIC_KEY.slice(0, 43) })
  assertMatch(courte, /^vapid invalide : cle publique de 32 octets/)
  assert(!courte.includes(env.VAPID_PUBLIC_KEY.slice(0, 10)), 'aucune valeur dans le message')
  assertMatch(erreur({ ...env, VAPID_PRIVATE_KEY: env.VAPID_PUBLIC_KEY }), /^vapid invalide : cle privee de 65 octets/)
  assertMatch(erreur({ ...env, VAPID_PRIVATE_KEY: 'pas*du*base64' }), /^vapid invalide : cle privee illisible/)
  assertMatch(erreur({ ...env, VAPID_SUBJECT: 'Rewayah Academy' }), /^vapid invalide : sujet/)
  // push-cle sert la cle publique normalisee en base64url.
  const r = repondreCle(new Request('http://local/push-cle'), (n) => ({
    ...env, VAPID_PUBLIC_KEY: std(env.VAPID_PUBLIC_KEY),
  } as Record<string, string>)[n])
  assertEquals(await r.json(), { cle: env.VAPID_PUBLIC_KEY })
})

Deno.test('push-cle : GET rend la cle, OPTIONS en CORS, sans cle 503, format faux 500', async () => {
  const env = await envVapid()
  const ok = repondreCle(new Request('http://local/push-cle'), (n) => env[n])
  assertEquals(ok.status, 200)
  assertEquals(await ok.json(), { cle: env.VAPID_PUBLIC_KEY })
  const corps = JSON.stringify(await repondreCle(new Request('http://local/push-cle'), (n) => env[n]).json())
  assert(!corps.includes(env.VAPID_PRIVATE_KEY), 'la cle privee ne sort jamais')
  for (const faux of [
    { ...env, VAPID_PUBLIC_KEY: 'BCle' },
    { ...env, VAPID_PRIVATE_KEY: 'AAAA' },
    { ...env, VAPID_SUBJECT: 'directeur@exemple' },
  ]) {
    const r = repondreCle(new Request('http://local/push-cle'), (n) => (faux as Record<string, string>)[n])
    assertEquals(r.status, 500)
    assertEquals(await r.json(), { error: 'vapid invalide' })
  }
  const moitie = repondreCle(new Request('http://local/push-cle'), (n) => (n === 'VAPID_PUBLIC_KEY' ? env[n] : undefined))
  assertEquals(moitie.status, 503)
  await moitie.body?.cancel()
  assertMatch(ok.headers.get('Access-Control-Allow-Methods')!, /GET/)
  const o = repondreCle(new Request('http://local/push-cle', { method: 'OPTIONS' }), () => undefined)
  assertEquals(o.status, 200)
  assertMatch(o.headers.get('Access-Control-Allow-Methods')!, /GET/)
  const sans = repondreCle(new Request('http://local/push-cle'), () => undefined)
  assertEquals(sans.status, 503)
  assertEquals(await sans.json(), { error: 'push indisponible' })
  assertEquals(repondreCle(new Request('http://local/push-cle', { method: 'POST' }), () => 'x').status, 405)
})

// ---------------------------------------------------------------------------
// PUSH-TEXTES : aucun evenement capable de pousser ne part avec le texte generique.

/// Dette connue, datee : deux evenements de la contrainte n'ont pas de texte
/// propre et partent avec le texte generique. Les retirer d'ici des qu'ils en
/// ont un ; en ajouter un exige une decision, jamais un oubli.
// H18 (18/12/2026) : « remplacant_arrive » a son texte (le tuteur le recoit en push).
const SANS_TEXTE_CONNU = new Set(['seance_terminee'])

/// Les evenements de la derniere contrainte litterale `notifications_evenement_check`
/// des migrations (commentaires SQL ignores), plus ceux du recrutement.
async function evenementsQuiPeuventPousser(): Promise<Set<string>> {
  const dossier = new URL('../../../migrations/', import.meta.url)
  const noms: string[] = []
  for await (const f of Deno.readDir(dossier)) if (f.isFile && f.name.endsWith('.sql')) noms.push(f.name)
  noms.sort()
  const motif = /ADD CONSTRAINT notifications_evenement_check CHECK \(evenement IN \(([^;]*?)\)\);/s
  for (const nom of noms.reverse()) {
    const sql = (await Deno.readTextFile(new URL(nom, dossier))).replace(/--[^\n]*/g, '')
    const m = motif.exec(sql)
    if (m) {
      const liste = [...m[1].matchAll(/'([a-z_]+)'/g)].map((x) => x[1])
      // Une migration qui LIT la contrainte en place et la reecrit avec un
      // `format(... IN (%s))` (SALLE-2, SALLE-3, NOTIF-RETENU) n'a pas de liste
      // litterale : on passe a la migration d'avant. Ses evenements sont dans
      // RECRUTEMENT ci-dessus.
      if (liste.length === 0) continue
      assert(liste.length > 30, `${nom} : liste d'evenements trop courte (${liste.length})`)
      return new Set([...liste, ...RECRUTEMENT, ...CYCLE_DIRECTION, ...CYCLE_FAMILLE])
    }
  }
  throw new Error('aucune contrainte notifications_evenement_check litterale trouvee')
}

Deno.test('textes : tout evenement capable de pousser a son texte propre, FR et AR', async () => {
  const evenements = await evenementsQuiPeuventPousser()
  assert(evenements.has('bienvenue_equipe') && evenements.has('entretien_tenu'), 'le recrutement est dans la liste')
  const sans = [...evenements].filter((e) => !TEXTES[e] && !SANS_TEXTE_CONNU.has(e))
  assertEquals(sans, [], `evenements sans texte (ils partiraient avec le texte generique) : ${sans.join(', ')}`)
  // La dette connue est bien dans la contrainte, et bien sans texte : sinon la liste ment.
  for (const e of SANS_TEXTE_CONNU) {
    assert(evenements.has(e), `${e} n'est plus dans la contrainte : le retirer de SANS_TEXTE_CONNU`)
    assert(!TEXTES[e], `${e} a un texte : le retirer de SANS_TEXTE_CONNU`)
  }
})

Deno.test('textes du recrutement : le candidat et la direction ne lisent pas la meme phrase', () => {
  const lire = (e: string, p: string | null, l: string) => texteDuPush(e, p, l, 1).texte
  for (const e of ['entretien_reserve', 'entretien_rappel']) {
    for (const l of ['fr', 'ar']) assertNotEquals(lire(e, 'direction', l), lire(e, 'soi', l), `${e}/${l}`)
  }
  // Ecran verrouille : ni nom de personne, ni date, ni heure.
  for (const e of RECRUTEMENT) {
    for (const p of PORTEES) {
      for (const l of ['fr', 'ar']) assert(!/\d{1,2}[:h]\d{2}|\d{4}-\d{2}/.test(lire(e, p, l)), `${e}/${p}/${l} : heure ou date`)
    }
  }
  assert(lire('bienvenue_equipe', 'soi', 'fr').startsWith('Bienvenue dans l\'équipe'))
})

// H4-BIS (directeur, 18/12/2026 : « aucun entretien n'est promis ») : le push du dossier accepte ne promet rien ;
// il n'invite a choisir un moment que si la notification dit qu'un moment est vraiment ouvert.
Deno.test('H4-BIS : dossier accepte sans promesse, refus et pause sans motif', () => {
  const lire = (e: string, p: string | null, l: string) => texteDuPush(e, p, l, 1).texte
  for (const l of ['fr', 'ar', 'en']) {
    assertNotEquals(lire('retenu_entretien', 'moment_ouvert', l), lire('retenu_entretien', 'sans_moment', l), l)
    // Une notification d'avant (sans portee) lit la verite sans moment.
    assertEquals(lire('retenu_entretien', null, l), lire('retenu_entretien', 'sans_moment', l), l)
    for (const p of ['moment_ouvert', 'sans_moment', null]) {
      assert(!/écrirons|retenu pour|will write|ستخبركم|سنكتب/.test(lire('retenu_entretien', p, l)), `${p}/${l} : promesse`)
    }
  }
  assert(lire('retenu_entretien', 'sans_moment', 'fr').includes('pas un appel automatique'))
  assert(lire('retenu_entretien', 'moment_ouvert', 'fr').includes('choisissez le moment'))
  for (const e of ['candidature_refusee', 'candidature_en_pause']) {
    for (const l of ['fr', 'ar', 'en']) assertNotEquals(lire(e, null, l), lire('retenu_entretien', null, l), `${e}/${l}`)
  }
})

// HORLOGE-ET-LIEU (I1, 13/11/2026) : l'annonce d'un changement d'heure a son propre
// texte de push, vrai (la classe ne change pas, son heure chez la personne si),
// sans prenom ; la forme d'ete, la forme d'hiver, la forme « classe » ; tout autre
// changement de creneau garde la phrase de l'horaire.
Deno.test('creneau_change : le push de l annonce du changement d heure', () => {
  assertEquals(texteDuPush('creneau_change', 'heure_ete', 'fr', 1).texte,
    'L\'heure de votre cours change avec le passage à l\'heure d\'été. Ouvrez l\'application.')
  assertEquals(texteDuPush('creneau_change', 'heure_hiver', 'fr', 1).texte,
    'L\'heure de votre cours change avec le passage à l\'heure d\'hiver. Ouvrez l\'application.')
  assertEquals(texteDuPush('creneau_change', 'heure_classe', 'fr', 1).texte,
    'L\'heure de votre cours change avec un changement d\'heure. Ouvrez l\'application.')
  for (const p of ['heure_ete', 'heure_hiver', 'heure_classe']) {
    assert(!/horaire de la classe/i.test(texteDuPush('creneau_change', p, 'fr', 1).texte), p)
    assert(texteDuPush('creneau_change', p, 'ar', 1).texte !== texteDuPush('creneau_change', 'soi', 'ar', 1).texte, p)
  }
  assertEquals(texteDuPush('creneau_change', 'foyer', 'fr', 1).texte,
    'L\'horaire de la classe change : consultez le nouvel horaire dans l\'application.')
  assert(texteDuPush('creneau_change', 'conversion_refusee', 'fr', 1).texte.includes('La Mecque'))
})

// CY-S2 (03/12/2026) : les neuf evenements du cycle d'une demande de creneau ont leur texte propre, en francais et en
// arabe ; la direction et la famille ne lisent pas la meme phrase ; sur l'ecran verrouille, ni nombre (une alerte
// regroupee pousse une fois, a la premiere, et sa phrase reste vraie quel que soit le nombre), ni heure, ni prenom.
Deno.test('textes du cycle d une demande de creneau : direction et famille, FR et AR', () => {
  const lire = (e: string, l: string) => texteDuPush(e, null, l, 1).texte
  const vus = new Set<string>()
  for (const e of [...CYCLE_DIRECTION, ...CYCLE_FAMILLE]) {
    assert(TEXTES[e], `${e} sans texte`)
    for (const l of ['fr', 'ar']) {
      const t = lire(e, l)
      assertNotEquals(t, GENERIQUE[l as 'fr' | 'ar'], `${e}/${l} : texte generique`)
      assert(!/\d/.test(t), `${e}/${l} : un nombre ou une heure sur l'ecran verrouille`)
      assert(!vus.has(t), `${e}/${l} : meme phrase qu'un autre evenement`)
      vus.add(t)
    }
  }
  // La famille est vouvoyee et lit ce qu'elle a a faire ; la direction lit le fait, jamais « votre demande ».
  for (const e of CYCLE_FAMILLE) assert(/vous|votre|\p{L}+ez\b/iu.test(lire(e, 'fr')), `${e} : la famille est vouvoyee`)
  for (const e of CYCLE_DIRECTION) assert(!/votre demande/i.test(lire(e, 'fr')), `${e} : phrase de la famille`)
  assertEquals(lire('demande_prise_en_charge', 'fr'),
    'La direction étudie votre demande de créneau : suivez-la dans l\'application.')
  assertEquals(lire('creneau_contre_propose', 'fr'),
    'La direction vous propose un autre créneau : répondez dans l\'application avant l\'échéance.')
  // R11 : jamais le nombre de familles, dans aucune langue.
  for (const e of [...CYCLE_DIRECTION, ...CYCLE_FAMILLE]) {
    assert(!/familles|أسر\b/.test(lire(e, 'fr') + lire(e, 'ar')), `${e} : nombre de familles`)
  }
})

// ---------------------------------------------------------------------------
// H14 (18/12/2026) : tous les envois vers un iPhone refuses (403) depuis le 02/12, tous les envois vers Android passes.
// Apple refuse un sujet VAPID qui n'est pas une adresse « mailto: » ou une URL valides ; FCM ne le verifie pas.

/// Le sujet du jeton, lu dans le JWT signe.
async function sujetDuJeton(vapid: Vapid, endpoint: string): Promise<string> {
  const entete = await autorisationVapid(vapid, endpoint, Date.UTC(2026, 11, 18, 12))
  const charge = entete.slice('vapid t='.length).split(',')[0].split('.')[1]
  return JSON.parse(td.decode(depuisBase64Url(charge))).sub
}

Deno.test('H14 sujet VAPID : espaces, guillemets et chevrons retires, adresse nue completee, forme dite', () => {
  assertEquals(sujetVapid('mailto:direction@example.org'), { sujet: 'mailto:direction@example.org', forme: 'tel_quel' })
  assertEquals(sujetVapid('https://rewayahacademy.com'), { sujet: 'https://rewayahacademy.com', forme: 'tel_quel' })
  for (const [brut, attendu] of [
    ['mailto: direction@example.org', 'mailto:direction@example.org'],
    ['mailto:<direction@example.org>', 'mailto:direction@example.org'],
    ['<mailto:direction@example.org>', 'mailto:direction@example.org'],
    ['"mailto:direction@example.org"', 'mailto:direction@example.org'],
    ['MAILTO:direction@example.org', 'mailto:direction@example.org'],
    ['direction@example.org', 'mailto:direction@example.org'],
    [' https://rewayahacademy.com/ ', 'https://rewayahacademy.com/'],
  ]) {
    const s = sujetVapid(brut)!
    assertEquals(s.sujet, attendu, brut)
    assert(s.forme !== 'remplace', brut)
  }
  assertEquals(sujetVapid('mailto: direction@example.org')!.forme, 'corrige')
  assertEquals(sujetVapid(' mailto:direction@example.org ')!.forme, 'tel_quel', 'les bords ne comptent pas')
  // Ce qu'Apple refuse et qu'on ne peut pas corriger : l'adresse du site, dite « remplace ».
  for (const brut of ['https://localhost', 'https://localhost:3000', 'mailto:direction', 'mailto:direction@localhost',
    'https://intranet', 'https://user:mdp@rewayahacademy.com', 'mailto:']) {
    assertEquals(sujetVapid(brut), { sujet: SUJET_DE_SECOURS, forme: 'remplace' }, brut)
  }
  // Ni mailto:, ni https:, ni adresse : erreur de configuration (lireVapid la dit).
  for (const brut of ['Rewayah Academy', 'http://rewayahacademy.com', 'directeur@exemple', '']) {
    assertEquals(sujetVapid(brut), null, brut)
  }
})

Deno.test('H14 lireVapid : le jeton signe porte le sujet corrige, la forme sort sans la valeur', async () => {
  const env = await envVapid()
  const avec = (sujet: string) => lireVapid((n) => ({ ...env, VAPID_SUBJECT: sujet } as Record<string, string>)[n])!
  const corrige = avec('mailto: <direction@example.org>')
  assertEquals(corrige.formeSujet, 'corrige')
  assertEquals(await sujetDuJeton(corrige, 'https://web.push.apple.com/QGx'), 'mailto:direction@example.org')
  const remplace = avec('https://localhost')
  assertEquals(remplace.formeSujet, 'remplace')
  assertEquals(await sujetDuJeton(remplace, 'https://web.push.apple.com/QGx'), SUJET_DE_SECOURS)
  assertEquals(avec(env.VAPID_SUBJECT).formeSujet, 'tel_quel')
})

Deno.test('H14 travailleur : la forme du sujet est dans la reponse, jamais sa valeur', async () => {
  const env = { ...await envVapid(), VAPID_SUBJECT: 'mailto:<secret-de-forme@example.org>' }
  const espion = baseEspion()
  const t = creerTravailleur({ env: (n) => (env as Record<string, string>)[n], base: espion.base })
  const corps = await (await t(requete('secret-de-test'))).text()
  assertEquals(JSON.parse(corps).sujet, 'corrige')
  assert(!corps.includes('secret-de-forme'), 'la valeur du secret ne sort pas')
})

Deno.test('H14 jeton VAPID : un en-tete par service et par heure (Apple), jamais un par envoi', async () => {
  const vapid = await vapidDeTest()
  const cache: CacheJetons = new Map()
  const t0 = Date.UTC(2026, 11, 18, 12)
  const a1 = await autorisationVapidEnCache(vapid, 'https://web.push.apple.com/QGx', t0, cache)
  const a2 = await autorisationVapidEnCache(vapid, 'https://web.push.apple.com/autre', t0 + 59 * 60 * 1000, cache)
  assertEquals(a1, a2, 'meme service, moins d une heure : le meme en-tete')
  const fcm = await autorisationVapidEnCache(vapid, 'https://fcm.googleapis.com/fcm/send/x', t0, cache)
  assertNotEquals(fcm, a1, 'un autre service a son propre jeton (aud)')
  const apres = await autorisationVapidEnCache(vapid, 'https://web.push.apple.com/QGx', t0 + 60 * 60 * 1000, cache)
  assertNotEquals(apres, a1, 'au bout d une heure : un jeton neuf')
  const enArriere = await autorisationVapidEnCache(vapid, 'https://web.push.apple.com/QGx', t0 - 1000, cache)
  assertNotEquals(enArriere, apres, 'horloge qui recule : un jeton neuf')
  // Le jeton servi vit encore au moins 11 heures.
  const charge = JSON.parse(td.decode(depuisBase64Url(a2.slice('vapid t='.length).split(',')[0].split('.')[1])))
  assert(charge.exp * 1000 - (t0 + 59 * 60 * 1000) >= 11 * 3600 * 1000)
})

Deno.test('H14 travailleur : une diffusion vers des iPhone signe un seul jeton', async () => {
  const env = await envVapid()
  const a = await abonne()
  const une = (i: number) =>
    ligne([{ id: `v${i}`, endpoint: `https://web.push.apple.com/QG${i}`, p256dh: a.p256dh, auth: a.authB64 }], { id: `n${i}` })
  const espion = baseEspion([Array.from({ length: 20 }, (_, i) => une(i))])
  const jetons = new Set<string>()
  const f: Fetch = (_u, init) => {
    jetons.add(String((init.headers as Record<string, string>)['Authorization']))
    return Promise.resolve(new Response(null, { status: 201 }))
  }
  const t = creerTravailleur({ env: (n) => env[n], base: espion.base, fetch: f })
  assertEquals((await (await t(requete('secret-de-test'))).json()).envoyes, 20)
  assertEquals(jetons.size, 1)
})

Deno.test('H14 notification d essai : son texte propre, FR, AR et EN, sans nom ni nombre', () => {
  for (const l of ['fr', 'ar', 'en']) {
    const t = texteDuPush('push_essai', null, l, 1).texte
    assertNotEquals(t, GENERIQUE[l === 'ar' ? 'ar' : 'fr'], l)
    assert(!/\d/.test(t), l)
  }
  assert(texteDuPush('push_essai', null, 'fr', 1).texte.startsWith('Notification d\'essai'))
})

Deno.test('H17 remplacant retenu : sa propre phrase, FR et AR ; l equipe garde la phrase generale', () => {
  const equipe = texteDuPush('remplacement_pris', null, 'fr', 1).texte
  assertEquals(equipe, 'Le remplacement est attribué : consultez votre journée dans l\'application.')
  const maintenant = texteDuPush('remplacement_pris', 'remplacant_maintenant', 'fr', 1).texte
  assert(maintenant.includes('entrez dans la salle maintenant'), maintenant)
  assert(texteDuPush('remplacement_pris', 'remplacant', 'fr', 1).texte.startsWith('Une séance vous est confiée'))
  for (const l of ['fr', 'ar']) {
    const vus = new Set(['remplacant_maintenant', 'remplacant', 'sans_eleve', null].map((p) => texteDuPush('remplacement_pris', p, l, 1).texte))
    assertEquals(vus.size, 3, l)
  }
  assertNotEquals(texteDuPush('remplacement_pris', 'remplacant_maintenant', 'ar', 1).texte,
    texteDuPush('remplacement_pris', null, 'ar', 1).texte)
})

Deno.test('H27 seance annulee : le push dit pourquoi, FR, AR et EN ; jamais le texte libre de la direction', () => {
  const sans = (l: string) => texteDuPush('seance_annulee', 'foyer', l, 1).texte
  assertEquals(texteDuPush('seance_annulee', 'foyer', 'fr', 1, null, null, false, 'classe_fermee').texte,
    'Une séance est annulée : la classe est fermée.')
  assertEquals(texteDuPush('seance_annulee', 'classe', 'en', 1, null, null, false, 'classe_fermee').texte,
    'A session is cancelled: the class is closed.')
  assertEquals(texteDuPush('seance_annulee', 'soi', 'ar', 1, null, null, false, 'classe_fermee').texte,
    'أُلغيت حصة: الفصل مغلق.')
  assertEquals(texteDuPush('seance_annulee', 'foyer', 'fr', 1, null, null, false, 'libre').texte,
    'Une séance est annulée : le motif est écrit dans l\'application.')
  for (const code of Object.keys(MOTIFS_ANNULATION)) {
    for (const l of ['fr', 'ar', 'en']) {
      const t = texteDuPush('seance_annulee', 'foyer', l, 1, null, null, false, code).texte
      assertNotEquals(t, sans(l), `${code}/${l}`)
      assert(t.length <= 120, `${code}/${l} : ${t.length}`)
      assert(!EMOJI.test(t) && !/groupe|admin|enseignante|_|[—–]/i.test(t), t)
    }
    // Une langue sans texte propre (le peul ; H28 : l'espagnol et le portugais ont le leur) tombe en francais ; jamais
    // une ligne vide.
    assertEquals(texteDuPush('seance_annulee', 'foyer', 'ff', 1, null, null, false, code),
      texteDuPush('seance_annulee', 'foyer', 'fr', 1, null, null, false, code))
  }
  // Sans motif, code inconnu ou nom d'une propriete d'objet : la phrase d'avant.
  for (const code of [null, '', 'inconnu', 'constructor', '__proto__', 'toString']) {
    for (const l of ['fr', 'ar', 'en']) {
      assertEquals(texteDuPush('seance_annulee', 'foyer', l, 1, null, null, false, code).texte, sans(l), `${code}/${l}`)
    }
  }
  // Le motif ne vaut que pour une seance annulee, et jamais pour un push regroupe (le nombre d'abord).
  assertEquals(texteDuPush('seance_deplacee', 'foyer', 'fr', 1, null, null, false, 'classe_fermee'),
    texteDuPush('seance_deplacee', 'foyer', 'fr', 1))
  assert(texteDuPush('seance_annulee', 'foyer', 'fr', 5, 'seances', null, false, 'classe_fermee').texte.startsWith('5 '))
})

Deno.test('H27 : la charge utile dit le motif quand la ligne le porte', () => {
  const c = JSON.parse(td.decode(chargeUtile(ligne([], { evenement: 'seance_annulee', motif_code: 'classe_fermee' }))))
  assertEquals(c.texte, 'Une séance est annulée : la classe est fermée.')
  const sans = JSON.parse(td.decode(chargeUtile(ligne([], { evenement: 'seance_annulee' }))))
  assertEquals(sans.texte, 'Une séance est annulée : consultez le planning dans l\'application.')
})

// H28 (19/12/2026) : les pushs du remplacement et de l'annulation en espagnol et en portugais (H27, §0 point 7). Le peul
// n'a pas de textes ecrits : il lit le francais.
const H28_ES_PT = ['rappel_cours', 'eleve_absent_annonce',
  // 01/01/2027 : le premier paiement, des le placement dans une classe.
  'paiement_relance',
  'seance_annulee', 'enseignante_absente', 'remplacement_propose', 'remplacement_pris', 'remplacement_designe_admin',
  'remplacement_pre_alerte', 'remplacement_avertissement', 'remplacement_inutile', 'remplacement_personne_en_salle',
  'titulaire_en_retard', 'remplacant_arrive', 'enseignant_sorti_salle', 'seance_reportee', 'seance_reportee_fixee',
  'seance_reportee_sans_date',
]

Deno.test('nouvelle date (25/12/2026) : l\'enseignant et la direction lisent chacun leur geste, dans les cinq langues', () => {
  for (const l of ['fr', 'ar', 'en', 'es', 'pt'] as const) {
    const texte = TEXTES['seance_reportee_sans_date'][l]
    assert(typeof texte === 'function', l)
    assert(texte('classe') !== texte('direction'), l)
    assertEquals(texte(null), texte('direction'), l)
  }
})

Deno.test('H28 : le remplacement et l\'annulation en espagnol et en portugais, les deux ensemble', () => {
  for (const e of H28_ES_PT) {
    assert(TEXTES[e]?.es !== undefined && TEXTES[e]?.pt !== undefined, `${e} sans es ou pt`)
    for (const p of PORTEES) {
      const fr = texteDuPush(e, p, 'fr', 1).texte
      const es = texteDuPush(e, p, 'es', 1).texte
      const pt = texteDuPush(e, p, 'pt', 1).texte
      assertNotEquals(es, fr, `${e}/${p} : es`)
      assertNotEquals(pt, fr, `${e}/${p} : pt`)
      assertNotEquals(es, pt, `${e}/${p} : es et pt`)
      // Le peul lit le francais.
      assertEquals(texteDuPush(e, p, 'ff', 1).texte, fr, `${e}/${p} : ff`)
      // Une portee qui change la phrase francaise change aussi l'espagnole et la portugaise (et l'inverse).
      for (const q of PORTEES) {
        const memeFr = fr === texteDuPush(e, q, 'fr', 1).texte
        assertEquals(es === texteDuPush(e, q, 'es', 1).texte, memeFr, `${e} : ${p} / ${q} en es`)
        assertEquals(pt === texteDuPush(e, q, 'pt', 1).texte, memeFr, `${e} : ${p} / ${q} en pt`)
      }
    }
  }
  // Parite : une ligne a l'espagnol si et seulement si elle a le portugais ; aucune autre ligne ne les a.
  for (const [e, ligne] of Object.entries(TEXTES)) {
    assertEquals(ligne.es !== undefined, ligne.pt !== undefined, `${e} : es sans pt ou pt sans es`)
    assertEquals(ligne.es !== undefined, H28_ES_PT.includes(e), `${e} : es/pt hors de la liste du lot`)
  }
  assertEquals(texteDuPush('remplacement_pris', 'remplacant_maintenant', 'es', 1).texte,
    'Se le confía la sesión: entre en la sala ahora, la sesión ya ha empezado.')
  assertEquals(texteDuPush('remplacement_pris', 'remplacant_maintenant', 'pt', 1).texte,
    'A sessão é-lhe confiada: entre na sala agora, a sessão já começou.')
  assertEquals(texteDuPush('seance_annulee', null, 'es', 1).texte,
    'Una sesión está anulada: consulte el calendario en la aplicación.')
  // Les autres evenements, et les push regroupes, restent en francais.
  assertEquals(texteDuPush('paiement_recu', 'foyer', 'pt', 1), texteDuPush('paiement_recu', 'foyer', 'fr', 1))
  assertEquals(texteDuPush('evenement_inconnu', null, 'es', 1).texte, GENERIQUE.fr)
  assertEquals(texteDuPush('admission_recue', 'direction', 'pt', 3, 'candidatures'),
    texteDuPush('admission_recue', 'direction', 'fr', 3, 'candidatures'))
})

Deno.test('H28 : le motif d\'une seance annulee en espagnol et en portugais', () => {
  assertEquals(texteDuPush('seance_annulee', 'foyer', 'es', 1, null, null, false, 'classe_fermee').texte,
    'Una sesión está anulada: la clase está cerrada.')
  assertEquals(texteDuPush('seance_annulee', 'foyer', 'pt', 1, null, null, false, 'classe_fermee').texte,
    'Uma sessão está anulada: a turma está encerrada.')
  for (const code of Object.keys(MOTIFS_ANNULATION)) {
    const vus = new Set(['fr', 'ar', 'en', 'es', 'pt'].map((l) =>
      texteDuPush('seance_annulee', 'foyer', l, 1, null, null, false, code).texte))
    assertEquals(vus.size, 5, code)
    for (const l of ['es', 'pt']) {
      const t = texteDuPush('seance_annulee', 'foyer', l, 1, null, null, false, code).texte
      assertNotEquals(t, texteDuPush('seance_annulee', 'foyer', l, 1).texte, `${code}/${l}`)
      assert(t.length <= 120 && !EMOJI.test(t) && !/groupe|admin|_|[—–]/i.test(t), t)
    }
  }
})

Deno.test('H28 : le jour et l\'heure en espagnol et en portugais, La Mecque comprise', () => {
  const d = '2026-12-19T19:00:00'
  assertEquals(quandDuPush(d, 'es'), 'sábado 19 de diciembre a las 19:00')
  assertEquals(quandDuPush(d, 'pt'), 'sábado, 19 de dezembro, às 19:00')
  assertEquals(quandDuPush('2026-12-21T08:05:00', 'pt', true), 'segunda-feira, 21 de dezembro, às 08:05, hora de Meca')
  assertEquals(texteDuPush('remplacement_propose', null, 'es', 1, null, d).texte,
    'Se le propone la sustitución del sábado 19 de diciembre a las 19:00: responda en la aplicación.')
  assertEquals(texteDuPush('remplacement_propose', null, 'pt', 1, null, d, true).texte,
    'É-lhe proposta a substituição de sábado, 19 de dezembro, às 19:00, hora de Meca: responda na aplicação.')
  assertEquals(texteDuPush('remplacement_pris', 'remplacant', 'es', 1, null, d, true).texte,
    'Se le confía como sustituto la sesión del sábado 19 de diciembre a las 19:00, hora de La Meca: consulte su jornada.')
  assertEquals(texteDuPush('remplacement_designe_admin', null, 'pt', 1, null, d).texte,
    'A direção designou-o para a substituição de sábado, 19 de dezembro, às 19:00: consulte a sessão.')
  // « Maintenant » reste sans date ; sans date lisible, la phrase sans date.
  for (const l of ['es', 'pt']) {
    assertEquals(texteDuPush('remplacement_pris', 'remplacant_maintenant', l, 1, null, d),
      texteDuPush('remplacement_pris', 'remplacant_maintenant', l, 1))
    assertEquals(texteDuPush('remplacement_propose', null, l, 1, null, 'demain'), texteDuPush('remplacement_propose', null, l, 1))
  }
  // Le peul lit la date en francais.
  assertEquals(texteDuPush('remplacement_propose', null, 'ff', 1, null, d), texteDuPush('remplacement_propose', null, 'fr', 1, null, d))
  // Toute date d'une annee, chaque texte date, avec ou sans La Mecque : longueur tenue, aucun mot interdit.
  for (let jour = 0; jour < 366; jour++) {
    const j = new Date(Date.UTC(2028, 0, 1 + jour)).toISOString().slice(0, 10)
    for (const l of ['es', 'pt']) {
      for (const [e, p] of [['remplacement_propose', null], ['remplacement_pris', 'remplacant'],
        ['remplacement_designe_admin', null]] as [string, string | null][]) {
        for (const mecque of [false, true]) {
          const { texte } = texteDuPush(e, p, l, 1, null, `${j}T23:59:00`, mecque)
          assert(texte.length <= 120, `${j}/${l}/${e}/${mecque} : ${texte.length} « ${texte} »`)
          assert(!/groupe|admin|_|[—–]/i.test(texte), texte)
          assert(texte.includes('23:59'), texte)
          assertEquals(/Meca/.test(texte), mecque, texte)
        }
      }
    }
  }
})

Deno.test('S2b : le push dit le mois rembourse et la reponse a la demande, sans somme', () => {
  const t = (e: string, p: string, l: string, m: string | null) => texteDuPush(e, p, l, 1, null, null, false, m).texte
  for (const l of ['fr', 'ar', 'en']) {
    const textes = [t('acces_suspendu_paiement', 'foyer', l, 'remboursement'), t('acces_suspendu_paiement', 'foyer', l, null),
      t('remboursement_demande', 'foyer', l, 'acceptee'), t('remboursement_demande', 'foyer', l, 'refusee'),
      t('remboursement_demande', 'foyer', l, 'echec'),
      t('remboursement_demande', 'foyer', l, null), t('remboursement_demande', 'direction', l, null)]
    assertEquals(new Set(textes).size, 7, l)
    for (const x of textes) assert(x.length <= 120 && !/[—–\d]/.test(x), x)
  }
  assert(t('acces_suspendu_paiement', 'foyer', 'fr', 'remboursement').startsWith('Votre mois est remboursé'))
  assertEquals(t('acces_suspendu_paiement', 'foyer', 'fr', 'litige'), t('acces_suspendu_paiement', 'foyer', 'fr', null))
})

Deno.test('les avis d\'un cours individuel : jamais « classe », cinq langues, 120 caracteres au plus ; l\'heure d\'ete garde sa phrase', () => {
  for (const evenement of Object.keys(TEXTES_INDIVIDUEL)) {
    for (const l of ['fr', 'ar', 'en', 'es', 'pt']) {
      for (const portee of ['soi', 'foyer', 'classe']) {
        const seul = texteDuPush(evenement, portee, l, 1, null, null, false, null, 'individuel').texte
        assertNotEquals(seul, texteDuPush(evenement, portee, l, 1).texte, `${evenement} ${l} ${portee}`)
        assert(!/classe|\bclass\b|فصل|turma/i.test(seul), seul)
        assert(seul.length <= 120, seul)
      }
    }
  }
  assertEquals(texteDuPush('creneau_change', 'heure_ete', 'fr', 1, null, null, false, null, 'individuel').texte,
    texteDuPush('creneau_change', 'heure_ete', 'fr', 1).texte)
})

Deno.test('un cours individuel pret se dit comme tel sur le telephone ; sans format, le texte d\'avant', () => {
  for (const l of ['fr', 'ar', 'en', 'es', 'pt']) {
    const seul = texteDuPush('classe_validee', null, l, 1, null, null, false, null, 'individuel').texte
    assertNotEquals(seul, texteDuPush('classe_validee', null, l, 1).texte)
    assert(!/classe|\bclass\b|فصل|turma/i.test(seul), seul)
    assertEquals(texteDuPush('classe_validee', null, l, 1, null, null, false, null, 'groupe').texte,
      texteDuPush('classe_validee', null, l, 1).texte)
  }
})

Deno.test('paiement a verifier : la famille lit de ne pas payer deux fois, sans nom ni montant', () => {
  for (const l of ['fr', 'ar', 'en']) {
    const recu = texteDuPush('paiement_recu', 'foyer', l, 1).texte
    const verifier = texteDuPush('paiement_a_verifier', 'foyer', l, 1).texte
    const verifie = texteDuPush('paiement_verifie', 'foyer', l, 1).texte
    assertEquals(new Set([recu, verifier, verifie]).size, 3, l)
    for (const t of [verifier, verifie]) assert(t.length <= 120 && !/[0-9$€_—]/.test(t), t)
  }
  assert(texteDuPush('paiement_a_verifier', 'foyer', 'fr', 1).texte.includes('ne payez pas une seconde fois'))
  assert(texteDuPush('paiement_verifie', 'foyer', 'fr', 1).texte.includes('s\'il reste à payer'))
  // Espagnol et portugais : le francais, comme les autres avis de paiement.
  assertEquals(texteDuPush('paiement_a_verifier', 'foyer', 'es', 1), texteDuPush('paiement_a_verifier', 'foyer', 'fr', 1))
})

Deno.test('cours individuel : une seance annulee dit pourquoi sans jamais dire « classe »', () => {
  const dit = (l: string, code: string) => texteDuPush('seance_annulee', 'foyer', l, 1, null, null, false, code, 'individuel').texte
  assertEquals(dit('fr', 'cours_arrete'), 'Une séance est annulée : le cours individuel est arrêté.')
  for (const code of ['cours_arrete', 'acces_suspendu', 'aucun_eleve']) {
    for (const l of ['fr', 'ar', 'en', 'es', 'pt']) {
      assert(!/\bclasse|\bclass\b|الفصل|\bla clase\b|turma/i.test(dit(l, code)), `${l}/${code} : ${dit(l, code)}`)
    }
  }
})

Deno.test("rappel d'un cours : l'heure de la personne, et un autre texte quand aucun eleve n'est attendu", () => {
  for (const l of ['fr', 'ar', 'en', 'es', 'pt']) {
    const cours = texteDuPush('rappel_cours', 'classe', l, 1, null, '2027-01-02T19:30:00').texte
    const vide = texteDuPush('rappel_cours', 'sans_eleve', l, 1, null, '2027-01-02T19:30:00').texte
    assert(cours.includes('19:30') && vide.includes('19:30') && cours !== vide, `${l} : ${cours} / ${vide}`)
    assert(texteDuPush('rappel_cours', 'foyer', l, 1).texte !== texteDuPush('rappel_cours', 'sans_eleve', l, 1).texte, l)
  }
})
