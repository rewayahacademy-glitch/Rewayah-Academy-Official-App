// IMAGES-MESSAGERIE (16/11/2026) : la logique pure des fonctions Edge
// `message-image-depot`, `message-images-lecture` et `message-images-purge`.
// Aucun appel reseau : `aws4fetch` signe localement.

import { assert, assertEquals, assertRejects } from 'jsr:@std/assert@1'
import { DOMAINES, type LecteurEnvironnement, prefixeSecrets, seauAttendu } from './domaines.ts'
import { signerDepot, signerLecture } from './signature.ts'
import { signatureConfirmationUpload } from './confirmation_hmac.ts'
import {
  annulerDepot,
  cleImageValide,
  debitDe,
  depotTropRecent,
  entreeSecours,
  SONDE_INTERVALLE_MS,
  sondeDue,
  codeErreurR2,
  diagNavigateur,
  enBase64,
  lireDemandeOctets,
  origineSure,
  SECOURS_MINIATURES_MAX,
  verdictDebit,
  DOMAINE_CONFIRMATION_IMAGE,
  enteteConforme,
  estRefus,
  LOT_PURGE,
  LOTS_PURGE_MAX,
  lireDemande,
  lireLotPurge,
  purger,
  refusBase,
  refusDe,
  TAILLE_IMAGE_MAX_OCTETS,
  TAILLE_MINIATURE_MAX_OCTETS,
  TYPES_IMAGE_MESSAGE,
} from './message_image.ts'

const FIL = '3f2504e0-4f89-41d3-9a0c-0305e82c3301'
const IMAGE = '7b1e4a2c-9d63-4f1a-8e55-2c0b6f9a7d10'
const MESSAGE = '0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d'
const HEX32 = 'a'.repeat(32)
const HEX64 = 'b'.repeat(64)

const env: LecteurEnvironnement = (nom) => {
  if (nom === 'R2_BUCKET_SUPPORTS') return 'rewayah-supports'
  for (const domaine of DOMAINES) {
    const p = prefixeSecrets(domaine)
    if (nom === `${p}_ACCOUNT_ID`) return HEX32
    if (nom === `${p}_ACCESS_KEY_ID`) return HEX32
    if (nom === `${p}_SECRET_ACCESS_KEY`) return HEX64
    if (nom === `${p}_BUCKET_NAME`) return seauAttendu(domaine) ?? undefined
    if (nom === `${p}_ENDPOINT`) return `https://${HEX32}.eu.r2.cloudflarestorage.com`
  }
  return undefined
}

function corpsValide(): Record<string, unknown> {
  return {
    action: 'demander',
    message_id: MESSAGE,
    image: { mime: 'image/jpeg', octets: 150000, largeur: 800, hauteur: 600, couleur_moyenne: '#A1B2C3' },
    miniature: { mime: 'image/webp', octets: 8000 },
  }
}

Deno.test('image messagerie : une demande valide est lue, la couleur est normalisee', () => {
  const d = lireDemande(corpsValide())
  assert(!estRefus(d))
  assertEquals(d.messageId, MESSAGE)
  assertEquals(d.couleurMoyenne, '#a1b2c3')
  assertEquals(d.mimeMiniature, 'image/webp')
})

Deno.test('image messagerie : les limites du serveur (2 Mo, 100 Ko, types)', () => {
  const sur = (maj: (c: Record<string, unknown>) => void) => {
    const c = corpsValide()
    maj(c)
    const d = lireDemande(c)
    return estRefus(d) ? d.code : 'ok'
  }
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).octets = TAILLE_IMAGE_MAX_OCTETS)), 'ok')
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).octets = TAILLE_IMAGE_MAX_OCTETS + 1)), 'image_trop_lourde')
  assertEquals(sur((c) => ((c.miniature as Record<string, unknown>).octets = TAILLE_MINIATURE_MAX_OCTETS)), 'ok')
  assertEquals(sur((c) => ((c.miniature as Record<string, unknown>).octets = TAILLE_MINIATURE_MAX_OCTETS + 1)), 'miniature_trop_lourde')
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).mime = 'image/gif')), 'type_refuse')
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).mime = 'image/heic')), 'type_refuse')
  assertEquals(sur((c) => ((c.miniature as Record<string, unknown>).mime = 'application/pdf')), 'type_refuse')
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).octets = 0)), 'demande_invalide')
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).octets = 12.5)), 'demande_invalide')
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).largeur = 0)), 'demande_invalide')
  assertEquals(sur((c) => ((c.image as Record<string, unknown>).couleur_moyenne = 'rouge')), 'demande_invalide')
  assertEquals(sur((c) => (c.message_id = 'pas-un-uuid')), 'demande_invalide')
  assertEquals(sur((c) => delete c.miniature), 'demande_invalide')
  assertEquals(TYPES_IMAGE_MESSAGE, ['image/jpeg', 'image/png', 'image/webp'])
})

