import { assertEquals } from 'jsr:@std/assert@1'
import {
  anciensEnseignants,
  doitDifferer,
  droitsEnVigueur,
  elevesAFermerPourPause,
  elevesARetablir,
  enseignantPresent,
  lireMetadonnees,
  metadonneesDuJeton,
  type ParticipantVu,
  profilDeLIdentite,
} from './publication_differee.ts'

const PARLE = { can_publish: true, can_publish_video: false }
const PARLE_ET_MONTRE = { can_publish: true, can_publish_video: true }
const MUET = { can_publish: false, can_publish_video: false }

const enseignant: ParticipantVu = {
  identity: 'ens',
  metadata: metadonneesDuJeton('teacher', PARLE_ET_MONTRE),
  peutPublier: true,
}

function eleve(identity: string, capacites = PARLE, peutPublier = false): ParticipantVu {
  return { identity, metadata: metadonneesDuJeton('student', capacites), peutPublier }
}

Deno.test('un eleve est differe quand l\'enseignant est absent', () => {
  assertEquals(doitDifferer('student', PARLE, 'absent'), true)
  assertEquals(doitDifferer('student', PARLE_ET_MONTRE, 'absent'), true)
})

Deno.test('un eleve n\'est pas differe quand l\'enseignant est la', () => {
  assertEquals(doitDifferer('student', PARLE, 'present'), false)
})

Deno.test('dans le doute (LiveKit muet), la classe parle : pas de jeton differe', () => {
  assertEquals(doitDifferer('student', PARLE, 'inconnue'), false)
})

Deno.test('celui qui conduit et les adultes de l\'institution ne sont jamais differes', () => {
  for (const role of ['teacher', 'admin_visible']) {
    assertEquals(doitDifferer(role, PARLE_ET_MONTRE, 'absent'), false)
  }
})

Deno.test('les roles qui ne publient jamais ne changent pas', () => {
  for (const role of ['guardian_observer', 'masked_controller', 'admin_masked']) {
    assertEquals(doitDifferer(role, MUET, 'absent'), false)
  }
  // Un eleve sans droit de publier n'a rien a differer.
  assertEquals(doitDifferer('student', MUET, 'absent'), false)
})

Deno.test('les metadonnees d\'un eleve portent les droits qu\'il retrouvera', () => {
  assertEquals(JSON.parse(metadonneesDuJeton('student', PARLE)), {
    role: 'student',
    pub: { micro: true, camera: false },
  })
  assertEquals(JSON.parse(metadonneesDuJeton('student', PARLE_ET_MONTRE)), {
    role: 'student',
    pub: { micro: true, camera: true },
  })
  // La camera ne va jamais sans le micro : `can_publish` commande tout.
  assertEquals(
    JSON.parse(metadonneesDuJeton('student', { can_publish: false, can_publish_video: true })),
    { role: 'student', pub: { micro: false, camera: false } },
  )
})

Deno.test('les metadonnees des autres roles ne changent pas de forme', () => {
  assertEquals(metadonneesDuJeton('teacher', PARLE_ET_MONTRE), '{"role":"teacher"}')
  assertEquals(metadonneesDuJeton('guardian_observer', MUET), '{"role":"guardian_observer"}')
})

Deno.test('une metadonnee absente ou illisible ne donne ni role ni droit', () => {
  for (const brut of [null, undefined, '', 'teacher', '[]', '3', '{"role":7}']) {
    assertEquals(lireMetadonnees(brut), { role: '', pub: null })
  }
  assertEquals(lireMetadonnees('{"role":"student","pub":"oui"}'), { role: 'student', pub: null })
  assertEquals(lireMetadonnees('{"role":"student","pub":{"micro":"oui"}}'), {
    role: 'student',
    pub: { micro: false, camera: false },
  })
})

Deno.test('l\'enseignant est present seulement par son role signe, et s\'il n\'est pas parti', () => {
  assertEquals(enseignantPresent([]), false)
  assertEquals(enseignantPresent([eleve('a'), eleve('b')]), false)
  assertEquals(enseignantPresent([eleve('a'), enseignant]), true)
  assertEquals(enseignantPresent([{ ...enseignant, deconnecte: true }]), false)
  // Un observateur, meme adulte, n'ouvre pas les micros.
  assertEquals(
    enseignantPresent([{ identity: 'ctl', metadata: '{"role":"masked_controller"}' }]),
    false,
  )
  assertEquals(enseignantPresent([{ identity: 'x', metadata: null }]), false)
})

Deno.test('sans enseignant dans la salle, personne n\'est retabli', () => {
  assertEquals(elevesARetablir([eleve('a'), eleve('b', PARLE_ET_MONTRE)]), [])
})

Deno.test('a l\'entree de l\'enseignant, chaque eleve differe retrouve SES droits', () => {
  assertEquals(
    elevesARetablir([enseignant, eleve('a'), eleve('b', PARLE_ET_MONTRE)]),
    [
      { identity: 'a', droits: { micro: true, camera: false } },
      { identity: 'b', droits: { micro: true, camera: true } },
    ],
  )
})

Deno.test('un eleve qui publie deja, un observateur ou un parti ne sont pas touches', () => {
  assertEquals(
    elevesARetablir([
      enseignant,
      eleve('deja', PARLE, true),
      { identity: 'tuteur', metadata: '{"role":"guardian_observer"}', peutPublier: false },
      { ...eleve('parti'), deconnecte: true },
      // Jeton d'avant ce lot (aucun droit promis) : rien n'est invente.
      { identity: 'ancien', metadata: '{"role":"student"}', peutPublier: false },
      // Droit inconnu : on ne touche pas.
      { identity: 'flou', metadata: metadonneesDuJeton('student', PARLE) },
    ]),
    [],
  )
})

