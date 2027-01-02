// C4 CANDIDATS (directeur, 03/12/2026) : le lien du guide de l'enseignant dans chaque courriel ecrit a un candidat, et
// l'accuse de reception d'une candidature (PDF du 01/12, §8 : sans promesse chiffree, sans laisser croire a une acceptation).
// deno test --allow-read supabase/functions/_shared/courriel/
import { assert, assertEquals } from 'jsr:@std/assert@1'
import { composer } from './gabarit.ts'
import { LANGUES, MODELES_CANDIDAT, modelesConnus, rendre } from './modeles.ts'
import { GUIDE } from './outils.ts'


const ECRITES = ['fr', 'en', 'ar', 'es', 'pt']
const DONNEES = { prenom: 'Khadija', jours_avant: 3, expire_le: '2026-12-30T10:00:00Z', date_reponse: '2026-10-14T09:12:00Z',
  formulaire: 'Enseignants 2026', code: 'ABCD-EFGH-JKMN', variante: 'A', creneauxOuverts: true, debut: '2026-12-05T17:00:00Z',
  fuseau: 'Africa/Cairo', jeton_desinscription: 'abc' }

const ligne = (modele: string) => ({ modele, categorie: 'recrutement', essentielle: false, donnees: { ...DONNEES } })

Deno.test('C4 : l adresse du guide est la route reelle de l application, sous son fragment', () => {
  assertEquals(GUIDE, 'https://app.rewayahacademy.com/#/lire/guide-enseignant')
  const routes = Deno.readTextFileSync(new URL('../../../../lib/core/router/routes.dart', import.meta.url))
  assert(routes.includes("static const String lecture = '/lire';"), 'routes : /lire')
  assert(routes.includes("static const String lettreEnseignants = '$lecture/guide-enseignant';"), 'routes : guide')
})

Deno.test('C4 : chaque courriel de candidat porte le lien du guide, une fois, dans chaque langue ecrite', () => {
  for (const m of MODELES_CANDIDAT) assert(modelesConnus.includes(m), `modele inconnu : ${m}`)
  for (const l of ECRITES) {
    for (const m of MODELES_CANDIDAT) {
      const r = rendre(ligne(m), l)
      const { html, texte } = composer(r.contenu)
      const n = html.split(`href="${GUIDE}"`).length - 1
      assertEquals(n, 1, `${l} ${m} : lien du guide`)
      assert(texte.includes(GUIDE), `${l} ${m} : texte brut`)
      // Un seul bouton : le guide n'en ajoute jamais un second.
      assertEquals(r.contenu.blocs.filter((b) => b.type === 'bouton').length, 1, `${l} ${m} : un bouton`)
      assertEquals(r.contenu.langue, l, `${l} ${m} : ecrit a la main`)
      if (l !== 'fr') {
        const g = r.contenu.blocs.find((b) => b.type === 'lien' || b.type === 'bouton')
        assert(g !== undefined)
        assert(!/lisez le guide|Lire le guide/.test(JSON.stringify(r.contenu.blocs)), `${l} ${m} : guide en francais`)
      }
    }
  }
})

Deno.test('C4 : les courriels qui ne sont pas pour un candidat ne recoivent pas le guide', () => {
  // Les invitations et le lien d'inscription : personne sans compte, le guide ne lui ouvre pas encore (revue du 03/12).
  for (const m of ['message_candidat_recu', 'entretien_rappel_direction', 'paiement_recu', 'attente_candidat', 'demande_recue',
    'lien_inscription', 'invitation_candidat_importe', 'invitation_enseignant']) {
    const { html } = composer(rendre(ligne(m), 'fr').contenu)
    assert(!html.includes(GUIDE), m)
  }
})