Deno.test('image messagerie : un refus porte un code lisible et le bon statut', () => {
  const d = lireDemande({ ...corpsValide(), image: { mime: 'image/gif', octets: 1, largeur: 1, hauteur: 1 } })
  assert(estRefus(d))
  assertEquals([d.code, d.statut], ['type_refuse', 415])
})

Deno.test('image messagerie : chaque refus de la base a son code et son statut', () => {
  const cas: [string, string, number][] = [
    ['ImageMineurRefuse', 'mineur_refuse', 403],
    ['ImageLimiteHoraire', 'limite_horaire', 429],
    ['ImageDejaPourMessage', 'deja_une_image', 409],
    ['ImageIntentionIndisponible', 'depot_indisponible', 410],
    ['ImageDepotEnCours', 'depot_en_cours', 409],
    ['ImageConfirmationNonAutorisee', 'confirmation_mal_reglee', 503],
    ['ImageParametresInvalides', 'demande_invalide', 400],
    ['ImageNonAutorise', 'non_autorise', 403],
    ['ImageMessageIntrouvable', 'non_autorise', 403],
    ['connection terminated unexpectedly', 'depot_impossible', 500],
  ]
  for (const [message, code, statut] of cas) {
    const r = refusBase({ message })
    assertEquals([r.code, r.statut], [code, statut], message)
  }
  assertEquals(refusBase({ code: '42501', message: 'permission denied' }).code, 'non_autorise')
  // Sans message : une panne, jamais un refus qui accuserait la personne.
  assertEquals(refusBase(null).code, 'depot_impossible')
  assertEquals(refusBase({}).statut, 500)
})

Deno.test('image messagerie : une cle est confrontee a la convention fils/<fil>/<uuid>', () => {
  const cle = `fils/${FIL}/${IMAGE}.jpg`
  const mini = `fils/${FIL}/${IMAGE}-min.webp`
  assertEquals(cleImageValide(cle, FIL, false), cle)
  assertEquals(cleImageValide(mini, FIL, true), mini)
  // La miniature n'est pas l'image, et inversement.
  assertEquals(cleImageValide(mini, FIL, false), null)
  assertEquals(cleImageValide(cle, FIL, true), null)
  // Un autre fil, une remontee de chemin, une extension etrangere, un autre prefixe.
  assertEquals(cleImageValide(cle, MESSAGE, false), null)
  assertEquals(cleImageValide(`fils/${FIL}/../${IMAGE}.jpg`, FIL, false), null)
  assertEquals(cleImageValide(`fils/${FIL}/${IMAGE}.gif`, FIL, false), null)
  assertEquals(cleImageValide(`messages/${FIL}/${IMAGE}.jpg`, FIL, false), null)
  assertEquals(cleImageValide(`fils/${FIL}/${IMAGE}.jpg/x`, FIL, false), null)
  assertEquals(cleImageValide(undefined, FIL, false), null)
})

Deno.test('image messagerie : les premiers octets disent le vrai type (JPEG, PNG, WebP)', () => {
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0, 0, 0, 0, 0])
  const webp = new TextEncoder().encode('RIFF\x10\x00\x00\x00WEBPVP8 ')
  const gif = new TextEncoder().encode('GIF89a..........')
  const pdf = new TextEncoder().encode('%PDF-1.7.........')
  assert(enteteConforme('image/jpeg', jpeg))
  assert(enteteConforme('image/png', png))
  assert(enteteConforme('image/webp', webp))
  // Un type annonce qui n'est pas le contenu : refuse, dans tous les sens.
  assert(!enteteConforme('image/png', jpeg))
  assert(!enteteConforme('image/jpeg', webp))
  assert(!enteteConforme('image/webp', png))
  assert(!enteteConforme('image/jpeg', pdf))
  assert(!enteteConforme('image/png', gif))
  assert(!enteteConforme('image/gif', gif))
  assert(!enteteConforme('image/webp', new Uint8Array([0x52, 0x49, 0x46, 0x46])))
  assert(!enteteConforme('image/jpeg', new Uint8Array(0)))
})

