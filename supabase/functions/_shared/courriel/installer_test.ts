// H15 (directeur, 18/12/2026 : « il faut ajouter un lien de téléchargement de l'app là où c'est visible surtout pour les
// candidats sans oublier les élèves/famille, tu peux même ajouter le lien sur les e-mails […] Assure-toi que les notifs
// marchent ») : la ligne d'installation de l'application dans les courriels des grandes etapes, et la phrase du courriel de
// repli (une alerte qui part par courriel parce que le push n'atteint pas la personne, migration 20261218500000).
// deno test --allow-read supabase/functions/_shared/courriel/
import { assert, assertEquals } from 'jsr:@std/assert@1'
import { composer } from './gabarit.ts'
import { LANGUES, MODELES_INSTALLER, MODELES_INSTALLER_CANDIDAT, modelesConnus, rendre } from './modeles.ts'
import { GUIDE, INSTALLER } from './outils.ts'

const ECRITES = ['fr', 'en', 'ar', 'es', 'pt']
const DONNEES = { prenom: 'Khadija', debut_local: '2026-12-12T18:00:00', fuseau: 'Europe/Paris', classe: 'Classe Al-Fajr',
  eleves_n: 4, creneauxOuverts: false, session_id: 'b2b20000-0000-0000-0000-000000000201', cycle: 1, minutes: '3',
  enseignant: 'Sayyid Ahmed', secondes: 75 }

const ligne = (modele: string, donnees: Record<string, unknown> = {}, categorie = 'classes') =>
  ({ modele, categorie, essentielle: true, donnees: { ...DONNEES, ...donnees } })

const PORTEES = [{}, { portee: 'foyer' }, { portee: 'soi' }, { portee: 'classe' }]

Deno.test('H15 : l adresse d installation ouvre la route de l application, sous son fragment', () => {
  // CAND-04 : chaque lien vers l'application porte « /#/ ». La route `/installer` est celle du lot H14.
  assertEquals(INSTALLER, 'https://app.rewayahacademy.com/#/installer')
})

Deno.test('H15 : chaque courriel des grandes etapes porte la ligne d installation, une fois, dans chaque langue', () => {
  for (const m of MODELES_INSTALLER) assert(modelesConnus.includes(m), `modele inconnu : ${m}`)
  for (const l of ECRITES) {
    const mots = LANGUES[l].installer
    for (const m of MODELES_INSTALLER) {
      for (const p of PORTEES) {
        const r = rendre(ligne(m, p, MODELES_INSTALLER_CANDIDAT.includes(m) ? 'recrutement' : 'classes'), l)
        const { html, texte } = composer(r.contenu)
        assertEquals(html.split(`href="${INSTALLER}"`).length - 1, 1, `${l} ${m} ${JSON.stringify(p)} : un lien`)
        assert(texte.includes(INSTALLER), `${l} ${m} : texte brut`)
        // Jamais un second bouton : le geste principal du courriel reste le seul.
        assertEquals(r.contenu.blocs.filter((b) => b.type === 'bouton').length, 1, `${l} ${m} : un bouton`)
        const bloc = r.contenu.blocs.find((b) => b.type === 'lien' && b.href === INSTALLER)
        assert(bloc?.type === 'lien')
        const attendu = MODELES_INSTALLER_CANDIDAT.includes(m) ? mots.candidature : mots.cours
        assertEquals(bloc.texte, attendu, `${l} ${m} : la bonne phrase`)
        assertEquals(bloc.libelle, mots.libelle, `${l} ${m} : le bon libelle`)
        // Apres le bouton (le geste principal reste en tete).
        const iBouton = r.contenu.blocs.findIndex((b) => b.type === 'bouton')
        assert(r.contenu.blocs.indexOf(bloc) > iBouton, `${l} ${m} : apres le bouton`)
      }
    }
  }
})

Deno.test('H15 : un candidat ne lit aucune promesse d alerte (son compte ne recoit pas de push)', () => {
  for (const l of ECRITES) {
    for (const m of MODELES_INSTALLER_CANDIDAT) {
      const { texte } = composer(rendre(ligne(m, {}, 'recrutement'), l).contenu)
      assert(!texte.includes(LANGUES[l].installer.cours), `${l} ${m} : phrase des cours`)
      assert(texte.includes(LANGUES[l].installer.candidature), `${l} ${m} : phrase du candidat`)
    }
  }
})

Deno.test('H15 : le guide et l installation cohabitent dans un courriel de candidat (guide d abord)', () => {
  for (const l of ECRITES) {
    for (const m of ['retenu_entretien', 'compte_enseignant_valide']) {
      const blocs = rendre(ligne(m, {}, 'recrutement'), l).contenu.blocs
      const iGuide = blocs.findIndex((b) => (b.type === 'lien' || b.type === 'bouton') && b.href === GUIDE)
      const iInstaller = blocs.findIndex((b) => b.type === 'lien' && b.href === INSTALLER)
      assert(iGuide >= 0 && iInstaller > iGuide, `${l} ${m} : guide ${iGuide}, installation ${iInstaller}`)
    }
  }
})

