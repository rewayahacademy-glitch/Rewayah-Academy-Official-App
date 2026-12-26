// Une date qui peut remonter loin dit son annee, sauf cette annee-ci (listes
// sans fin, 25/12/2026 : une liste va maintenant jusqu'a son premier element).
// Sur une ligne, elle est courte : « Aujourd'hui », « Hier », « 23 déc. ».

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  final int annee = DateTime.now().year;

  for (final (AppLocale langue, String fin) in <(AppLocale, String)>[
    (AppLocale.fr, '\u00a0${annee - 1}'),
    (AppLocale.en, ',\u00a0${annee - 1}'),
    (AppLocale.ar, '\u00a0${annee - 1}'),
  ]) {
    test(
      '${langue.languageCode} : l annee seulement quand elle change',
      () async {
        await LocaleSettings.setLocale(langue);
        final DateTime cetteAnnee = DateTime(annee, 3, 5);
        final DateTime avant = DateTime(annee - 1, 3, 5);
        expect(dateAnneeAuBesoin(cetteAnnee), dateDeLAppareil(cetteAnnee));
        expect(dateAnneeAuBesoin(cetteAnnee), isNot(contains('$annee')));
        expect(dateAnneeAuBesoin(avant), '${dateDeLAppareil(avant)}$fin');
        expect(
          dateAnneeAuBesoin(DateTime(annee + 1)),
          contains('${annee + 1}'),
        );
      },
    );
  }

  test('sur une ligne : aujourd hui, hier, le jour, puis l annee', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    // Juste apres minuit : ce sont les jours du calendrier qui comptent.
    final DateTime maintenant = DateTime(2027, 3, 2, 0, 5);
    for (final (DateTime jour, String attendu) in <(DateTime, String)>[
      (DateTime(2027, 3, 2), "Aujourd'hui"),
      (DateTime(2027, 3, 1, 23, 59), 'Hier'),
      (DateTime(2027, 2, 28, 23, 59), '28 févr.'),
      (DateTime(2027), '1er janv.'),
      (DateTime(2026, 12, 31), '31 déc. 2026'),
      (DateTime(2026, 11), '1er nov. 2026'),
    ]) {
      expect(jourCourt(jour, maintenant), attendu);
    }
  });

  test('dans une phrase francaise, le jour perd sa majuscule', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    final DateTime avant = DateTime(annee - 1, 3, 5);
    expect(
      dateDansLaPhrase(dateAnneeAuBesoin(avant)),
      dateAnneeDansLaPhrase(avant),
    );
    expect(dateAnneeAuBesoin(avant)[0], isNot(dateAnneeDansLaPhrase(avant)[0]));
  });
}