Deno.test('image messagerie : le lien de depot est un PUT de 10 minutes vers le seau de la messagerie', async () => {
  const cle = `fils/${FIL}/${IMAGE}.jpg`
  const { url, enTetesExiges, expireDansSecondes } = await signerDepot('pieceJointeMessage', cle, {
    typeMime: 'image/jpeg',
    tailleOctets: 150000,
    typesAutorises: TYPES_IMAGE_MESSAGE,
    tailleMaximaleOctets: TAILLE_IMAGE_MAX_OCTETS,
    dureeSecondes: 600,
    env,
  })
  const u = new URL(url)
  assertEquals(expireDansSecondes, 600)
  assertEquals(u.searchParams.get('X-Amz-Expires'), '600')
  assertEquals(u.pathname, `/rewayah-message-attachments/${cle}`)
  assertEquals(enTetesExiges['content-type'], 'image/jpeg')
  assertEquals(enTetesExiges['content-length'], '150000')
  assert(u.searchParams.get('X-Amz-SignedHeaders')?.includes('content-length'), 'la taille est signee')
  assert(u.searchParams.get('X-Amz-SignedHeaders')?.includes('content-type'), 'le type est signe')
})

Deno.test('image messagerie : un depot au-dela des plafonds ou d\'un autre type ne se signe pas', async () => {
  const cle = `fils/${FIL}/${IMAGE}.jpg`
  await assertRejects(() =>
    signerDepot('pieceJointeMessage', cle, {
      typeMime: 'image/jpeg',
      tailleOctets: TAILLE_IMAGE_MAX_OCTETS + 1,
      typesAutorises: TYPES_IMAGE_MESSAGE,
      tailleMaximaleOctets: TAILLE_IMAGE_MAX_OCTETS,
      env,
    })
  )
  await assertRejects(() =>
    signerDepot('pieceJointeMessage', `fils/${FIL}/${IMAGE}-min.webp`, {
      typeMime: 'image/webp',
      tailleOctets: TAILLE_MINIATURE_MAX_OCTETS + 1,
      typesAutorises: TYPES_IMAGE_MESSAGE,
      tailleMaximaleOctets: TAILLE_MINIATURE_MAX_OCTETS,
      env,
    })
  )
  await assertRejects(() =>
    signerDepot('pieceJointeMessage', cle, {
      typeMime: 'image/gif',
      tailleOctets: 100,
      typesAutorises: TYPES_IMAGE_MESSAGE,
      tailleMaximaleOctets: TAILLE_IMAGE_MAX_OCTETS,
      env,
    })
  )
})

Deno.test('image messagerie : le lien de lecture est un GET d\'une heure', async () => {
  const { url, expireDansSecondes } = await signerLecture('pieceJointeMessage', `fils/${FIL}/${IMAGE}-min.webp`, {
    dureeSecondes: 3600,
    env,
  })
  assertEquals(expireDansSecondes, 3600)
  assertEquals(new URL(url).searchParams.get('X-Amz-Expires'), '3600')
  assert(new URL(url).pathname.startsWith('/rewayah-message-attachments/fils/'))
})

Deno.test('image messagerie : la signature de confirmation porte son propre domaine', async () => {
  const secret = 'secret-de-test-0123456789-0123456789-xx'
  const sha = 'c'.repeat(64)
  const pour = (domaine?: string) => signatureConfirmationUpload(secret, IMAGE, sha, 150000, domaine)
  const image = await pour(DOMAINE_CONFIRMATION_IMAGE)
  assertEquals(image.length, 64)
  // Une signature de bibliotheque (sans domaine) ou de vignette ne confirme pas une image.
  assert(image !== await pour())
  assert(image !== await pour('bibliotheque-vignette-v1'))
  assertEquals(image, await pour(DOMAINE_CONFIRMATION_IMAGE))
})

