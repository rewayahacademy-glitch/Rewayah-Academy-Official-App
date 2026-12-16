// ECRAN-CHARGEMENT-1216 (directeur, 16/12/2026) : l'ecran d'ouverture
// (`web/index.html`).
//
// 1. « Je veux juste une animation comme celle dans la salle » : Praxis
//    reprend le mouvement de repos du dessin de reference (`Corps.pas`,
//    `peindrePraxis`, `praxis_pancarte.dart`) : il respire, ses mains suivent,
//    il cligne, il rebondit un peu toutes les 3 s. Le script de la page
//    regroupe les elements du SVG enregistre (pieds, corps, yeux, mains) : ce
//    test verifie que le SVG a bien l'ordre que le script suppose, et que les
//    temps sont ceux du dessin de reference.
// 2. « les phrases que Praxis prononce doivent avoir du sens » : apres la
//    phrase de l'etat, ses conseils pour la classe, les memes que dans
//    l'avant-salle (assets/i18n, t.avantSalle.conseils), dans les trois
//    langues de la page.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';

String _page() => File('web/index.html').readAsStringSync();

String _entre(String texte, String debut, String fin) {
  final int i = texte.indexOf(debut);
  expect(i, greaterThanOrEqualTo(0), reason: debut);
  final int j = texte.indexOf(fin, i + debut.length);
  expect(j, greaterThan(i), reason: fin);
  return texte.substring(i + debut.length, j);
}

/// Une chaine telle que la page l'ecrit entre apostrophes.
String _js(String v) => "'${v.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'";

