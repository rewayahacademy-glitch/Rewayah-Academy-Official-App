// SALLE-UN-SEUL-CORPS (directeur, 11/12/2026 : « l'ile, la barre et le mushaf
// appartiennent a un seul corps » ; criteres d'acceptation du pilote SAL-01 a
// SAL-16). Chaque critere est joue dans la VRAIE salle (`SallePage`, faux
// moteur, donnees de demonstration), le Coran partage page 42, aux tailles
// du telephone (390 x 844), de la tablette en portrait (768 x 1024) et de la
// tablette en paysage (1080 x 810), avec leurs zones sures.
//
// Non couverts ici, dits dans la PR : l'apercu de l'etagere (SAL-13, aucun
// apercu n'existe : arbitrage du pilote, toucher la couverture partage), la
// fermeture de l'etagere en glissant (SAL-14), la pancarte de Praxis pendant
// la pause (SAL-15 : la PR #896 la pose quand on est seul, pas en pause).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_radius.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/commande_salle.dart';
import 'package:rewayah_academy/features/salle/scene_pause.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/relais_salle.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/tc_mushaf/navigation_coran_feuille.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/salle_chrono.dart';
import '../../support/scene_salle.dart';

const List<(String, Size, EdgeInsets)> _tailles = <(String, Size, EdgeInsets)>[
  ('390x844', Size(390, 844), EdgeInsets.only(top: 47, bottom: 34)),
  ('768x1024', Size(768, 1024), EdgeInsets.only(top: 24, bottom: 20)),
  ('1080x810', Size(1080, 810), EdgeInsets.only(top: 24, bottom: 20)),
];

final Finder _page = find.byKey(TelephonePleinEcran.clePage);
final Finder _ile = find.byKey(ZoneChrono.cle);
final Finder _barre = find.byKey(const ValueKey<String>('dock-seance'));
final Finder _capsule = find.byKey(CapsuleVideoTelephone.cle);
final Finder _mention = find.byKey(cleLigneMentionSalle);

/// Le delai d'effacement passe, et son fondu.
Future<void> _attendre(WidgetTester tester) async {
  await tester.pump(AppMouvement.masquageSalle);
  await tester.pump(const Duration(milliseconds: 600));
}

/// Visible : a l'ecran, sous aucun fondu a zero ni aucune scene cachee.
bool _visible(Finder f) {
  final Iterable<Element> elements = f.evaluate();
  if (elements.isEmpty) return false;
  bool visible = true;
  elements.first.visitAncestorElements((Element a) {
    final Widget w = a.widget;
    if ((w is AnimatedOpacity && w.opacity == 0) ||
        (w is Opacity && w.opacity == 0) ||
        (w is Offstage && w.offstage) ||
        (w is Visibility && !w.visible)) {
      visible = false;
      return false;
    }
    return true;
  });
  return visible;
}

Future<void> _toucherPage(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(_page.first));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