Deno.test('image messagerie : le lot de purge ecarte toute ligne hors convention', () => {
  const bonne = { id: IMAGE, cle_r2: `fils/${FIL}/${IMAGE}.jpg`, cle_miniature: `fils/${FIL}/${IMAGE}-min.jpg` }
  const lot = lireLotPurge([
    bonne,
    { ...bonne, cle_r2: `private/export/${IMAGE}` },
    { ...bonne, cle_miniature: `fils/${MESSAGE}/${IMAGE}-min.jpg` },
    { ...bonne, id: 'pas-un-uuid' },
    null,
    'x',
  ])
  assertEquals(lot, [bonne])
  assertEquals(lireLotPurge('rien'), [])
})

function ligne(i: number) {
  const id = `00000000-0000-4000-8000-${String(i).padStart(12, '0')}`
  return { id, cle_r2: `fils/${FIL}/${id}.jpg`, cle_miniature: `fils/${FIL}/${id}-min.jpg` }
}

Deno.test('image messagerie : la purge retire les deux objets puis marque la ligne', async () => {
  const supprimes: string[] = []
  const marques: string[][] = []
  let appels = 0
  const bilan = await purger({
    lire: (lot) => {
      assertEquals(lot, LOT_PURGE)
      return Promise.resolve(appels++ === 0 ? [ligne(1), ligne(2)] : [])
    },
    supprimer: (cle) => {
      supprimes.push(cle)
      return Promise.resolve()
    },
    marquer: (ids) => {
      marques.push(ids)
      return Promise.resolve()
    },
  })
  assertEquals(bilan, { retirees: 2, echecs: 0, lots: 1 })
  assertEquals(supprimes.length, 4)
  assertEquals(marques, [[ligne(1).id, ligne(2).id]])
})

Deno.test('image messagerie : un objet impossible a retirer laisse la ligne due', async () => {
  const marques: string[][] = []
  let appels = 0
  const bilan = await purger({
    lire: () => Promise.resolve(appels++ === 0 ? [ligne(1), ligne(2), ligne(3)] : []),
    supprimer: (cle) => cle.includes('0002') ? Promise.reject(new Error('R2')) : Promise.resolve(),
    marquer: (ids) => {
      marques.push(ids)
      return Promise.resolve()
    },
  })
  assertEquals(bilan, { retirees: 2, echecs: 1, lots: 1 })
  assertEquals(marques, [[ligne(1).id, ligne(3).id]])
})

Deno.test('image messagerie : un lot plein est suivi d\'un autre, jamais plus de 25', async () => {
  let lus = 0
  const plein = Array.from({ length: LOT_PURGE }, (_, i) => ligne(i + 1))
  const bilan = await purger({
    lire: () => {
      lus++
      return Promise.resolve(plein)
    },
    supprimer: () => Promise.resolve(),
    marquer: () => Promise.resolve(),
  })
  assertEquals(lus, LOTS_PURGE_MAX)
  assertEquals(bilan.lots, LOTS_PURGE_MAX)
  assertEquals(bilan.retirees, LOTS_PURGE_MAX * LOT_PURGE)
})

Deno.test('image messagerie : un lot sans aucune reussite arrete la boucle', async () => {
  let lus = 0
  const plein = Array.from({ length: LOT_PURGE }, (_, i) => ligne(i + 1))
  const bilan = await purger({
    lire: () => {
      lus++
      return Promise.resolve(plein)
    },
    supprimer: () => Promise.reject(new Error('R2 hors service')),
    marquer: () => Promise.reject(new Error('ne doit pas etre appele')),
  })
  assertEquals(lus, 1)
  assertEquals(bilan, { retirees: 0, echecs: LOT_PURGE, lots: 1 })
})

// C3 PHOTOS DU CHAT (03/12/2026) : le secours par octets.

const U1 = '11111111-1111-4111-8111-111111111111'
const U2 = '22222222-2222-4222-8222-222222222222'

Deno.test('C3 secours : miniatures groupees, dedoublonnees, bornees a 12', () => {
  assertEquals(lireDemandeOctets({ octets: true, image_ids: [U1, U2, U1.toUpperCase()] }), {
    ids: [U1, U2],
    complete: false,
  })
  const trop = Array.from({ length: SECOURS_MINIATURES_MAX + 1 }, () => U1)
  assertEquals(lireDemandeOctets({ octets: true, image_ids: trop }), null)
  assertEquals(lireDemandeOctets({ octets: true, image_ids: [] }), null)
  assertEquals(lireDemandeOctets({ octets: true, image_ids: ['pas-un-uuid'] }), null)
  assertEquals(lireDemandeOctets({ image_ids: [U1] }), null)
})