Deno.test('C4 : accuse de reception, cinq langues, sans delai chiffre ni acceptation', () => {
  for (const l of ECRITES) {
    const r = rendre(ligne('candidature_recue'), l)
    assertEquals(r.contenu.langue, l, `${l} : ecrit a la main`)
    const { html, texte } = composer(r.contenu)
    assert(html.includes(`<html lang="${l}" dir="${l === 'ar' ? 'rtl' : 'ltr'}">`), l)
    const bouton = r.contenu.blocs.find((b) => b.type === 'bouton')
    assert(bouton?.type === 'bouton' && bouton.href === GUIDE, `${l} : le bouton ouvre le guide`)
    // Aucune promesse chiffree : ni « deux jours », ni « 48 heures », ni un nombre de jours.
    assert(!/deux jours|48|two days|\b\d+\s*(jours?|days?|días|dias|heures|hours|horas)\b|يومين|ساعة/i.test(texte), `${l} : delai`)
    // Jamais « acceptee » sans la negation : le texte dit que la candidature n'est pas encore acceptee.
    const pasEncore: Record<string, string> = { fr: 'n’est pas encore acceptée', en: 'is not accepted yet', ar: 'لم يُقبل طلبك بعد',
      es: 'aún no está aceptada', pt: 'ainda não está aceite' }
    assert(texte.includes(pasEncore[l]), `${l} : pas encore acceptee`)
    // Comment joindre l'academie : l'onglet Messages.
    const messages: Record<string, string> = { fr: 'onglet Messages', en: 'Messages tab', ar: '«الرسائل»', es: 'pestaña «Mensajes»',
      pt: 'separador «Mensagens»' }
    assert(texte.includes(messages[l]), `${l} : contact`)
    assert(new TextEncoder().encode(html).length / 1024 < 15, `${l} : trop gros`)
  }
})

Deno.test('R-09 : une langue sans modele recoit la ligne du guide en anglais, son adresse ne bouge pas', () => {
  const r = rendre(ligne('retenu_entretien'), 'sw')
  assertEquals(r.contenu.langue, 'en')
  const lien = r.contenu.blocs.find((b) => b.type === 'lien')
  assert(lien?.type === 'lien', 'lien present')
  assert(lien.texte.startsWith('Before going further'), lien.texte)
  assert(lien.libelle.startsWith('Read the teacher’s guide'), lien.libelle)
  assertEquals(lien.href, GUIDE)
})

Deno.test('C4 : l arabe garde son sens de lecture et le lien du guide', () => {
  const { html } = composer(rendre(ligne('entretien_reserve'), 'ar').contenu)
  assert(html.includes('dir="rtl"') && html.includes('دليل المعلّم') && html.includes(GUIDE))
  assert(LANGUES.ar.guide !== undefined)
})

// CAN-1 (harmonisation du 17/12/2026, lot H4) : aucun delai chiffre dans AUCUN courriel ecrit a un candidat, dans les cinq
// langues. Un candidat a cite « it's said that review take less than 48 hours » : la promesse ne vient pas d'ici, et ce test
// garde qu'elle n'y entre jamais. Admis : l'heure d'un rendez-vous deja fixe (« dans 15 minutes »), qui n'est pas une reponse promise.
Deno.test('CAN-1 : aucun courriel de candidat ne promet un delai chiffre (cinq langues)', () => {
  const delai = /\b\d+\s*(h\b|jours?|semaines?|mois|days?|weeks?|months?|días|dias|semanas|meses|horas?|hours?|heures?)\b|\b48\b|\b72\b|deux jours|trois jours|two days|three days|dos días|três dias|dois dias|يومين|ثلاثة أيام|٤٨|[0-9٠-٩]+\s*(ساعة|ساعات|يوم|أيام|يومًا|أسبوع|أسابيع)/i
  const candidats = [...MODELES_CANDIDAT, 'attente_candidat', 'invitation_candidat_importe', 'lien_inscription', 'invitation_enseignant']
  const variantes = [{}, { creneauxOuverts: false }, { creneauxOuverts: true }]
  const fautes: string[] = []
  for (const l of ECRITES) {
    for (const m of candidats) {
      for (const v of variantes) {
        const r = rendre({ modele: m, categorie: 'recrutement', essentielle: false, donnees: { ...DONNEES, ...v } }, l)
        const { texte } = composer(r.contenu)
        // « dans 15 minutes » / « 15 دقيقة » : un rendez-vous fixe, pas une reponse promise.
        const sansRdv = texte.replace(/\b15\s*(minutes?|min|دقيقة)\b|15 دقيقة/gi, '')
        const m1 = sansRdv.match(delai)
        if (m1) fautes.push(`${l} ${m} ${JSON.stringify(v)} : « ${m1[0]} »`)
      }
    }
  }
  assertEquals(fautes, [])
})