Deno.test('H15 : les autres courriels ne recoivent pas la ligne', () => {
  for (const m of ['paiement_recu', 'demande_recue', 'seance_annulee', 'message_candidat_recu', 'lien_inscription',
    'invitation_enseignant', 'remplacement_pre_alerte', 'remplacement_personne_en_salle', 'enseignant_sorti_salle']) {
    const { html } = composer(rendre(ligne(m), 'fr').contenu)
    assert(!html.includes(INSTALLER), m)
  }
})

Deno.test('H15 : un courriel de repli dit pourquoi il arrive et donne le lien d installation, dans chaque langue', () => {
  const repli = ['remplacement_pre_alerte', 'remplacement_avertissement', 'remplacement_propose',
    'remplacement_personne_en_salle', 'enseignant_sorti_salle', 'seance_reportee_direction']
  for (const m of repli) assert(modelesConnus.includes(m), `modele inconnu : ${m}`)
  for (const l of ECRITES) {
    const mots = LANGUES[l].installer
    for (const m of repli) {
      const r = rendre(ligne(m, { repli: true, portee: m.includes('salle') || m.endsWith('direction') ? 'direction' : undefined }), l)
      const { html, texte } = composer(r.contenu)
      assertEquals(r.contenu.langue, l, `${l} ${m} : ecrit a la main`)
      assertEquals(html.split(`href="${INSTALLER}"`).length - 1, 1, `${l} ${m} : un lien`)
      assert(texte.includes(mots.repli), `${l} ${m} : la raison du repli`)
      assert(texte.includes(mots.libelleRepli), `${l} ${m} : le libelle du repli`)
      assert(!texte.includes(mots.cours), `${l} ${m} : pas la phrase d invitation`)
      assertEquals(r.contenu.blocs.filter((b) => b.type === 'bouton').length, 1, `${l} ${m} : un bouton`)
      // Court (regle 7) : une phrase.
      assert(mots.repli.split(/[.!?؟]\s/).length === 1 && mots.repli.length < 120, `${l} : une phrase courte`)
    }
  }
})

Deno.test('H15 : un courriel des grandes etapes en repli ne porte qu une ligne, celle du repli', () => {
  const r = rendre(ligne('enseignant_affecte', { repli: true, portee: 'classe' }), 'fr')
  const liens = r.contenu.blocs.filter((b) => b.type === 'lien' && b.href === INSTALLER)
  assertEquals(liens.length, 1)
  assert(liens[0].type === 'lien' && liens[0].texte === LANGUES.fr.installer.repli)
})

Deno.test('H15 : une langue sans modele recoit la ligne en anglais, son adresse ne bouge pas', () => {
  const r = rendre(ligne('tout_est_pret', { portee: 'foyer' }), 'sw')
  assertEquals(r.contenu.langue, 'en')
  const bloc = r.contenu.blocs.find((b) => b.type === 'lien' && b.href === INSTALLER)
  assert(bloc?.type === 'lien' && bloc.texte === LANGUES.en.installer.cours)
})

Deno.test('H15 : l arabe garde son sens de lecture et la ligne d installation', () => {
  const { html } = composer(rendre(ligne('admission_acceptee'), 'ar').contenu)
  assert(html.includes('dir="rtl"') && html.includes('ثبّت التطبيق') && html.includes(INSTALLER))
})

// H17 (18/12/2026) : le remplacant retenu sans push recoit « la seance vous est confiee » en repli, avec sa propre phrase
// et le lien de sa journee ; l'equipe garde la phrase generale (et n'a aucun courriel, courriels.modeles_jamais).
Deno.test('H17 : le courriel de repli du remplacant retenu dit que la seance lui est confiee, dans chaque langue', () => {
  for (const l of ECRITES) {
    const mots = LANGUES[l].installer
    const equipe = rendre(ligne('remplacement_pris'), l).contenu
    for (const portee of ['remplacant_maintenant', 'remplacant']) {
      const r = rendre(ligne('remplacement_pris', { repli: true, portee }), l)
      const { html, texte } = composer(r.contenu)
      assertEquals(r.contenu.langue, l, `${l} ${portee} : ecrit a la main`)
      assert(r.contenu.sujet !== equipe.sujet, `${l} ${portee} : pas le sujet de l equipe`)
      assert(texte.includes(mots.repli), `${l} ${portee} : la raison du repli`)
      assertEquals(r.contenu.blocs.filter((b) => b.type === 'bouton').length, 1, `${l} ${portee} : un bouton`)
      const bouton = r.contenu.blocs.find((b) => b.type === 'bouton')
      assert(bouton?.type === 'bouton' && bouton.href.endsWith('/#/enseignant/journee'), `${l} ${portee} : sa journee`)
      assertEquals(html.split(`href="${INSTALLER}"`).length - 1, 1, `${l} ${portee} : un lien d installation`)
    }
    assert(rendre(ligne('remplacement_pris', { portee: 'remplacant_maintenant' }), l).contenu.sujet
      !== rendre(ligne('remplacement_pris', { portee: 'remplacant' }), l).contenu.sujet, `${l} : deux phrases`)
  }
})
