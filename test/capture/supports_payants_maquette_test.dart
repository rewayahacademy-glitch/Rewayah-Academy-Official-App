// Maquettes des supports payants (directeur, 23/12/2026), composees avec les
// vrais composants de l'application. Contenus et prix d'exemple. Aucun ecran de
// lib/ n'existe encore : ces images se valident avant le code. Sautees sans
// CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/bandeau_attention.dart';
import 'package:rewayah_academy/core/widgets/ecran_resultat.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/core/widgets/section_header.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/consentements/texte_observation.dart';
import 'package:rewayah_academy/features/tc_catalogue/vignette_ressource.dart';

import 'outil_capture.dart';

const String _n = '\u00a0';

LibraryResource _r(String id, String titre, TypeRessource type) =>
    LibraryResource(
      id: id,
      title: titre,
      shortTitle: titre,
      resourceType: type,
      language: 'fr',
      category: '',
      accessPolicy: PolitiqueAcces.inscrits,
      offlinePolicy: PolitiqueOffline.jamais,
    );

final LibraryResource _lettres = _r('a1', 'Les lettres', TypeRessource.lecon);
final LibraryResource _coran = _r('q', 'Le Coran', TypeRessource.quran);
final LibraryResource _histoires = _r(
  'h7',
  'Histoires des prophètes',
  TypeRessource.audio,
);
final LibraryResource _pack = _r('p3', 'Pack des petits', TypeRessource.pdf);
final LibraryResource _coloriage = _r(
  'c9',
  'Cahier de coloriage',
  TypeRessource.pdf,
);
final LibraryResource _jeu = _r('j2', 'Jeu des sons', TypeRessource.lecon);

class _Carte extends StatelessWidget {
  const _Carte(this.r, this.sous, {this.bas, this.pastille});
  final LibraryResource r;
  final String sous;
  final Widget? bas;
  final Widget? pastille;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    return AppCard(
      onPress: () {},
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: AppSpacing.respiration,
            child: VignetteRessource(
              titre: r.title,
              couverture: CouvertureRessource.pour(r),
              compacte: true,
            ),
          ),
          Ecart.hLg,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(r.title, style: textes.titleMedium),
                Ecart.vXs,
                Text(
                  sous,
                  style: p.inkMuted.applyTo(
                    textes.bodySmall ?? const TextStyle(),
                  ),
                ),
                if (pastille != null) ...<Widget>[Ecart.vSm, pastille!],
                if (bas != null) ...<Widget>[Ecart.vSm, bas!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Prix extends StatelessWidget {
  const _Prix(this.prix);
  final String prix;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: <Widget>[
      Text(prix, style: Theme.of(context).textTheme.titleMedium),
      LienFleche(libelle: 'Voir', onPress: () {}),
    ],
  );
}

Widget _colonne(List<Widget> enfants) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: enfants);

Widget _bibliotheque() => PageShell(
  titre: 'Bibliothèque',
  child: _colonne(<Widget>[
    const SectionHeader(titre: 'Avec vos cours'),
    Ecart.vMd,
    _Carte(_coran, 'Ouvert à tous'),
    Ecart.vLg,
    _Carte(_lettres, 'Leçon vivante · Ouvert à tous'),
    Ecart.vSection,
    const SectionHeader(titre: 'À acheter, une seule fois'),
    Ecart.vMd,
    _Carte(
      _pack,
      'Trois supports pour les 6 à 9 ans',
      bas: const _Prix('15$_n\$'),
    ),
    Ecart.vLg,
    _Carte(_histoires, 'Livre audio', bas: const _Prix('9$_n\$')),
    Ecart.vLg,
    _Carte(
      _coloriage,
      'Livre à imprimer',
      pastille: const StatusPill(libelle: 'À vous', ton: TonEtat.succes),
    ),
  ]),
);

