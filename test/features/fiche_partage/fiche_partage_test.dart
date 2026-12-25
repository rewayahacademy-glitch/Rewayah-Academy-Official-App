// La fiche d'un eleve a imprimer ou a partager. Donnees fictives seulement (le
// depot est public).
//
// - 61 : aucune donnee sensible, par le type et par le rendu (aucun nom de
// famille, matricule, telephone, courriel, montant, enseignant, note) ; prenom,
// age et horaire presents.
// - 60 : les quatre scenarios (en classe, sans classe, en pause, suspendu) ;
// paiement, presence, niveau ; le mot de l'enseignant seulement s'il existe.
// - 62 : palette des affiches (contrastes), pied de page a medaillon, billet et
// QR vers le site public, tableaux simples.
// - 59 : feuille A4 et story, la page dediee, ses gestes et ses refus.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/fiche_partage/fiche_partage.dart';
import 'package:rewayah_academy/core/fiche_partage/impression_fiche.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/partage_offre/port_partage_offre.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/features/fiche_partage/bandeau_papier.dart';
import 'package:rewayah_academy/features/fiche_partage/decor_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/decor_papier.dart'
    show SceauPorte;
import 'package:rewayah_academy/features/fiche_partage/feuille_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/fiche_partage_page.dart';
import 'package:rewayah_academy/features/fiche_partage/story_fiche.dart';
import 'package:rewayah_academy/features/fiche_partage/textes_fiche.dart';
import 'package:rewayah_academy/features/partage_offre/rendu_carte.dart';

import '../../fixtures/partage_offre/faux_partage_offre.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/harnais.dart';

/// Une fiche de direction fictive, avec tout ce qui ne doit PAS sortir.
Map<String, dynamic> jsonFiche({
  String? prenom = 'Maryam',
  String etatPaiement = 'paye',
  bool classe = true,
  String? genre = 'female',
  String fuseau = 'Asia/Riyadh',
  String libelleClasse = 'An-Nour',
  String niveau = 'Les bases',
  int creneaux = 2,
  int seances = 4,
}) => <String, dynamic>{
  'identite': <String, dynamic>{
    'id': 'e1',
    'matricule': 'RA-26-9931',
    'prenom': prenom,
    'nom': 'Fictivenom',
    'genre': genre,
    'tranche': 'enfant',
    'etat_compte': 'active',
    'foyer_id': 'f1',
  },
  'tuteur': <String, dynamic>{
    'id': 't1',
    'matricule': 'RA-26-9900',
    'prenom': 'Tuteurprenom',
    'nom': 'Fictivenom',
    'courriel': 'famille@example.test',
    'telephone': '+33 6 12 34 56 78',
  },
  'admission': <String, dynamic>{'age': 8},
  'classes': <Map<String, dynamic>>[
    if (classe)
      <String, dynamic>{
        'id': 'c1',
        'libelle': libelleClasse,
        'fuseau': fuseau,
        'enseignant': <String, dynamic>{
          'id': 'p1',
          'prenom': 'Enseignantprenom',
          'nom': 'Enseignantnom',
        },
        'creneaux': <Map<String, dynamic>>[
          if (creneaux == 2) ...<Map<String, dynamic>>[
            <String, dynamic>{'jour': 1, 'heure': 18, 'minute': 30},
            <String, dynamic>{'jour': 4, 'heure': 18, 'minute': 30},
          ] else
            for (int j = 1; j <= creneaux; j++)
              <String, dynamic>{'jour': j, 'heure': 18, 'minute': 30},
        ],
      },
  ],
  'presences': <String, dynamic>{
    'total': 8,
    'presents': 6,
    'retards': 1,
    'absents': 1,
    'excuses': 0,
    'dernieres': <Map<String, dynamic>>[
      <String, dynamic>{'debut': '2026-12-10T15:30:00Z', 'etat': 'presente'},
      <String, dynamic>{'debut': '2026-12-07T15:30:00Z', 'etat': 'en_retard'},
      <String, dynamic>{'debut': '2026-12-03T15:30:00Z', 'etat': 'absente'},
      <String, dynamic>{'debut': '2026-11-30T15:30:00Z', 'etat': 'presente'},
      <String, dynamic>{'debut': '2026-11-26T15:30:00Z', 'etat': 'excusee'},
      <String, dynamic>{'debut': '2026-11-23T15:30:00Z', 'etat': 'presente'},
    ].take(seances).toList(),
  },
  'progression': <String, dynamic>{'etape': niveau, 'ordre': 1},
  'paiement': <String, dynamic>{
    'etat': etatPaiement,
    'deja_paye': etatPaiement == 'paye',
    'facture': <String, dynamic>{
      'mois': '2026-12-01',
      'total_mineur': 5500,
      'devise': 'USD',
      'statut': 'payee',
    },
  },
};

FicheEleveDirection direction({
  String? prenom = 'Maryam',
  String etatPaiement = 'paye',
  bool classe = true,
  String? genre = 'female',
  String fuseau = 'Asia/Riyadh',
  String libelleClasse = 'An-Nour',
  String niveau = 'Les bases',
  int creneaux = 2,
  int seances = 4,
}) => FicheEleveDirection.depuisJson(
  jsonFiche(
    prenom: prenom,
    etatPaiement: etatPaiement,
    classe: classe,
    genre: genre,
    fuseau: fuseau,
    libelleClasse: libelleClasse,
    niveau: niveau,
    creneaux: creneaux,
    seances: seances,
  ),
)!;

