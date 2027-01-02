// Le modele de la fiche d'un eleve : ce qu'elle dit et ce qu'elle tait (61),
// la palette des affiches (62), les accords et le fuseau (60). Donnees
// fictives seulement (le depot est public).


import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/fiche_partage/fiche_partage.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/features/fiche_partage/textes_fiche.dart';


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

  group('Accords et fuseau (60, 61)', () {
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
  });
}