Widget _offre({required bool enfant}) => Builder(
  builder: (BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    return PageShell(
      titre: 'Pack des petits',
      sousTitre: 'Préparé avec Atelier Exemple',
      onRetour: () {},
      child: _colonne(<Widget>[
        Text(
          'Trois supports pour apprendre en jouant, entre deux cours.',
          style: textes.bodyLarge,
        ),
        Ecart.vXl,
        const SectionHeader(titre: 'Ce que contient le pack'),
        Ecart.vMd,
        GroupeReglages(
          lignes: <LigneRubrique>[
            for (final (LibraryResource r, String l)
                in <(LibraryResource, String)>[
                  (_jeu, 'Leçon vivante · Extrait'),
                  (_histoires, 'Livre audio · Extrait de 2 minutes'),
                  (_coloriage, 'Livre à imprimer · Extrait de 3 pages'),
                ])
              LigneRubrique(
                icone: AppIcons.document,
                libelle: r.title,
                legende: l,
                onPress: () {},
              ),
          ],
        ),
        Ecart.vXl,
        if (enfant)
          const BandeauAttention(
            ton: TonEtat.accent,
            titre: 'Demandez à votre parent',
            message:
                'Vous pouvez regarder les extraits. Votre parent choisit '
                'et ouvre le pack pour toute la famille.',
          )
        else ...<Widget>[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('15$_n\$', style: textes.headlineSmall),
                Ecart.vXs,
                Text(
                  'Un seul paiement. Ouvert à toute la famille, sur tous vos '
                  'appareils, sans date de fin.',
                  style: p.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ],
            ),
          ),
          Ecart.vLg,
          CaseAccordTexte(
            libelle:
                "J'ouvre les supports tout de suite. Je sais qu'ils ne "
                'pourront plus être rendus.',
            cochee: true,
            onChanged: (bool _) {},
          ),
          Ecart.vLg,
          ActionPrincipale(libelle: 'Payer 15$_n\$', onPress: () {}),
        ],
      ]),
    );
  },
);

Widget _fait() => PageShell(
  titre: 'Pack des petits',
  onRetour: () {},
  child: EcranResultat(
    icone: AppIcons.succes,
    ton: TonEtat.succes,
    titre: "C'est ouvert pour toute la famille",
    phrase:
        'Chacun retrouve les trois supports dans sa Bibliothèque, sur son '
        'propre appareil.',
    libelleAction: 'Ouvrir le premier support',
    onAction: () {},
    libelleSecondaire: 'Voir le reçu',
    onSecondaire: () {},
  ),
);

Widget _direction() => Builder(
  builder: (BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    Widget chiffre(String valeur, String mot) => Expanded(
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(valeur, style: textes.headlineSmall),
            Ecart.vXs,
            Text(
              mot,
              style: p.inkMuted.applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ],
        ),
      ),
    );
    return PageShell(
      titre: 'Supports payants',
      sousTitre: "Leur argent est à part : il n'entre pas dans les cours.",
      onRetour: () {},
      child: _colonne(<Widget>[
        Row(
          children: <Widget>[
            chiffre('24', 'Achats en décembre'),
            Ecart.hLg,
            chiffre('300$_n\$', 'Payés par les familles'),
            Ecart.hLg,
            chiffre('180$_n\$', 'Pour Atelier Exemple (60$_n%)'),
            Ecart.hLg,
            chiffre('120$_n\$', "Pour l'académie, avant frais"),
          ],
        ),
        Ecart.vXl,
        SectionHeader(
          titre: 'En vente',
          compteur: 2,
          libelleAction: 'Créer une offre',
          onAction: () {},
        ),
        Ecart.vMd,
        GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.document,
              libelle: 'Pack des petits',
              legende: '3 supports · Atelier Exemple · 14 achats',
              valeur: '15$_n\$',
              onPress: () {},
            ),
            LigneRubrique(
              icone: AppIcons.document,
              libelle: 'Histoires des prophètes',
              legende: '1 support · Atelier Exemple · 10 achats',
              valeur: '9$_n\$',
              onPress: () {},
            ),
          ],
        ),
      ]),
    );
  },
);

void main() {
  group('Maquettes : supports payants', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    testWidgets('cinq ecrans', (WidgetTester tester) async {
      for (final (String nom, Widget page, Size taille)
          in <(String, Widget, Size)>[
            ('1-bibliotheque', _bibliotheque(), const Size(390, 1000)),
            ('2-offre-parent', _offre(enfant: false), const Size(390, 1000)),
            ('3-ouvert', _fait(), const Size(390, 1000)),
            ('4-offre-enfant', _offre(enfant: true), const Size(390, 1000)),
            ('5-direction', _direction(), const Size(1280, 620)),
          ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        fixerVueCapture(tester, taille, 2);
        await tester.pumpWidget(hoteCapture(page));
        await stabiliser(tester);
        await capturer(tester, nom);
      }
    });
  });
}