void main() {
  test('le SVG de Praxis a l ordre que le script suppose : quatre cercles '
      'de pieds, le corps, quatre cercles de mains ; deux yeux, deux '
      'pupilles', () {
    final String bloc = _entre(
      _page(),
      '<!-- praxis:debut (genere par test/core/vivant/entree/praxis_svg_test.dart) -->',
      '<!-- praxis:fin -->',
    );
    for (final String svg
        in bloc.split('</svg>').where((String s) => s.contains('<svg'))) {
      final String dessin = svg.substring(svg.indexOf('</defs>') + 7);
      // Les enfants directs du SVG, dans l'ordre (aucun groupe imbrique hors
      // des <g>, que l'on saute en entier).
      final List<String> enfants = <String>[];
      int i = 0;
      while (i < dessin.length) {
        final int debut = dessin.indexOf('<', i);
        if (debut < 0) break;
        final String nom = RegExp(r'<([a-zA-Z]+)')
            .matchAsPrefix(dessin, debut)!
            .group(1)!;
        int fin;
        if (nom == 'g') {
          int profondeur = 0, k = debut;
          while (true) {
            final int ouvre = dessin.indexOf('<g', k + 1);
            final int ferme = dessin.indexOf('</g>', k + 1);
            if (ouvre >= 0 && ouvre < ferme) {
              profondeur++;
              k = ouvre;
            } else if (profondeur > 0) {
              profondeur--;
              k = ferme;
            } else {
              fin = ferme + 4;
              break;
            }
          }
        } else {
          fin = dessin.indexOf('>', debut) + 1;
        }
        enfants.add(dessin.substring(debut, fin));
        i = fin;
      }
      expect(enfants.length, greaterThan(9));
      for (final String pied in enfants.take(4)) {
        expect(pied, startsWith('<circle transform="matrix(19.5 0 0 8.8 '));
      }
      for (final String main in enfants.skip(enfants.length - 4)) {
        expect(
          main,
          startsWith('<circle transform="matrix(19.5115 0 0 19.5115 '),
        );
      }
      final List<String> corps = enfants.sublist(4, enfants.length - 4);
      final List<int> yeux = <int>[
        for (int k = 0; k < corps.length; k++)
          if (RegExp(r'^<g[^>]*><ellipse [^>]*rx="13"').hasMatch(corps[k])) k,
      ];
      final List<int> pupilles = <int>[
        for (int k = 0; k < corps.length; k++)
          if (RegExp(r'^<g[^>]*><circle [^>]*r="6"').hasMatch(corps[k])) k,
      ];
      expect(yeux.length, 2);
      // Chaque pupille suit son oeil : le script les met dans le meme groupe.
      expect(pupilles, <int>[yeux[0] + 1, yeux[1] + 1]);
    }
  });

  test('le mouvement est celui du dessin de reference, et s arrete sous '
      '« Reduire les animations »', () {
    final String page = _page();
    // Le souffle : sin(2,1 t), une demi-periode de pi / 2,1 s (1 495 ms),
    // 1,2 % (praxis_reference.dart : respire) ; les mains, 2,5 unites.
    expect(
      page,
      contains(
        '#ouverture .px-souffle { animation: px-souffle 1495ms ease-in-out infinite alternate; }',
      ),
    );
    expect(
      page,
      contains(
        '@keyframes px-souffle { from { transform: scale(1, 0.988); } to { transform: scale(1, 1.012); } }',
      ),
    );
    expect(
      page,
      contains(
        '@keyframes px-mains { from { transform: translateY(-2.5px); } to { transform: translateY(2.5px); } }',
      ),
    );
    final String reference = File(
      'lib/core/vivant/entree/praxis_reference.dart',
    ).readAsStringSync();
    expect(reference, contains('math.sin(s.temps * 2.1) * 0.012'));
    expect(reference, contains('math.sin(temps * 2.1) * 2.5'));
    // Le clignement : 1 / 7,5 s, il reste 7 % de l'oeil ; le premier a
    // 1,8 s, puis 1,6 a 5,8 s, un double une fois sur cinq environ.
    expect(
      page,
      contains(
        '#ouverture .px-oeil.cligne { animation: px-cligne 133ms ease-in-out; }',
      ),
    );
    expect(page, contains('50% { transform: scale(1, 0.07); }'));
    expect(
      page,
      contains(
        'var prochain = Math.random() < 0.18 ? 260 : 1600 + Math.random() * 4200;',
      ),
    );
    expect(page, contains('minuterie = setTimeout(cligner, 1800);'));
    expect(reference, contains('_prochainClin = 1.8'));
    expect(
      reference,
      contains('_h.nextDouble() < 0.18 ? 0.26 : 1.6 + _h.nextDouble() * 4.2'),
    );
    expect(reference, contains('clin - dt * 7.5'));
    // Le rebond de la salle : a chaque bout du balancement de la pancarte.
    expect(AppMouvement.balancementPancarte.inMilliseconds ~/ 2, 3000);
    expect(
      page,
      contains(
        '#ouverture .px-rebond { animation: px-rebond 3000ms linear infinite; }',
      ),
    );
    // « Reduire les animations » : rien ne bouge, aucun clignement.
    expect(
      page,
      contains(
        '#ouverture .px-souffle, #ouverture .px-mains, #ouverture .px-rebond,\n'
        '      #ouverture .px-oeil.cligne { animation: none; }',
      ),
    );
    expect(page, contains('if (reduit) return;'));
    // L'animation d'entree de la porte et de la route est partie de la
    // scene qui suit la page (scene_pleine.dart).
    final String scene = File('lib/core/vivant/entree/scene_pleine.dart')
        .readAsStringSync();
    expect(scene, isNot(contains('DecorPeintre')));
    expect(scene, isNot(contains('_porte')));
    // Ni vol vers la porte invisible : la scene pleine l'annonce au
    // theatre ; la page de connexion, qui peint sa porte, n'y touche pas.
    expect(scene, contains('regie.th.sansPorte = true;'));
    expect(
      File('lib/features/connexion/coquille_praxis.dart').readAsStringSync(),
      isNot(contains('sansPorte')),
    );
  });

  test('les phrases : l etat, puis les conseils de Praxis de l avant-salle, '
      'mot pour mot, en francais, en anglais et en arabe', () {
    final String page = _page();
    const List<String> cles = <String>[
      'calme',
      'batterie',
      'chaqueJour',
      'voixHaute',
      'deMemoire',
      'sommeil',
    ];
    for (final String langue in <String>['fr', 'en', 'ar']) {
      final Map<String, dynamic> i18n = jsonDecode(
        File('assets/i18n/$langue.i18n.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final Map<String, dynamic> conseils =
          (i18n['avantSalle'] as Map<String, dynamic>)['conseils']
              as Map<String, dynamic>;
      final String attendu =
          'conseils: [\n          '
          '${cles.map((String c) => _js(conseils[c] as String)).join(',\n          ')}'
          '\n        ]';
      expect(page, contains(attendu), reason: langue);
    }
    // Les phrases qui ne disaient rien de vrai, ou deux fois la meme chose.
    for (final String partie in <String>[
      'Préparation de votre espace',
      'Preparing your space',
      'جارٍ تجهيز مساحتكم',
      'Vous y êtes presque',
      'Almost there',
      'اقتربتم',
    ]) {
      expect(page, isNot(contains(partie)), reason: partie);
    }
    expect(page, contains("presque: 'La mise à jour est presque terminée',"));
    // Le passage a Flutter ne change pas un mot : une fois le code recu, ou
    // apres « Mettre a jour », une seule phrase, celle de l'ecran Flutter.
    expect(
      page,
      contains(
        "if (etat.codeFini) return { cle: 'recue', phrases: [T.ouverture] };",
      ),
    );
    expect(
      page,
      contains(
        "return { cle: etat.codeFini ? 'recue' : 'maj', phrases: [T.miseAJour] };",
      ),
    );
    // Un conseil ne fait jamais glisser le bloc, et ne se dit pas quand le
    // pied est en bas (il descendrait dans la zone sure).
    expect(
      page,
      contains(
        "if (ouverture.getAttribute('data-bloc') !== 'centre') rang = 0;",
      ),
    );
    expect(page, contains("phrase.style.height = phrase.offsetHeight + 'px';"));
  });
}
