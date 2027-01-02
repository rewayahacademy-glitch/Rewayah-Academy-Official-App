// « Surtout le risque de chevauchement. Le chevauchement entre les paroles des 2
// personnages et les effets sonores du jeu et la parole du prof » (directeur,
// 02/01/2027) : les trois regles de la voix des jeux.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/partie_en_salle.dart';
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu.g.dart';
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/features/livres_classe/histoire_points.dart';
import 'package:rewayah_academy/features/livres_classe/voix_du_jeu.dart';

import '../../support/faux_lecteur_du_jeu.dart';

void main() {
  late FauxLecteurDuJeu son;
  final List<String> dites = phrasesDuJeu.keys
      .where((String k) => k.startsWith('k|'))
      .map((String k) => k.substring(2))
      .take(3)
      .toList();
  String fichier(int i) => phrasesDuJeu['k|${dites[i]}']!;

  setUp(() {
    VoixDuJeu.oublier();
    son = FauxLecteurDuJeu()..dure = true;
  });

  testWidgets('une phrase va au bout ; de celles qui attendent, seule la '
      'derniere se dit', (WidgetTester tester) async {
    final VoixDuJeu v = VoixDuJeu(son);
    for (int i = 0; i < 3; i++) {
      v.dire(QuiPoints.khadija, dites[i]).ignore();
    }
    await tester.pump();
    expect(son.joues, <String>[fichier(0)]);
    expect(son.silences, 0);
    son.finir();
    await tester.pump();
    expect(son.joues, <String>[fichier(0), fichier(2)]);
    son.finir();
    await tester.pump();
    expect(v.parle, isFalse);
    v.dispose();
  });

  testWidgets('« Reecouter » n attend pas', (WidgetTester tester) async {
    final VoixDuJeu v = VoixDuJeu(son);
    v.dire(QuiPoints.khadija, dites[0]).ignore();
    await tester.pump();
    v.nommer('ب', toutDeSuite: true).ignore();
    await tester.pump();
    expect(son.joues.last, lettresDites['ب']);
    v.dispose();
  });

  testWidgets(
    'l enseignant parle : tout se tait, et la lettre se redit quand il '
    'a fini',
    (WidgetTester tester) async {
      final ValueNotifier<bool> professeur = ValueNotifier<bool>(false);
      addTearDown(professeur.dispose);
      final VoixDuJeu v = VoixDuJeu(
        son,
        salle: JeuDeLaSalle(
          partie: ValueNotifier<PartieEnSalle?>(null),
          professeurParle: professeur,
        ),
      );
      FinDuSon? fin;
      v.nommer('ب').then((FinDuSon f) => fin = f).ignore();
      await tester.pump();
      professeur.value = true;
      await tester.pump();
      expect(son.silences, 1);
      // Une phrase, pendant ce temps, se lit : elle ne se dit pas.
      final int avant = son.joues.length;
      await tester.pump(const Duration(seconds: 5));
      expect(son.joues, hasLength(avant));
      professeur.value = false;
      await tester.pump(AppMouvement.jeuApresLeProfesseur ~/ 2);
      // Il reprenait son souffle.
      professeur.value = true;
      await tester.pump(AppMouvement.jeuApresLeProfesseur);
      expect(son.joues, hasLength(avant));
      professeur.value = false;
      await tester.pump(AppMouvement.jeuApresLeProfesseur);
      await tester.pump();
      expect(son.joues, <String>[lettresDites['ب']!, lettresDites['ب']!]);
      son.finir();
      await tester.pump();
      expect(fin, FinDuSon.entendu);
      v.dispose();
    },
  );

  testWidgets(
    'micro ouvert, l appareil de l enseignant ne fait rien entendre',
    (WidgetTester tester) async {
      final ValueNotifier<bool> micro = ValueNotifier<bool>(true);
      addTearDown(micro.dispose);
      final VoixDuJeu v = VoixDuJeu(
        son,
        salle: JeuDeLaSalle(
          partie: ValueNotifier<PartieEnSalle?>(null),
          micOuvert: micro,
        ),
      );
      v.nommer('ب').ignore();
      await tester.pump();
      expect(son.muet, isTrue);
      micro.value = false;
      expect(son.muet, isFalse);
      v.dispose();
    },
  );
}