/// Les textes les plus longs attendus en production.
const String prenomLong = 'Abdourahmane-Mouhamadou-Alimou';
const String prenomLongArabe = 'عبد الرحمن محمد عليمو';
const String classeLongue = 'Al-Mounawwara Al-Fajr Al-Moubarak';
const String niveauLong =
    "Mémorisation avancée : sourates longues et révision du Juz' Amma";

/// Un mot d'enseignant long (quatre phrases).
const String motLong =
    'Très bonne semaine : la récitation est régulière et sûre, les règles '
    "d'allongement sont bien tenues. Il reste à revoir la fin de la sourate "
    'An-Naba avant jeudi. Continuez la lecture à voix haute chaque soir, dix '
    'minutes suffisent. Bravo pour les efforts de ce mois.';

/// Des noms de 60 signes, pour le pire cas.
const String prenom60 =
    'Abdourahmane-Mouhamadou-Alimou Ibrahima-Sadio Thierno-Amadou';
const String prenom60Arabe =
    'عبد الرحمن محمد عليمو إبراهيم صاديو تيرنو أمادو بن عبد الله';
const String classe60 =
    'Al-Mounawwara Al-Fajr Al-Moubarak, groupe du samedi matin...';

/// Le pire cas de la feuille : suspendu, noms longs, cinq horaires, six
/// seances, mot long ; [arabe] pour le prenom en lettres arabes.
FichePartage pireCas({bool arabe = false}) => fichePour(
  PhaseEleve.suspendu,
  etatPaiement: 'en_retard',
  prenom: arabe ? prenom60Arabe : prenom60,
  libelleClasse: classe60,
  niveau: niveauLong,
  genre: 'male',
  creneaux: 5,
  seances: 6,
  mot: motLong,
);

final DateTime maintenant = DateTime(2026, 12, 13, 10);

FichePartage fichePour(
  PhaseEleve phase, {
  String etatPaiement = 'paye',
  String? mot,
  String prenom = 'Maryam',
  String libelleClasse = 'An-Nour',
  String niveau = 'Les bases',
  String? genre = 'female',
  int creneaux = 2,
  int seances = 4,
}) {
  final FichePartage f = FichePartage.depuis(
    fiche: direction(
      prenom: prenom,
      etatPaiement: etatPaiement,
      classe: phase != PhaseEleve.accepteSansClasse,
      libelleClasse: libelleClasse,
      niveau: niveau,
      genre: genre,
      creneaux: creneaux,
      seances: seances,
    ),
    phase: phase,
    anneeNaissance: 2017,
    maintenant: maintenant,
  )!;
  return mot == null
      ? f
      : FichePartage(
          prenom: f.prenom,
          age: f.age,
          situation: f.situation,
          classe: f.classe,
          horaires: f.horaires,
          niveau: f.niveau,
          seancesTotal: f.seancesTotal,
          seancesSuivies: f.seancesSuivies,
          dernieresSeances: f.dernieresSeances,
          paiement: f.paiement,
          motEnseignant: mot,
          emiseLe: f.emiseLe,
          feminin: f.feminin,
          personneId: f.personneId,
        );
}

final Uri lien = Uri.parse('https://rewayahacademy.com/fr/');

/// Les mots qui ne doivent jamais etre sur une fiche.
const List<String> interdits = <String>[
  'Fictivenom',
  'RA-26-9931',
  'RA-26-9900',
  'Tuteurprenom',
  'famille@example.test',
  '+33 6 12 34 56 78',
  'Enseignantprenom',
  'Enseignantnom',
  '55',
  'USD',
  r'$',
];