Deno.test('C3 secours : image complete par image_id', () => {
  assertEquals(lireDemandeOctets({ octets: true, image_id: U2 }), { ids: [U2], complete: true })
  assertEquals(lireDemandeOctets({ octets: true, image_id: 'x' }), null)
})

Deno.test('C3 sonde : seul le code R2 est extrait, jamais le reste', () => {
  assertEquals(
    codeErreurR2('<?xml version="1.0"?><Error><Code>SignatureDoesNotMatch</Code><Message>x</Message></Error>'),
    'SignatureDoesNotMatch',
  )
  assertEquals(codeErreurR2('<Code>a b</Code>'), null)
  assertEquals(codeErreurR2('rien'), null)
})

Deno.test('C3 sonde : origine du navigateur rejouee seulement si sure', () => {
  assertEquals(origineSure('https://app.rewayahacademy.com'), 'https://app.rewayahacademy.com')
  assertEquals(origineSure('http://localhost:8080'), 'http://localhost:8080')
  assertEquals(origineSure('http://evil.example'), null)
  assertEquals(origineSure('https://a.com/chemin'), null)
  assertEquals(origineSure(null), null)
})

Deno.test('C3 secours : base64 par tranches, identique a btoa', () => {
  const petit = new Uint8Array([0, 1, 2, 250, 255])
  assertEquals(enBase64(petit), btoa(String.fromCharCode(...petit)))
  const gros = new Uint8Array(100_000).map((_, i) => i % 256)
  const attendu = btoa(Array.from(gros, (o) => String.fromCharCode(o)).join(''))
  assertEquals(enBase64(gros), attendu)
})

Deno.test('C3 debit : verdict de la base, 429 limite_lecture au-dela du plafond', () => {
  assertEquals(verdictDebit(true), 'permis')
  assertEquals(verdictDebit(false), 'plafond')
  // Une base muette n'est jamais un permis.
  assertEquals(verdictDebit(null), 'panne')
  assertEquals(verdictDebit('true'), 'panne')
  const r = refusDe('limite_lecture')
  assertEquals(r.statut, 429)
  assertEquals(r.code, 'limite_lecture')
})

Deno.test('C3 diag : seul un code court du navigateur entre dans le journal', () => {
  assertEquals(diagNavigateur('http:403'), 'http:403')
  assertEquals(diagNavigateur('erreur:ClientException'), 'erreur:ClientException')
  assertEquals(diagNavigateur('https://r2.example/cle?X-Amz-Signature=abc'), null)
  assertEquals(diagNavigateur('x'.repeat(41)), null)
  assertEquals(diagNavigateur(403), null)
})


Deno.test('C3 debit pondere : une miniature 1 point, une image complete 20 (dans la base)', () => {
  assertEquals(debitDe(false, 12), { p_miniatures: 12, p_completes: 0 })
  assertEquals(debitDe(false, 1), { p_miniatures: 1, p_completes: 0 })
  assertEquals(debitDe(true, 1), { p_miniatures: 0, p_completes: 1 })
})

Deno.test('C3 sonde du serveur : une fois par minute au plus et par instance', () => {
  assertEquals(sondeDue(1_000, null), true)
  assertEquals(sondeDue(1_000 + SONDE_INTERVALLE_MS - 1, 1_000), false)
  assertEquals(sondeDue(1_000 + SONDE_INTERVALLE_MS, 1_000), true)
})