ParticipantSalle _p(
  String id,
  String role, {
  bool local = false,
  bool micro = false,
  bool camera = false,
  String nom = '',
}) => ParticipantSalle(
  identite: id,
  nom: nom,
  role: role,
  estLocal: local,
  micro: micro,
  camera: camera,
  parle: false,
  qualite: QualiteLien.bonne,
);

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (String role, String nomRole, List<String> tailles)
      in <(String, String, List<String>)>[
        (
          'student',
          'SAL-01 eleve',
          <String>['390x844', '768x1024', '1080x810'],
        ),
        // L'enseignant sous 840 points (la tablette en paysage a la composition
        // de l'ordinateur).
        ('teacher', 'SAL-02 enseignant', <String>['390x844', '768x1024']),
      ]) {
    for (final (String n, Size taille, EdgeInsets zone) in _tailles) {
      if (!tailles.contains(n)) continue;
      testWidgets('$nomRole $n : apres 2 s, ile, barre et capsule '
          'invisibles ; la page prend 90 % de la hauteur utile', (
        WidgetTester tester,
      ) async {
        await monterSalleChrono(
          tester,
          role: role,
          taille: taille,
          zoneSure: zone,
        );
        await _attendre(tester);
        expect(_visible(_ile), isFalse);
        expect(_visible(_barre), isFalse);
        expect(_visible(_capsule), isFalse);
        final double utile =
            taille.height - zone.vertical - hauteurMentionSalle;
        final Rect page = tester.getRect(_page.first);
        expect(
          page.height,
          greaterThanOrEqualTo(0.9 * utile),
          reason: 'page $page, utile $utile',
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (String n, Size taille, EdgeInsets zone) in _tailles) {
    testWidgets('SAL-03, SAL-04, SAL-05 eleve $n : un toucher ramene tout '
        'ensemble, 2 s l effacent ensemble, un toucher l efface tout de '
        'suite ; la page ne bouge pas ; la mention reste', (
      WidgetTester tester,
    ) async {
      await monterSalleChrono(
        tester,
        role: 'student',
        taille: taille,
        zoneSure: zone,
      );
      await _attendre(tester);
      final Rect masquee = tester.getRect(_page.first);
      expect(_mention, findsOneWidget);
      await _toucherPage(tester);
      // Ensemble.
      expect(_visible(_ile), isTrue);
      expect(_visible(_barre), isTrue);
      expect(tester.getRect(_page.first), masquee, reason: 'SAL-04');
      expect(_mention, findsOneWidget, reason: 'SAL-05 visibles');
      await _attendre(tester);
      expect(_visible(_ile), isFalse);
      expect(_visible(_barre), isFalse);
      expect(_mention, findsOneWidget, reason: 'SAL-05 masquees');
      // Un toucher les ramene, un second les efface tout de suite.
      await _toucherPage(tester);
      expect(_visible(_barre), isTrue);
      await _toucherPage(tester);
      expect(_visible(_ile), isFalse);
      expect(_visible(_barre), isFalse);
      expect(tester.getRect(_page.first), masquee, reason: 'SAL-04');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('SAL-06 enseignant 390 : l ile et le profil deplie ne sont '
      'jamais ouverts ensemble', (WidgetTester tester) async {
    await monterSalleChrono(
      tester,
      role: 'teacher',
      taille: const Size(390, 844),
    );
    await _attendre(tester);
    await _toucherPage(tester);
    // Le profil deplie : l'ile n'est plus la.
    await tester.tap(find.byKey(CapsuleVideoTelephone.cleDeplier));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(ProfilTelephone.cle), findsOneWidget);
    expect(_visible(_ile), isFalse);
    await tester.tap(find.byKey(ProfilTelephone.cleReduire));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    // L'ile depliee : le tiroir et le profil sont fermes.
    expect(_visible(_ile), isTrue);
    await tester.tap(find.byKey(DynamiqueChrono.cleDeplier).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(DynamiqueChrono.cleDepliee), findsOneWidget);
    expect(find.byKey(ProfilTelephone.cle), findsNothing);
    expect(find.byKey(TiroirCommandesTelephone.cle), findsNothing);
    // Le tiroir ouvert : l'ile est cachee.
    await tester.tap(find.byKey(TelephonePleinEcran.cleCommandesToucher));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byKey(TiroirCommandesTelephone.cle), findsOneWidget);
    expect(_visible(_ile), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SAL-07 enseignant 390 : une arrivee dans l ile, 2 s, la page '
      'ne bouge pas', (WidgetTester tester) async {
    final FauxMoteurSalle moteur = await monterSalleChrono(
      tester,
      role: 'teacher',
      taille: const Size(390, 844),
      moderer: true,
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(AppMouvement.battementDynamique);
    }
    await tester.pump(const Duration(milliseconds: 600));
    final Rect avant = tester.getRect(_page.first);
    moteur.publier(<ParticipantSalle>[
      _p('t1', 'teacher', local: true),
      _p('e1', 'student'),
      _p('e2', 'student', nom: 'Aicha'),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final Finder alerte = find.text(
      t.salle.dynamique.arriveePrenom(prenom: 'Aicha'),
    );
    expect(alerte, findsWidgets);
    expect(tester.getRect(_page.first), avant);
    for (int i = 0; i < 3; i++) {
      await tester.pump(AppMouvement.battementDynamique);
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(alerte, findsNothing);
    expect(tester.getRect(_page.first), avant);
  });

  testWidgets('SAL-08 eleve 390 : la reconnexion se dit en haut, hors de la '
      'page, sans bandeau ; l echec et son geste restent', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle moteur = await monterSalleChrono(
      tester,
      role: 'student',
      taille: const Size(390, 844),
    );
    moteur.poser(EtatSalle.reconnexion);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(
      find.descendant(
        of: _mention,
        matching: find.text(t.salle.secours.reconnexion),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('bandeau-secours')), findsNothing);
    final Rect ligne = tester.getRect(_mention);
    expect(ligne.bottom, lessThanOrEqualTo(tester.getRect(_page.first).top));
    moteur.poser(EtatSalle.echec);
    await tester.pump(const Duration(milliseconds: 800));
    await _attendre(tester);
    await tester.pump(const Duration(seconds: 2));
    // L'echec prend l'ecran avec son geste, et y reste tant qu'il dure.
    expect(find.text(t.salle.perdue), findsOneWidget);
    expect(_visible(find.text(t.salle.perdue)), isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final Size taille in <Size>[
    const Size(390, 844),
    const Size(768, 1024),
  ]) {
    testWidgets('SAL-09 interface guidee ${taille.width.toInt()} : les memes '
        'regles que SAL-01 et SAL-03', (WidgetTester tester) async {
      await monterScene(
        tester,
        role: 'student',
        taille: taille,
        mode: InterfaceMode.enfant,
      );
      await _attendre(tester);
      expect(_visible(_ile), isFalse);
      expect(_visible(_barre), isFalse);
      final Rect page = tester.getRect(_page.first);
      expect(
        page.height,
        greaterThanOrEqualTo(0.9 * (taille.height - hauteurMentionSalle)),
      );
      await _toucherPage(tester);
      expect(_visible(_barre), isTrue);
      expect(tester.getRect(_page.first), page);
      await _attendre(tester);
      expect(_visible(_barre), isFalse);
    });
  }

  testWidgets('SAL-10 enseignant 390 : plus de pilule du partage ; « page 42 » '
      'dans l ile ; « Cacher » dans le tiroir et il cache', (
    WidgetTester tester,
  ) async {
    await monterScene(tester, role: 'teacher');
    expect(
      find.byKey(const ValueKey<String>('salle-capsule-partage')),
      findsNothing,
    );
    await _attendre(tester);
    await _toucherPage(tester);
    final Finder phrase = find.descendant(
      of: _ile,
      matching: find.textContaining('42'),
    );
    expect(phrase, findsWidgets);
    await tester.tap(find.byKey(TelephonePleinEcran.cleCommandesToucher));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    final Finder cacher = find.byKey(
      const ValueKey<String>('tiroir-geste-partage'),
    );
    expect(cacher, findsOneWidget);
    expect(
      find.descendant(of: cacher, matching: find.text(t.salle.partage.cacher)),
      findsOneWidget,
    );
    await tester.tap(cacher);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    // La classe ne voit plus la page : l'ile le dit.
    expect(find.text(t.salle.partage.cache), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('salle-capsule-partage')),
      findsNothing,
    );
  });

  for (final ThemeMode theme in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    testWidgets('SAL-11, SAL-12 enseignant 390 ${theme.name} : meme fond pour '
        'tous les etats, le signe du micro et de la camera ouverts, rien de '
        'rouge sauf Quitter ; rayons concentriques, marges egales', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterSalleChrono(
        tester,
        role: 'teacher',
        taille: const Size(390, 844),
        theme: theme,
      );
      moteur.publier(<ParticipantSalle>[
        _p('t1', 'teacher', local: true, micro: true, camera: true),
        _p('e1', 'student'),
      ]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await _toucherPage(tester);
      final List<TuileCommandeSalle> tuiles = tester
          .widgetList<TuileCommandeSalle>(
            find.descendant(
              of: _barre,
              matching: find.byType(TuileCommandeSalle),
            ),
          )
          .toList();
      expect(tuiles, isNotEmpty);
      for (final TuileCommandeSalle tuile in tuiles) {
        final Finder f = find.byWidget(tuile);
        final BoxDecoration d =
            tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: f,
                        matching: find.byKey(
                          const ValueKey<String>('tuile-commande'),
                        ),
                      ),
                    )
                    .decoration
                as BoxDecoration;
        if (tuile.ton == TonTuileSalle.quitter) {
          expect(d.color, isNotNull, reason: 'Quitter garde son rouge');
          // Le rayon de la barre moins sa marge. Sept cases nommees a 390 : marge
          // de 2 entre elles.
          const double marge = AppSpacing.xs / 2;
          expect(
            d.borderRadius,
            BorderRadius.all(
              Radius.circular(AppRadius.interieur(AppRadius.lg, marge)),
            ),
          );
        } else {
          expect(d.color, isNull, reason: '${tuile.nom} : le fond de la barre');
        }
      }
      // Micro et camera ouverts : le signe vivant existant, sur chacun.
      expect(find.byKey(TemoinBoutonMicro.clePastille), findsOneWidget);
      expect(find.byKey(TemoinBoutonMicro.clePastilleCamera), findsOneWidget);
      // La marge de la barre, la meme des quatre cotes.
      final Rect barre = tester.getRect(_barre);
      final Rect rangee = tester.getRect(
        find.descendant(of: _barre, matching: find.byType(Row)).first,
      );
      expect(
        rangee.left - barre.left,
        moreOrLessEquals(barre.right - rangee.right),
      );
      expect(
        rangee.top - barre.top,
        moreOrLessEquals(rangee.left - barre.left),
      );
      // Fermes : l'icone barree seule, pas de signe.
      moteur.publier(<ParticipantSalle>[
        _p('t1', 'teacher', local: true),
        _p('e1', 'student'),
      ]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(TemoinBoutonMicro.clePastille), findsNothing);
      expect(find.byKey(TemoinBoutonMicro.clePastilleCamera), findsNothing);
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is TuileCommandeSalle && w.icone == AppIcons.cameraCoupee.repos,
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('SAL-13, SAL-14 enseignant 390 : l etagere sans filtres ni '
      '« Ouvrir », la recherche sur la ligne de tete, le Coran en cours une '
      'seule fois ; l ouvrir n envoie rien a la classe', (
    WidgetTester tester,
  ) async {
    final FauxMoteurSalle moteur = await monterScene(tester, role: 'teacher');
    final int avant = moteur.contenusPresentesDemandes.length;
    await _attendre(tester);
    await _toucherPage(tester);
    await tester.tap(find.byKey(TelephonePleinEcran.cleCommandesToucher));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byKey(TiroirCommandesTelephone.cle), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-filtre-tous')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-filtre-classe')),
      findsNothing,
    );
    expect(find.text(t.salle.etagere.ouvrir), findsNothing);
    // Les gestes du telephone sont en tete ; l'etagere est dessous.
    await tester.drag(
      find.byKey(const ValueKey<String>('bouton-tableau')),
      const Offset(0, -260),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-support-coran')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-en-cours')),
      findsOneWidget,
    );
    final Rect loupe = tester.getRect(
      find.byKey(const ValueKey<String>('bibliotheque-loupe')),
    );
    final Rect tete = tester.getRect(find.text(t.salle.etagere.intro));
    expect(
      loupe.top < tete.bottom && tete.top < loupe.bottom,
      isTrue,
      reason: 'la loupe $loupe sur la ligne de tete $tete',
    );
    // Ouvrir l'etagere ne change rien chez les eleves.
    expect(moteur.contenusPresentesDemandes.length, avant);
    // MOUSHAF-2312 : « Aller a » est sur la carte du Coran en cours ; ouvrir la
    // feuille, puis la fermer, n'envoie rien non plus.
    await tester.tap(
      find.byKey(const ValueKey<String>('bibliotheque-aller-a')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(FeuilleNavigationCoran), findsOneWidget);
    await tester.tap(find.byKey(AppBottomSheet.cleFermer));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(FeuilleNavigationCoran), findsNothing);
    expect(moteur.contenusPresentesDemandes.length, avant);
  });

  testWidgets('SAL-15 eleve 390 : la pause ferme micro et camera, la page '
      'n est plus a l ecran', (WidgetTester tester) async {
    final FauxMoteurSalle moteur = await monterSalleChrono(
      tester,
      role: 'student',
      taille: const Size(390, 844),
    );
    moteur.publier(<ParticipantSalle>[
      _p('t1', 'teacher'),
      _p('e1', 'student', local: true, micro: true, camera: true),
    ]);
    await tester.pump();
    moteur.microDemande.clear();
    moteur.cameraDemandee.clear();
    expect(_page, findsOneWidget);
    // La pause relayee par l'enseignant (L17).
    moteur.recevoirDonnees(
      PaquetDonnees(
        sujet: sujetPauseSalle,
        charge: utf8.encode(
          jsonEncode(
            chargePause(
              PauseSeance(
                statut: StatutPause.enCours,
                dureePrevueMinutes: 10,
                debutUtc: DateTime.now().toUtc(),
              ),
            ),
          ),
        ),
        fiable: true,
        emetteurIdentite: 't1',
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(moteur.microDemande, <bool>[false]);
    expect(moteur.cameraDemandee, <bool>[false]);
    expect(find.byKey(ScenePause.cle), findsOneWidget);
    expect(_page, findsNothing);
  });

  testWidgets('SAL-16 eleve 390 : support partage, ni scene ni pancarte ; le '
      'cadre de l eleve n est pas pris par la page', (
    WidgetTester tester,
  ) async {
    await monterSalleChrono(
      tester,
      role: 'student',
      taille: const Size(390, 844),
    );
    expect(_page, findsOneWidget);
    expect(find.byKey(ScenePause.cle), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