Deno.test('rejouer la meme salle donne le meme resultat (webhook en double)', () => {
  const salle = [enseignant, eleve('a')]
  assertEquals(elevesARetablir(salle), elevesARetablir(salle))
})

// --- RECITATION-MICRO-SEUL (directeur, 11/11/2026) : les droits, source par source.

Deno.test('droit de publier ferme : ni micro ni camera, quelle que soit la liste', () => {
  assertEquals(droitsEnVigueur({ identity: 'a', peutPublier: false }), {
    micro: false,
    camera: false,
  })
  assertEquals(
    droitsEnVigueur({ identity: 'a', peutPublier: false, sourcesPermises: ['micro', 'camera'] }),
    { micro: false, camera: false },
  )
})

Deno.test('droit de publier sans borne : micro et camera (regle de LiveKit)', () => {
  assertEquals(droitsEnVigueur({ identity: 'a', peutPublier: true }), {
    micro: true,
    camera: true,
  })
})

Deno.test('droit de publier borne : seulement les sources de la liste', () => {
  assertEquals(droitsEnVigueur({ identity: 'a', peutPublier: true, sourcesPermises: ['camera'] }), {
    micro: false,
    camera: true,
  })
  assertEquals(droitsEnVigueur({ identity: 'a', peutPublier: true, sourcesPermises: ['micro'] }), {
    micro: true,
    camera: false,
  })
  // Borne a une source qui n'est ni le micro ni la camera : aucune des deux.
  assertEquals(droitsEnVigueur({ identity: 'a', peutPublier: true, sourcesPermises: [] }), {
    micro: false,
    camera: false,
  })
})

Deno.test('un eleve au micro deja permis n\'est pas « retabli », meme sans camera', () => {
  const microSeul: ParticipantVu = { ...eleve('a', PARLE, true), sourcesPermises: ['micro'] }
  assertEquals(elevesARetablir([enseignant, microSeul]), [])
})

Deno.test('P6 : pendant la pause, un eleve est differe meme si l\'enseignant est la', () => {
  assertEquals(doitDifferer('student', PARLE, 'present', true), true)
  assertEquals(doitDifferer('student', PARLE, 'inconnue', true), true)
  assertEquals(doitDifferer('student', PARLE, 'present', false), false)
  // L'enseignant et les roles qui ne publient pas ne changent pas.
  assertEquals(doitDifferer('teacher', PARLE_ET_MONTRE, 'present', true), false)
  assertEquals(doitDifferer('student', MUET, 'present', true), false)
})

Deno.test('P6 : la pause ferme les eleves ouverts, jamais l\'enseignant', () => {
  const ouvert = eleve('a', PARLE, true)
  const camera = { ...eleve('b', PARLE_ET_MONTRE, true), sourcesPermises: ['camera' as const] }
  const deja = eleve('c', PARLE, false)
  const parti = { ...eleve('d', PARLE, true), deconnecte: true }
  assertEquals(
    elevesAFermerPourPause([enseignant, ouvert, camera, deja, parti]),
    ['a', 'b'],
  )
})

Deno.test('P6 : a la fin de la pause, la regle ordinaire rend le micro', () => {
  // Pendant la pause l'eleve est ferme (peutPublier false) : `elevesARetablir`
  // le rend des que la pause n'est plus lue.
  assertEquals(elevesARetablir([enseignant, eleve('a', PARLE, false)]).map((e) => e.identity), ['a'])
})

// COURS EN DIRECT (directeur, 01/01/2027).
const ID = '0a1b2c3d-0000-4000-8000-000000000001'

Deno.test('la direction visible rend aux eleves le droit de parler ; la visite invisible, jamais', () => {
  const direction = (role: string): ParticipantVu => ({
    identity: `direction-${ID}`,
    metadata: metadonneesDuJeton(role, PARLE_ET_MONTRE),
  })
  assertEquals(elevesARetablir([direction('admin_visible'), eleve('a')]).map((e) => e.identity), ['a'])
  assertEquals(elevesARetablir([direction('admin_masked'), eleve('a')]), [])
})

Deno.test('l\'identite de la direction se lit comme son profil ; une autre chaine, comme rien', () => {
  assertEquals(profilDeLIdentite(`direction-${ID}`), ID)
  assertEquals(profilDeLIdentite(ID), ID)
  assertEquals(profilDeLIdentite('Administration Rewayah'), null)
  assertEquals(profilDeLIdentite(null), null)
})

Deno.test('celui que la direction a remplace sort, et lui seul', () => {
  const nouveau: ParticipantVu = { ...enseignant, identity: 'nouveau' }
  const direction: ParticipantVu = {
    identity: `direction-${ID}`,
    metadata: metadonneesDuJeton('admin_visible', PARLE_ET_MONTRE),
  }
  const salle = [enseignant, nouveau, direction, eleve('a')]
  assertEquals(anciensEnseignants(salle, 'nouveau'), ['ens'])
  assertEquals(anciensEnseignants([nouveau, eleve('a')], 'nouveau'), [])
  assertEquals(anciensEnseignants([{ ...enseignant, deconnecte: true }], 'nouveau'), [])
})

Deno.test('la direction qui donne le cours garde son nom : « direction » dans les metadonnees', () => {
  assertEquals(JSON.parse(metadonneesDuJeton('teacher', PARLE_ET_MONTRE, true)).direction, true)
  assertEquals('direction' in JSON.parse(metadonneesDuJeton('teacher', PARLE_ET_MONTRE)), false)
})