Deno.test('C3 revue du 04/12, point 3 : une lecture R2 en echec est dite, un objet absent est un vide', async () => {
  // Lecture en echec (reseau, delai) : l'image est dite passagere.
  assertEquals(
    await entreeSecours(IMAGE, 'image/jpeg', () => Promise.reject(new Error('lecture impossible'))),
    { id: IMAGE, erreur: 'lecture_passagere' },
  )
  // Objet absent (404) ou vide : rien, c'est un vide prouve.
  assertEquals(await entreeSecours(IMAGE, 'image/jpeg', () => Promise.resolve(null)), null)
  assertEquals(
    await entreeSecours(IMAGE, 'image/jpeg', () => Promise.resolve({ octets: new Uint8Array(0) })),
    null,
  )
  // Trop lourd (erreur de validation) : la meme lecture echouera toujours.
  const tropLourd = Object.assign(new Error('objet trop lourd'), { classe: 'validation' })
  assertEquals(await entreeSecours(IMAGE, 'image/jpeg', () => Promise.reject(tropLourd)), null)
  // Lu : les octets en base64.
  assertEquals(
    await entreeSecours(IMAGE, 'image/png', () => Promise.resolve({ octets: new Uint8Array([1, 2, 3]) })),
    { id: IMAGE, mime: 'image/png', octets_base64: 'AQID' },
  )
})

Deno.test('C3 verification du 04/12 : un depot de moins de 10 minutes ne s\'abandonne pas', () => {
  assert(depotTropRecent(0))
  assert(depotTropRecent(599))
  assert(!depotTropRecent(600))
  assert(!depotTropRecent(86_000))
  // Age absent ou illisible : la base refuse elle-meme (ImageDepotEnCours).
  assert(!depotTropRecent(undefined))
  assert(!depotTropRecent('12'))
  assert(!depotTropRecent(Number.NaN))
})

// Revue adverse finale 3 du 04/12, point 1 : l'ancien client face a la
// nouvelle base. Son « Supprimer » n'appelle que `annuler` ; sous 10 minutes,
// la RPC refuse et l'intention est posee au nom du meme appelant.
Deno.test('annuler : depot trop recent, l\'intention est posee au lieu du 409', async () => {
  const appels: string[] = []
  const issue = await annulerDepot(
    () => {
      appels.push('annuler')
      return Promise.resolve({ data: null, error: { message: 'ImageDepotEnCours', code: '55000' } })
    },
    () => {
      appels.push('poser')
      return Promise.resolve({
        data: { image_id: 'x', etat: 'en_attente', abandon_demande: true },
        error: null,
      })
    },
  )
  assertEquals(appels, ['annuler', 'poser'])
  assertEquals(issue, { retirer: false, corps: { annule: false, abandon_pose: true } })
})

Deno.test('annuler : abandon accepte, les objets partent, sans poser l\'intention', async () => {
  let pose = false
  const issue = await annulerDepot(
    () => Promise.resolve({ data: true, error: null }),
    () => {
      pose = true
      return Promise.resolve({ data: null, error: null })
    },
  )
  assertEquals(pose, false)
  assertEquals(issue, { retirer: true, corps: { annule: true } })
})

Deno.test('annuler : course perdue (faux), rien n\'est retire', async () => {
  const issue = await annulerDepot(
    () => Promise.resolve({ data: false, error: null }),
    () => Promise.reject(new Error('jamais appele')),
  )
  assertEquals(issue, { retirer: false, corps: { annule: false } })
})

Deno.test('annuler : un autre refus que depot_en_cours remonte, sans poser', async () => {
  const issue = await annulerDepot(
    () => Promise.resolve({ data: null, error: { message: 'ImageNonAutorise', code: '42501' } }),
    () => Promise.reject(new Error('jamais appele')),
  )
  assert('refus' in issue)
  if ('refus' in issue) assertEquals(issue.refus.code, 'non_autorise')
})

Deno.test('annuler : depot trop recent, un autre auteur : le refus de l\'intention remonte', async () => {
  const issue = await annulerDepot(
    () => Promise.resolve({ data: null, error: { message: 'ImageDepotEnCours', code: '55000' } }),
    () =>
      Promise.resolve({
        data: null,
        error: { message: 'ImageIntentionIndisponible', code: '42501' },
      }),
  )
  assert('refus' in issue)
  if ('refus' in issue) assertEquals(issue.refus.code, 'depot_indisponible')
})

Deno.test('annuler : depot trop recent mais confirme entre-temps : rien d\'abandonne', async () => {
  const issue = await annulerDepot(
    () => Promise.resolve({ data: null, error: { message: 'ImageDepotEnCours', code: '55000' } }),
    () =>
      Promise.resolve({
        data: { image_id: 'x', etat: 'confirmee', abandon_demande: false },
        error: null,
      }),
  )
  assertEquals(issue, { retirer: false, corps: { annule: false } })
})