Future<void> monterImage(
  WidgetTester tester,
  Widget image,
  Size taille, {
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = taille;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        home: Directionality(
          textDirection: sens,
          child: Center(child: image),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Tout le texte rendu sous [racine].
String texteRendu(WidgetTester tester) => <String>[
  for (final Text w in tester.widgetList<Text>(find.byType(Text)))
    w.data ?? w.textSpan?.toPlainText() ?? '',
  for (final RichText w in tester.widgetList<RichText>(find.byType(RichText)))
    w.text.toPlainText(),
].join(' | ');

double contraste(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double clair = la > lb ? la : lb;
  final double fonce = la > lb ? lb : la;
  return (clair + 0.05) / (fonce + 0.05);
}

void main() {
  group('Modele (61 : aucune donnee sensible)', () {
    test('prenom, age et horaire ; ni nom, ni matricule, ni contact', () {
      final FichePartage f = fichePour(PhaseEleve.enClasse);
      expect(f.prenom, 'Maryam');
      expect(f.age, 9, reason: '2026 moins 2017');
      expect(f.situation, SituationFiche.enClasse);
      expect(f.classe, 'An-Nour');
      expect(f.horaires, hasLength(2));
      expect(f.horaires.first.minute, 30);
      expect(f.niveau, 'Les bases');
      expect(f.seancesTotal, 8);
      expect(f.seancesSuivies, 7, reason: 'presents et retards');
      expect(f.dernieresSeances, hasLength(4));
      expect(f.paiement, PaiementFichePartage.regle);
      expect(f.motEnseignant, isNull, reason: 'aucune source en production');
    });

    test('sans annee de naissance, l\'age de l\'inscription', () {
      final FichePartage f = FichePartage.depuis(
        fiche: direction(),
        phase: PhaseEleve.enClasse,
        maintenant: maintenant,
      )!;
      expect(f.age, 8);
    });

    test('un acces offert ne se lit pas sur la fiche', () {
      expect(
        fichePour(PhaseEleve.enClasse, etatPaiement: 'exonere').paiement,
        isNull,
      );
      expect(
        fichePour(PhaseEleve.suspendu, etatPaiement: 'en_retard').paiement,
        PaiementFichePartage.enRetard,
      );
      expect(
        fichePour(PhaseEleve.enClasse, etatPaiement: 'a_payer').paiement,
        PaiementFichePartage.aRegler,
      );
    });

    test(
      'un paiement a verifier : jamais « À régler » ; clos, l etat revient',
      () {
        FichePartage de(String? closLe) => FichePartage.depuis(
          fiche: FicheEleveDirection.depuisJson(<String, dynamic>{
            'identite': const <String, dynamic>{'id': 'e1', 'prenom': 'Maryam'},
            'paiement': <String, dynamic>{
              'etat': 'a_payer',
              'a_verifier': <Object>[
                <String, dynamic>{
                  'commande_id': 'c1',
                  'reference': 'RWY-TEST-7',
                  'depuis': '2026-12-24T10:00:00Z',
                  'demande_mineur': 5500,
                  'devise': 'USD',
                  'clos_le': closLe,
                },
              ],
            },
          })!,
          phase: PhaseEleve.enClasse,
          maintenant: maintenant,
        )!;
        expect(de(null).paiement, PaiementFichePartage.aVerifier);
        expect(
          libellePaiement(PaiementFichePartage.aVerifier),
          t.adulte.recharge.aVerifier.pastille,
        );
        expect(
          de('2026-12-25T10:00:00Z').paiement,
          PaiementFichePartage.aRegler,
        );
      },
    );

    test('sans classe : ni classe ni horaire', () {
      final FichePartage f = fichePour(PhaseEleve.accepteSansClasse);
      expect(f.situation, SituationFiche.sansClasse);
      expect(f.classe, isNull);
      expect(f.horaires, isEmpty);
    });

    test('refus : parti, situation inconnue, prenom masque', () {
      expect(
        FichePartage.refus(fiche: direction(), phase: PhaseEleve.parti),
        RefusFiche.parti,
      );
      expect(
        FichePartage.refus(fiche: direction(), phase: PhaseEleve.inconnue),
        RefusFiche.situationInconnue,
      );
      expect(
        FichePartage.refus(
          fiche: direction(prenom: null),
          phase: PhaseEleve.enClasse,
        ),
        RefusFiche.prenomMasque,
      );
      expect(
        FichePartage.depuis(
          fiche: direction(),
          phase: PhaseEleve.parti,
          maintenant: maintenant,
        ),
        isNull,
      );
    });

    test('les dernieres seances disent ce que lit la famille', () {
      final Map<String, dynamic> json = jsonFiche();
      Map<String, dynamic> seance(
        int jour,
        String? mesure, {
        String statut = 'ended',
        int? retard,
        int? minutes,
        String? par,
      }) => <String, dynamic>{
        'id': 's$jour',
        'debut': '2026-12-${jour}T17:00:00Z',
        'statut': statut,
        // L'etat de la salle, le meme pour tous : il ne compte plus.
        'etat': 'sortie',
        'mesure': mesure,
        'retard_minutes': retard,
        'minutes_connectees': minutes,
        'corrige_par': par,
      };
      json['presences'] = <String, dynamic>{
        'total': 4,
        'presents': 1,
        'retards': 1,
        'partiels': 1,
        'absents': 0,
        'excuses': 1,
        'dernieres': <Map<String, dynamic>>[
          seance(20, 'presente', minutes: 60),
          seance(19, 'presente', retard: 6, minutes: 54),
          seance(18, 'partielle', minutes: 23),
          seance(17, null, statut: 'teacher_absent'),
          seance(16, 'excusee', par: 'direction'),
        ],
      };
      final FichePartage f = FichePartage.depuis(
        fiche: FicheEleveDirection.depuisJson(json)!,
        phase: PhaseEleve.enClasse,
        maintenant: maintenant,
      )!;
      expect(f.seancesSuivies, 3);
      expect(
        <String>[
          for (final SeanceFichePartage s in f.dernieresSeances)
            libelleSeance(s, feminin: true).replaceAll('\u00A0', ' '),
        ],
        <String>[
          'Présente',
          'Retard 6 min',
          'Présence partielle · 23 min',
          'Absence excusée · corrigé par la direction',
        ],
      );
    });

    test('un etat de presence inconnu n\'est jamais une absence', () {
      expect(FichePartage.presenceDepuis('quelque_chose'), isNull);
      expect(FichePartage.presenceDepuis('excusee'), PresenceFiche.excusee);
    });
  });

  group('Palette des affiches (62)', () {
    test('textes sur papier et sur violet : 4,5:1 au moins', () {
      final Color papier = AppPaletteFiche.papier.background;
      for (final Color encre in <Color>[
        AppPaletteFiche.papier.onBackground,
        AppPaletteFiche.encreProfonde.debugValue,
        AppPaletteFiche.encreViolette.debugValue,
      ]) {
        expect(contraste(encre, papier), greaterThanOrEqualTo(4.5));
      }
      expect(
        contraste(
          AppPaletteFiche.violet.onBackground,
          AppPaletteFiche.violet.background,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contraste(
          AppPaletteFiche.lavande.onBackground,
          AppPaletteFiche.lavande.background,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contraste(
          AppPaletteFiche.lavandeSurProfond.debugValue,
          AppPaletteFiche.violetProfond.background,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('Feuille A4 (59, 60, 62)', () {
    for (final PhaseEleve phase in <PhaseEleve>[
      PhaseEleve.enClasse,
      PhaseEleve.accepteSansClasse,
      PhaseEleve.enPause,
      PhaseEleve.suspendu,
    ]) {
      testWidgets('${phase.name} : rien ne deborde, rien de sensible', (
        WidgetTester tester,
      ) async {
        final FichePartage f = fichePour(
          phase,
          etatPaiement: phase == PhaseEleve.suspendu ? 'en_retard' : 'paye',
        );
        await monterImage(
          tester,
          FeuilleFiche(fiche: f, lien: lien),
          const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
        );
        expect(tester.takeException(), isNull);
        final String texte = texteRendu(tester);
        for (final String mot in interdits) {
          expect(texte.contains(mot), isFalse, reason: '« $mot » sur la fiche');
        }
        expect(find.text('Maryam'), findsOneWidget);
        // Le haut de tous les papiers : l'age, le jour et qui l'a faite.
        expect(
          find.descendant(
            of: find.byKey(BandeauPapier.cleRappels),
            matching: find.textContaining('9'),
          ),
          findsWidgets,
        );
        expect(find.byType(SceauPorte), findsOneWidget);
        expect(find.byKey(BandeSituation.cle), findsOneWidget);
        expect(find.byKey(PiedMedaillon.cle), findsOneWidget);
        expect(find.byKey(BilletQr.cleQr), findsOneWidget);
        expect(tester.widget<BilletQr>(find.byType(BilletQr)).lien, lien);
        expect(find.byKey(FeuilleFiche.clePaiement), findsOneWidget);
        expect(find.byKey(FeuilleFiche.clePresence), findsOneWidget);
        expect(find.byKey(FeuilleFiche.cleMot), findsNothing);
        // La silhouette de la mosquee est sur la feuille A4, jamais sur la
        // story.
        expect(find.byType(SilhouetteMosquee), findsOneWidget);
        expect(
          find.byKey(FeuilleFiche.cleHoraire),
          phase == PhaseEleve.accepteSansClasse ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets('le mot de l\'enseignant, seulement quand il existe', (
      WidgetTester tester,
    ) async {
      await monterImage(
        tester,
        FeuilleFiche(
          fiche: fichePour(PhaseEleve.enClasse, mot: 'Belle lecture.'),
          lien: lien,
        ),
        const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
      );
      expect(find.byKey(FeuilleFiche.cleMot), findsOneWidget);
      expect(find.text('Belle lecture.'), findsOneWidget);
    });

    testWidgets('acces offert : aucune ligne de paiement', (
      WidgetTester tester,
    ) async {
      await monterImage(
        tester,
        FeuilleFiche(
          fiche: fichePour(PhaseEleve.enClasse, etatPaiement: 'exonere'),
          lien: lien,
        ),
        const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
      );
      expect(find.byKey(FeuilleFiche.clePaiement), findsNothing);
    });

    testWidgets('arabe : la feuille se met en miroir sans deborder', (
      WidgetTester tester,
    ) async {
      await monterImage(
        tester,
        FeuilleFiche(fiche: fichePour(PhaseEleve.enClasse), lien: lien),
        const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
        sens: TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Story (59, 62)', () {
    for (final PhaseEleve phase in <PhaseEleve>[
      PhaseEleve.enClasse,
      PhaseEleve.accepteSansClasse,
      PhaseEleve.enPause,
      PhaseEleve.suspendu,
    ]) {
      testWidgets('${phase.name} : jamais le paiement', (
        WidgetTester tester,
      ) async {
        await monterImage(
          tester,
          StoryFiche(
            fiche: fichePour(phase, etatPaiement: 'en_retard'),
            lien: lien,
          ),
          const Size(StoryFiche.largeur, StoryFiche.hauteur),
        );
        expect(tester.takeException(), isNull);
        final String texte = texteRendu(tester);
        for (final String mot in interdits) {
          expect(texte.contains(mot), isFalse, reason: '« $mot » sur la story');
        }
        expect(texte.contains(t.fichePartage.feuille.paiement.titre), isFalse);
        expect(find.byKey(PiedMedaillon.cle), findsOneWidget);
        expect(find.byKey(BilletQr.cleQr), findsOneWidget);
        // Pas de mosquee sur la story : elle n'est que sur l'A4.
        expect(find.byType(SilhouetteMosquee), findsNothing);
      });
    }
  });

  group('Accords, fuseau, story suspendue (60, 61)', () {
    FichePartage avec({
      String? genre = 'female',
      String fuseau = 'Asia/Riyadh',
    }) => FichePartage.depuis(
      fiche: direction(genre: genre, fuseau: fuseau),
      phase: PhaseEleve.enClasse,
      anneeNaissance: 2017,
      maintenant: maintenant,
    )!;

    test('la presence s\'accorde au genre lu ; inconnu : tournure neutre', () {
      expect(avec().feminin, isTrue);
      expect(avec(genre: 'male').feminin, isFalse);
      expect(avec(genre: null).feminin, isNull);
      expect(
        libellePresence(PresenceFiche.presente, feminin: true),
        'Présente',
      );
      expect(libellePresence(PresenceFiche.absente, feminin: true), 'Absente');
      expect(
        libellePresence(PresenceFiche.presente, feminin: false),
        'Présent',
      );
      expect(libellePresence(PresenceFiche.presente), 'Suivie');
      expect(libellePresence(PresenceFiche.absente), 'Non suivie');
    });

    testWidgets('la feuille ecrit « Présente » pour une eleve', (
      WidgetTester tester,
    ) async {
      await monterImage(
        tester,
        FeuilleFiche(fiche: avec(), lien: lien),
        const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
      );
      expect(find.text('Présente'), findsWidgets);
      expect(find.text('Présent'), findsNothing);
    });

    test('ar : le resume de la presence, du cas zero au pluriel', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      final p = t.fichePartage.feuille.presence;
      // Aucune seance suivie : une phrase, pas « 0 حصة ».
      expect(
        p.resume(suivies: 0, total: '8'),
        'لم تُحضَر أي حصة من \u20688\u2069',
      );
      expect(p.resume(suivies: 1, total: '8'), contains('حصة واحدة'));
      expect(p.resume(suivies: 2, total: '8'), contains('حصتان'));
      expect(p.resume(suivies: 7, total: '8'), startsWith('\u20687\u2069 حصص'));
    });

    test('un autre fuseau que Riyad : « Heure de Paris »', () {
      final FichePartage f = avec(fuseau: 'Europe/Paris');
      expect(f.horaires.first.fuseau, 'Europe/Paris');
      expect(noteFuseau(f.horaires.first.fuseau), 'Heure de Paris');
    });

    testWidgets('story suspendue : place gardee, sans motif de paiement', (
      WidgetTester tester,
    ) async {
      await monterImage(
        tester,
        StoryFiche(
          fiche: fichePour(PhaseEleve.suspendu, etatPaiement: 'en_retard'),
          lien: lien,
        ),
        const Size(StoryFiche.largeur, StoryFiche.hauteur),
      );
      final String texte = texteRendu(tester);
      expect(
        texte.contains(t.fichePartage.feuille.precisions.suspendu),
        isTrue,
      );
      expect(texte.toLowerCase().contains('paiement'), isFalse);
    });

    test('l\'apercu elide « de » devant un prenom a voyelle', () {
      expect(
        t.fichePartage.apercu(dePrenom: deDevant('Aïcha')),
        'Aperçu de la fiche d\'Aïcha',
      );
    });
  });

  group('Textes tres longs : aucun debordement (directeur, 13/12)', () {
    for (final (String langue, String prenom, TextDirection sens)
        in <(String, String, TextDirection)>[
          ('fr', prenomLong, TextDirection.ltr),
          ('ar', prenomLongArabe, TextDirection.rtl),
        ]) {
      for (final PhaseEleve phase in <PhaseEleve>[
        PhaseEleve.enClasse,
        PhaseEleve.suspendu,
      ]) {
        final FichePartage f = fichePour(
          phase,
          prenom: prenom,
          libelleClasse: classeLongue,
          niveau: niveauLong,
          mot: phase == PhaseEleve.enClasse
              ? 'Très bonne semaine, la récitation est régulière et sûre.'
              : null,
        );
        testWidgets('A4 $langue ${phase.name}', (WidgetTester tester) async {
          await monterImage(
            tester,
            FeuilleFiche(fiche: f, lien: lien),
            const Size(FeuilleFiche.largeur, FeuilleFiche.hauteur),
            sens: sens,
          );
          expect(tester.takeException(), isNull);
          expect(find.text(prenom), findsOneWidget);
          expect(find.textContaining(niveauLong), findsWidgets);
        });
        testWidgets('story $langue ${phase.name}', (WidgetTester tester) async {
          await monterImage(
            tester,
            StoryFiche(fiche: f, lien: lien),
            const Size(StoryFiche.largeur, StoryFiche.hauteur),
            sens: sens,
          );
          expect(tester.takeException(), isNull);
          expect(find.text(prenom), findsOneWidget);
          // La story efface des lignes plutot que de reduire le texte ; avec
          // la police de test (plus large que les vraies), le niveau peut
          // s'effacer : sa presence se verifie avec les vraies polices
          // (fiche_partage_taille_test.dart).
        });
      }
    }
  });

  group('Page de la fiche (59)', () {
    Future<_Monte> monter(
      WidgetTester tester, {
      PhaseEleve phase = PhaseEleve.enClasse,
      Object? erreurDossier,
      bool impression = true,
      Size taille = const Size(1440, 1000),
      _Whatsapp? whatsapp,
      Uint8List? png,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = taille;
      addTearDown(tester.view.reset);
      final _Monte m = _Monte(whatsapp?.niveau ?? NiveauPartage.image);
      await tester.pumpWidget(
        hoteRoutant(
          depart: RoutesGestionEleves.fichePour('e1'),
          routes: <RouteBase>[
            GoRoute(
              path: RoutesGestionEleves.ficheEleve,
              builder: (BuildContext _, GoRouterState e) =>
                  FichePartagePage(eleveId: e.pathParameters['eleveId'] ?? ''),
            ),
            GoRoute(
              path: RoutesGestionEleves.eleve,
              builder: (BuildContext _, GoRouterState _) =>
                  const Scaffold(body: Text('dossier')),
            ),
          ],
          surcharges: <Override>[
            portFicheEleveDirectionProvider.overrideWithValue(
              _PortFiche(direction()),
            ),
            portElevesProvider.overrideWithValue(
              erreurDossier != null
                  ? FauxEleves(erreurLecture: erreurDossier)
                  : FauxEleves(
                      dossiers: <String, DossierEleve>{
                        'e1': DossierEleve(
                          phase: phase,
                          signaux: const <SignalEleve>[],
                          journal: const <LigneJournal>[],
                          anneeNaissance: 2017,
                        ),
                      },
                    ),
            ),
            serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
            renduCarteProvider.overrideWithValue((
              GlobalKey _, {
              double echelle = 0,
            }) async {
              m.echelles.add(echelle);
              return png ?? Uint8List.fromList(<int>[137, 80, 78, 71]);
            }),
            imprimerFicheProvider.overrideWithValue(
              impression
                  ? (Uint8List png, String titre) async =>
                        m.impressions.add(titre)
                  : null,
            ),
            portPartageOffreProvider.overrideWithValue(m.partage),
            portEnregistrementFichierProvider.overrideWithValue(
              m.enregistrement,
            ),
            horlogeFicheProvider.overrideWithValue(() => maintenant),
            ...?whatsapp?.surcharges(),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return m;
    }

    String? avis(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(FichePartagePage)))
            .read(avisEphemereProvider);

    testWidgets('ouvrir la page n\'ecrit rien ; Imprimer ouvre l\'impression', (
      WidgetTester tester,
    ) async {
      final _Monte m = await monter(tester);
      expect(find.byKey(ClesFichePartage.apercu), findsOneWidget);
      expect(m.impressions, isEmpty);
      expect(m.partage.appels, isEmpty);
      expect(m.enregistrement.appels, isEmpty);
      expect(m.echelles, <double>[FeuilleFiche.echelleExport]);
      await tester.tap(find.byKey(ClesFichePartage.imprimer));
      await tester.pumpAndSettle();
      expect(m.impressions, hasLength(1));
      expect(avis(tester), t.fichePartage.fait.impression);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('sans impression (hors navigateur) : pas de bouton Imprimer', (
      WidgetTester tester,
    ) async {
      final _Monte m = await monter(tester, impression: false);
      expect(find.byKey(ClesFichePartage.imprimer), findsNothing);
      await tester.tap(find.byKey(ClesFichePartage.enregistrer));
      await tester.pumpAndSettle();
      expect(m.enregistrement.appels.single.nom, 'rewayah-fiche-a4.png');
      expect(avis(tester), t.fichePartage.fait.enregistrement);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('le PDF : une vraie feuille A4', (WidgetTester tester) async {
      final Uint8List image = (await tester.runAsync(() async {
        final ui.PictureRecorder r = ui.PictureRecorder();
        Canvas(r).drawPaint(Paint());
        final ui.Image i = await r.endRecording().toImage(21, 30);
        final ByteData? o = await i.toByteData(format: ui.ImageByteFormat.png);
        return o!.buffer.asUint8List();
      }))!;
      final _Monte m = await monter(tester, png: image);
      await tester.tap(find.byKey(ClesFichePartage.pdf));
      for (int i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(m.enregistrement.appels.single.nom, 'rewayah-fiche.pdf');
      expect(avis(tester), t.fichePartage.fait.pdf);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('story : partager, et un refus du menu se dit en haut', (
      WidgetTester tester,
    ) async {
      final _Monte m = await monter(tester);
      final Finder story = find.byKey(
        ClesFichePartage.format(FormatFiche.story),
      );
      await tester.ensureVisible(story);
      await tester.pumpAndSettle();
      await tester.tap(story);
      await tester.pumpAndSettle();
      expect(m.echelles.last, StoryFiche.echelleExport);
      await tester.tap(find.byKey(ClesFichePartage.partager));
      await tester.pumpAndSettle();
      expect(m.partage.appels.single.nomFichier, 'rewayah-fiche-story.png');
      expect(avis(tester), t.fichePartage.fait.partage);
      m.partage.erreur = const PartageImpossible();
      await tester.tap(find.byKey(ClesFichePartage.partager));
      await tester.pumpAndSettle();
      expect(avis(tester), t.fichePartage.echec.partage);
      await tester.pump(const Duration(seconds: 10));
    });

    group('Envoyer par WhatsApp', () {
      final String message = t.fichePartage.whatsapp.message(
        prenomTuteur: 'Tuteurprenom',
        dePrenom: 'de Maryam',
      );

      testWidgets('apres les gestes existants, sans rien lire avant le '
          'toucher', (WidgetTester tester) async {
        final _Whatsapp w = _Whatsapp();
        await monter(tester, whatsapp: w);
        final Finder bouton = find.byKey(ClesFichePartage.whatsapp);
        expect(bouton, findsOneWidget);
        expect(find.text(t.fichePartage.actions.whatsapp), findsOneWidget);
        // Rangee : Imprimer, le PDF, l'image, puis WhatsApp.
        final Wrap rangee = tester.widget<Wrap>(
          find.ancestor(of: bouton, matching: find.byType(Wrap)).first,
        );
        expect(rangee.children.map((Widget e) => e.key), <Key?>[
          ClesFichePartage.imprimer,
          ClesFichePartage.pdf,
          ClesFichePartage.enregistrer,
          ClesFichePartage.whatsapp,
        ]);
        expect(w.port.lectures, isEmpty);
        expect(w.copies, isEmpty);
        expect(w.onglets, isEmpty);
        // Le numero n'est jamais affiche.
        expect(find.textContaining('600000000'), findsNothing);
        expect(find.byKey(ClesFichePartage.whatsappTexte), findsNothing);
      });

      testWidgets('sans eleves.voir_contact : aucun bouton', (
        WidgetTester tester,
      ) async {
        await monter(tester, whatsapp: _Whatsapp(droit: false));
        expect(find.byKey(ClesFichePartage.whatsapp), findsNothing);
      });

      testWidgets('ordinateur : image copiee, WhatsApp Web avec le message', (
        WidgetTester tester,
      ) async {
        final _Whatsapp w = _Whatsapp();
        await monter(tester, whatsapp: w);
        await tester.tap(find.byKey(ClesFichePartage.whatsapp));
        await tester.pumpAndSettle();
        expect(w.copies, hasLength(1));
        expect(w.port.lectures, <String?>['t1']);
        expect(
          w.onglets.single,
          lienOuvertureWhatsapp(
            '+33600000000',
            SystemeAppareil.autre,
            texte: message,
          ),
        );
        expect(w.onglets.single.queryParameters['text'], message);
        expect(message, endsWith('\n#RA_STAFF\nRewayah Academy'));
        expect(avis(tester), t.fichePartage.whatsapp.copiee);
        await tester.pump(const Duration(seconds: 10));
      });

      testWidgets('ordinateur : copie refusee, la conversation s\'ouvre et '
          'l\'avis renvoie a « Enregistrer l\'image »', (
        WidgetTester tester,
      ) async {
        final _Whatsapp w = _Whatsapp(copieReussie: false);
        await monter(tester, whatsapp: w);
        await tester.tap(find.byKey(ClesFichePartage.whatsapp));
        await tester.pumpAndSettle();
        expect(w.copies, hasLength(1));
        expect(w.onglets, hasLength(1));
        expect(avis(tester), t.fichePartage.whatsapp.copieEchouee);
        await tester.pump(const Duration(seconds: 10));
      });

      testWidgets('ordinateur : onglet bloque, l\'image n\'est pas ecrasee '
          'et l\'avis dit la verite', (WidgetTester tester) async {
        final _Whatsapp w = _Whatsapp(ongletOuvert: false);
        await monter(tester, whatsapp: w);
        await tester.tap(find.byKey(ClesFichePartage.whatsapp));
        await tester.pumpAndSettle();
        expect(w.copies, hasLength(1));
        expect(w.onglets, hasLength(1));
        expect(avis(tester), t.fichePartage.whatsapp.ongletBloque);
        await tester.pump(const Duration(seconds: 10));
      });

      testWidgets('sans numero : rien ne s\'ouvre, l\'avis le dit', (
        WidgetTester tester,
      ) async {
        final _Whatsapp w = _Whatsapp(numero: null);
        await monter(tester, whatsapp: w);
        await tester.tap(find.byKey(ClesFichePartage.whatsapp));
        await tester.pumpAndSettle();
        expect(w.onglets, isEmpty);
        expect(
          avis(tester),
          t.fichePartage.whatsapp.sansNumero(prenomTuteur: 'Tuteurprenom'),
        );
        await tester.pump(const Duration(seconds: 10));
      });

      testWidgets('telephone : le menu de partage avec l\'image et le '
          'message, le contact nomme d\'abord', (WidgetTester tester) async {
        final _Whatsapp w = _Whatsapp(systeme: SystemeAppareil.android);
        final _Monte m = await monter(
          tester,
          whatsapp: w,
          taille: const Size(390, 1400),
        );
        final Finder bouton = find.byKey(ClesFichePartage.whatsapp);
        await tester.ensureVisible(bouton);
        await tester.pumpAndSettle();
        await tester.tap(bouton);
        await tester.pump();
        expect(
          avis(tester),
          t.fichePartage.whatsapp.choisir(prenomTuteur: 'Tuteurprenom'),
        );
        await tester.pumpAndSettle();
        final AppelPartage appel = m.partage.appels.single;
        expect(appel.nomFichier, 'rewayah-fiche-a4.png');
        expect(appel.texte, message);
        expect(appel.lien, isNull);
        // Le partage ne lit pas le numero, et n'ouvre rien d'autre.
        expect(w.port.lectures, isEmpty);
        expect(w.copies, isEmpty);
        await tester.pump(const Duration(seconds: 10));
      });

      testWidgets('telephone : « Ouvrir la conversation (texte seul) »', (
        WidgetTester tester,
      ) async {
        final _Whatsapp w = _Whatsapp(systeme: SystemeAppareil.android);
        final _Monte m = await monter(
          tester,
          whatsapp: w,
          taille: const Size(390, 1400),
        );
        final Finder bouton = find.byKey(ClesFichePartage.whatsappTexte);
        await tester.ensureVisible(bouton);
        await tester.pumpAndSettle();
        await tester.tap(bouton);
        await tester.pumpAndSettle();
        expect(m.partage.appels, isEmpty);
        expect(
          w.fenetres.single,
          lienOuvertureWhatsapp(
            '+33600000000',
            SystemeAppareil.android,
            texte: message,
          ),
        );
        expect(w.onglets, isEmpty);
      });

      testWidgets('telephone sans partage d\'image : texte seul, dit en une '
          'phrase', (WidgetTester tester) async {
        final _Whatsapp w = _Whatsapp(
          systeme: SystemeAppareil.ios,
          niveau: NiveauPartage.lien,
        );
        await monter(tester, whatsapp: w, taille: const Size(390, 1400));
        expect(find.byKey(ClesFichePartage.whatsapp), findsNothing);
        expect(find.byKey(ClesFichePartage.whatsappTexte), findsOneWidget);
        expect(
          find.byKey(ClesFichePartage.whatsappSansFichier),
          findsOneWidget,
        );
      });

      testWidgets('langue de communication arabe : le message en arabe', (
        WidgetTester tester,
      ) async {
        // La langue vient de la fiche ; ici, le destinataire seul.
        final FicheEleveDirection f = FicheEleveDirection.depuisJson(
          jsonFiche()
            ..['identite'] = <String, dynamic>{
              ...(jsonFiche()['identite'] as Map<String, dynamic>),
              'langue_communication': 'ar',
            },
        )!;
        expect(destinataireFiche(f)?.langue, 'ar');
        final Traductions ar = (await tester.runAsync(AppLocale.ar.build))!;
        expect(
          ar.fichePartage.whatsapp.message(
            prenomTuteur: 'Tuteurprenom',
            dePrenom: 'Maryam',
          ),
          startsWith('السلام عليكم ورحمة الله وبركاته'),
        );
      });
    });

    testWidgets('390 : la page tient sur un telephone', (
      WidgetTester tester,
    ) async {
      await monter(tester, taille: const Size(390, 1400));
      expect(tester.takeException(), isNull);
      expect(find.byKey(ClesFichePartage.apercu), findsOneWidget);
    });

    testWidgets('eleve parti : aucune fiche, la phrase le dit', (
      WidgetTester tester,
    ) async {
      final _Monte m = await monter(tester, phase: PhaseEleve.parti);
      expect(find.byKey(FichePartagePage.cleRefus), findsOneWidget);
      expect(find.byKey(ClesFichePartage.apercu), findsNothing);
      expect(m.echelles, isEmpty);
    });

    testWidgets('dossier illisible : situation inconnue, jamais devinee', (
      WidgetTester tester,
    ) async {
      await monter(tester, erreurDossier: StateError('panne'));
      expect(find.byKey(FichePartagePage.cleRefus), findsOneWidget);
      expect(find.text(t.fichePartage.refus.inconnue), findsOneWidget);
    });
  });
}

/// Le numero, le presse-papiers et les ouvertures, sans navigateur.
class _Whatsapp {
  _Whatsapp({
    String? numero = '+33600000000',
    this.droit = true,
    this.copieReussie = true,
    this.ongletOuvert = true,
    this.systeme = SystemeAppareil.autre,
    this.niveau = NiveauPartage.image,
  }) : port = _PortWhatsapp(numero);

  final _PortWhatsapp port;
  final bool droit;
  final bool copieReussie;
  final bool ongletOuvert;
  final SystemeAppareil systeme;
  final NiveauPartage niveau;
  final List<Uint8List> copies = <Uint8List>[];
  final List<Uri> onglets = <Uri>[];
  final List<Uri> fenetres = <Uri>[];

  List<Override> surcharges() => <Override>[
    portWhatsappDirectionProvider.overrideWithValue(port),
    capacitesDirectionProvider.overrideWith(
      (Ref _) async => CapacitesDirection(
        codes: <String>{
          if (droit) CapaciteDirection.elevesVoirContact.code,
          CapaciteDirection.elevesVoir.code,
        },
      ),
    ),
    systemeAppareilProvider.overrideWithValue(systeme),
    copierImageFicheProvider.overrideWithValue((Uint8List png) async {
      copies.add(png);
      return copieReussie;
    }),
    ouvreurOngletProvider.overrideWithValue((Uri lien) async {
      onglets.add(lien);
      return ongletOuvert;
    }),
    ouvreurFenetreProvider.overrideWithValue((Uri lien) async {
      fenetres.add(lien);
      return true;
    }),
  ];
}

class _PortWhatsapp implements PortWhatsappDirection {
  _PortWhatsapp(this.numero);

  final String? numero;
  final List<String?> lectures = <String?>[];

  @override
  Future<FicheWhatsapp> lire(CibleWhatsapp cible) async {
    lectures.add(cible.profilId);
    return FicheWhatsapp(numero: numero);
  }

  @override
  Future<ReponseGeste> demander(String candidatureId, {required String cle}) =>
      throw UnimplementedError();

  @override
  Future<ReponseGeste> ajouter(
    String candidatureId,
    String numero, {
    required String motif,
    required String cle,
  }) => throw UnimplementedError();
}

class _Monte {
  _Monte(NiveauPartage niveau) : partage = FauxPartageOffre(niveau: niveau);

  final List<String> impressions = <String>[];
  final List<double> echelles = <double>[];
  final FauxPartageOffre partage;
  final FauxEnregistrementImage enregistrement = FauxEnregistrementImage();
}

class _PortFiche implements PortFicheEleveDirection {
  _PortFiche(this.fiche);

  final FicheEleveDirection fiche;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async => fiche;

  @override
  Future<ResultatDemandePaiement> demanderPaiement(String eleveId) async =>
      ResultatDemandePaiement.demandee;

  @override
  Future<bool> clorePaiementAVerifier({
    required String commandeId,
    required String motif,
  }) => throw UnimplementedError();
}

/// Les surcharges de la page pour les captures : donnees fictives, rien
/// d'ecrit, rendu et impression simules.
List<Override> surchargesPageFiche() => <Override>[
  portFicheEleveDirectionProvider.overrideWithValue(_PortFiche(direction())),
  portElevesProvider.overrideWithValue(
    FauxEleves(
      dossiers: <String, DossierEleve>{
        'e1': const DossierEleve(
          phase: PhaseEleve.enClasse,
          signaux: <SignalEleve>[],
          journal: <LigneJournal>[],
          anneeNaissance: 2017,
        ),
      },
    ),
  ),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  renduCarteProvider.overrideWithValue(
    (GlobalKey _, {double echelle = 0}) async =>
        Uint8List.fromList(<int>[137, 80, 78, 71]),
  ),
  imprimerFicheProvider.overrideWithValue(
    (Uint8List png, String titre) async {},
  ),
  horlogeFicheProvider.overrideWithValue(() => maintenant),
];

/// Les surcharges du bouton « Envoyer par WhatsApp » pour les captures (numero
/// fictif, droit de lire le contact, partage d'image).
List<Override> surchargesWhatsappFiche(SystemeAppareil systeme) => <Override>[
  ..._Whatsapp(systeme: systeme).surcharges(),
  portPartageOffreProvider.overrideWithValue(FauxPartageOffre()),
];
