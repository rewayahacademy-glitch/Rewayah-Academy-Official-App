/// LIENS-PROMOTION (directeur, 22/12/2026 : « donner à chaque personne un lien
/// pour savoir qui ou quelle page facebook a envoyé telle visite ») : un lien
/// par personne, page ou groupe, et ce que chacun apporte : visites, appuis sur
/// « S'inscrire », inscriptions, familles qui ont payé. Le meilleur en tête, ou
/// rangés par endroit avec le total de chacun.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/capacites/port_liens_promotion.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/partage_offre/port_partage_offre.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_telechargement/port_enregistrement_fichier.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/qr_lien.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_groupes/bas_de_feuille.dart';
import 'image_qr.dart';

part 'feuilles_liens.dart';

/// Le nom d'un endroit où l'on partage.
String libelleSourceLien(SourceLien? s) {
  final n = t.admin.liensPromotion.sources;
  return switch (s) {
    SourceLien.whatsapp => n.whatsapp,
    SourceLien.facebook => n.facebook,
    SourceLien.instagram => n.instagram,
    SourceLien.tiktok => n.tiktok,
    SourceLien.x => n.x,
    SourceLien.youtube => n.youtube,
    SourceLien.courriel => n.courriel,
    SourceLien.affiche => n.affiche,
    SourceLien.personne => n.personne,
    SourceLien.organisation => n.organisation,
    SourceLien.autre => n.autre,
    null => n.inconnue,
  };
}

/// Les liens de promotion.
class LiensPromotionPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const LiensPromotionPage({super.key});

  /// « Créer un lien » (tests).
  static const Key cleCreer = ValueKey<String>('liens-creer');

  /// Une période (tests).
  static Key clePeriode(int? jours) =>
      ValueKey<String>('liens-periode-${jours ?? 'tout'}');

  /// Un lien de la liste (tests).
  static Key cleLien(String fin) => ValueKey<String>('lien-$fin');

  /// La recherche par nom (tests).
  static const Key cleRecherche = ValueKey<String>('liens-recherche');

  @override
  ConsumerState<LiensPromotionPage> createState() => _LiensPromotionPageEtat();
}

/// Au-delà, la recherche par nom se montre.
const int _seuilRecherche = 8;

class _LiensPromotionPageEtat extends ConsumerState<LiensPromotionPage> {
  final TextEditingController _recherche = TextEditingController();
  int? _jours = 30;
  bool _parEndroit = false;
  String? _promotion;
  bool _ranges = false;

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  AvisEphemereControleur get _avis => ref.read(avisEphemereProvider.notifier);

  void _relire() => ref.invalidate(liensPromotionProvider);

  Future<void> _creer({String? fin}) async {
    final List<LienPromotion>? crees =
        await AppBottomSheet.ouvrir<List<LienPromotion>>(
          context,
          titre: fin == null
              ? t.admin.liensPromotion.creer
              : t.admin.liensPromotion.nommer,
          constructeur: (BuildContext _) =>
              _FeuilleCreation(fin: fin, promotion: _promotion),
        );
    if (crees == null || !mounted) return;
    _relire();
    if (crees.length == 1) {
      await _ouvrir(crees.single);
    } else {
      _avis.reussite(t.admin.liensPromotion.crees(n: crees.length));
    }
  }

  Future<void> _ouvrir(LienPromotion lien) async {
    final _SuiteLien? suite = await AppBottomSheet.ouvrir<_SuiteLien>(
      context,
      titre: isolerSens(lien.titre),
      constructeur: (BuildContext _) => _FeuilleLien(lien: lien),
    );
    if (!mounted) return;
    switch (suite) {
      case _SuiteLien.nommer:
        await _creer(fin: lien.fin);
      case _SuiteLien.range:
        _relire();
      case null:
        break;
    }
  }

  Future<void> _copier(String texte, String fait) async {
    try {
      await Clipboard.setData(ClipboardData(text: texte));
      _avis.reussite(fait);
    } on Object {
      _avis.echec(t.admin.liensPromotion.copieEchec);
    }
  }

  /// Les liens à montrer, après la promotion, le rangement et la recherche.
  List<LienPromotion> _visibles(LecturePromotion v) {
    final String cherche = _recherche.text.trim().toLowerCase();
    return <LienPromotion>[
      for (final LienPromotion x in v.liens)
        if ((_ranges || !x.range) &&
            (_promotion == null || x.promotion == _promotion) &&
            (cherche.isEmpty ||
                x.titre.toLowerCase().contains(cherche) ||
                x.fin.contains(cherche)))
          x,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = t.admin.liensPromotion;
    final AsyncValue<LecturePromotion> lecture = ref.watch(
      liensPromotionProvider(_jours),
    );
    ref.watch(horsLigneProvider);
    final LecturePromotion? lue = lecture.value;
    final List<String> promotions = <String>{
      for (final LienPromotion x in lue?.liens ?? const <LienPromotion>[])
        ?x.promotion,
    }.toList()..sort();
    final List<LienPromotion> visibles = lue == null
        ? const <LienPromotion>[]
        : _visibles(lue);
    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.operations,
        chemin: Routes.adminOperationsLiens,
      ),
      titre: l.titre,
      sousTitre: l.sousTitre,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(
                child: ActionPrincipale(
                  key: LiensPromotionPage.cleCreer,
                  libelle: l.creer,
                  pleineLargeur: false,
                  onPress: () => unawaited(_creer()),
                ),
              ),
              if (visibles.isNotEmpty) ...<Widget>[
                Ecart.hSm,
                MenuActions(
                  points: true,
                  objet: l.titre,
                  actions: <EntreeAction>[
                    EntreeAction(
                      libelle: l.copierLiens,
                      onChoix: () => unawaited(
                        _copier(listeDesLiens(visibles), l.liensCopies),
                      ),
                    ),
                    EntreeAction(
                      libelle: l.copierResultats,
                      onChoix: () => unawaited(
                        _copier(tableauDesLiens(visibles), l.resultatsCopies),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          Ecart.vXl,
          RangeeFiltres(
            replier: false,
            filtres: <Widget>[
              for (final (int? jours, String libelle) in <(int?, String)>[
                (7, l.periode.sept),
                (30, l.periode.trente),
                (null, l.periode.tout),
              ])
                FilterPill(
                  key: LiensPromotionPage.clePeriode(jours),
                  libelle: libelle,
                  retenue: _jours == jours,
                  onPress: () => setState(() => _jours = jours),
                ),
              if (promotions.isNotEmpty)
                MenuFiltre<String>(
                  key: const ValueKey<String>('liens-promotion'),
                  libelle: l.formulaire.promotion,
                  valeur: _promotion,
                  entrees: <EntreeFiltre<String>>[
                    EntreeFiltre<String>(
                      valeur: null,
                      libelle: l.toutesPromotions,
                    ),
                    for (final String p in promotions)
                      EntreeFiltre<String>(valeur: p, libelle: isolerSens(p)),
                  ],
                  onChoix: (String? p) => setState(() => _promotion = p),
                ),
            ],
          ),
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ControleSegmente<bool>(
              valeur: _parEndroit,
              segments: <Segment<bool>>[
                Segment<bool>(valeur: false, libelle: l.classement),
                Segment<bool>(valeur: true, libelle: l.parEndroit),
              ],
              onChange: (bool v) => setState(() => _parEndroit = v),
            ),
          ),
          if ((lue?.liens.length ?? 0) > _seuilRecherche) ...<Widget>[
            Ecart.vLg,
            ChampRecherche(
              cleChamp: LiensPromotionPage.cleRecherche,
              controleur: _recherche,
              libelle: l.rechercher,
              aide: l.rechercherAide,
              onChange: (String _) => setState(() {}),
            ),
          ],
          Ecart.vLg,
          BlocAsynchrone<LecturePromotion>(
            valeur: lecture,
            squelette: const Skeleton.liste(lignes: 5),
            onReessayer: _relire,
            estVide: (LecturePromotion v) => v.liens.isEmpty,
            vide: EmptyState(
              message: l.vide,
              icone: AppIcons.lien,
              registre: RegistreVide.subi,
            ),
            erreurVersEtat: _erreur,
            construire: (LecturePromotion v) => _contenu(v, visibles),
          ),
        ],
      ),
    );
  }

  Widget? _erreur(Object e, VoidCallback? reessayer) {
    final l = t.admin.liensPromotion;
    if (e is CapaciteIndisponible) {
      return EtatSysteme(
        nature: NatureEtat.indisponible,
        titre: l.titre,
        phrase: l.indisponible,
        dependance: e.dependance,
      );
    }
    if (e is PermissionInsuffisante) {
      return EtatSysteme(nature: NatureEtat.echecServeur, phrase: l.refuse);
    }
    return ref.read(horsLigneProvider).value ?? false
        ? EtatSansDonnees(quoi: l.sansDonnees, onAction: reessayer)
        : EtatSysteme(
            nature: NatureEtat.echecServeur,
            phrase: l.erreur,
            onAction: reessayer,
          );
  }

  Widget _contenu(LecturePromotion v, List<LienPromotion> visibles) {
    final l = t.admin.liensPromotion;
    final TextTheme textes = Theme.of(context).textTheme;
    final int ranges = v.liens.where((LienPromotion x) => x.range).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (visibles.isEmpty)
          Text(l.aucunResultat, style: textes.bodyMedium)
        else ...<Widget>[
          Text(_tete(visibles.first), style: textes.titleMedium),
          Ecart.vLg,
          if (_parEndroit)
            for (final (SourceLien? s, List<LienPromotion> liens)
                in liensParEndroit(visibles)) ...<Widget>[
              _EnteteEndroit(source: s, liens: liens),
              Ecart.vMd,
              _liste(liens, avecEndroit: false),
              Ecart.vXl,
            ]
          else ...<Widget>[_liste(visibles), Ecart.vXl],
          Text(_phraseTotal(TotalLiens(visibles)), style: textes.titleSmall),
        ],
        if (ranges > 0) ...<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              libelle: _ranges ? l.cacherRanges : l.montrerRanges(n: ranges),
              onPress: () => setState(() => _ranges = !_ranges),
            ),
          ),
        ],
        Ecart.vLg,
        LigneCleValeur(
          cle: l.sansLien,
          valeur: '${v.sansLien}',
          chiffres: true,
        ),
        Ecart.vMd,
        Text(l.commentCompte, style: textes.bodySmall),
      ],
    );
  }

  Widget _liste(List<LienPromotion> liens, {bool avecEndroit = true}) {
    final l = t.admin.liensPromotion;
    if (!DataCollection.enTableau(context)) {
      return PileCartes(
        children: <Widget>[
          for (final LienPromotion x in liens)
            _CarteLien(
              key: LiensPromotionPage.cleLien(x.fin),
              lien: x,
              avecEndroit: avecEndroit,
              onOuvrir: () => unawaited(_ouvrir(x)),
            ),
        ],
      );
    }
    return DataCollection<LienPromotion>(
      defileAvecLaPage: true,
      lignes: liens,
      cle: (LienPromotion x) => LiensPromotionPage.cleLien(x.fin),
      onSelectionner: (LienPromotion x) => unawaited(_ouvrir(x)),
      colonnes: <ColonneDonnees<LienPromotion>>[
        ColonneDonnees<LienPromotion>(
          titre: l.colonnes.lien,
          role: RoleColonne.identifiante,
          flex: 3,
          texte: (LienPromotion x) => isolerSens(x.titre),
        ),
        if (avecEndroit)
          ColonneDonnees<LienPromotion>(
            titre: l.colonnes.source,
            flex: 2,
            texte: (LienPromotion x) => libelleSourceLien(x.source),
          ),
        for (final (String titre, int Function(LienPromotion) valeur)
            in _chiffres)
          ColonneDonnees<LienPromotion>(
            titre: titre,
            tabulaire: true,
            texte: (LienPromotion x) => '${valeur(x)}',
          ),
      ],
    );
  }

  /// Le lien qui rapporte le plus, en une phrase.
  String _tete(LienPromotion premier) {
    final l = t.admin.liensPromotion;
    final String nom = isolerSens(premier.titre);
    if (premier.inscriptions > 0) {
      return l.enTeteInscriptions(nom: nom, n: premier.inscriptions);
    }
    return premier.visites > 0
        ? l.enTeteVisites(nom: nom, n: premier.visites)
        : l.rien;
  }
}

/// Le total de plusieurs liens, en une phrase.
String _phraseTotal(TotalLiens n) {
  final l = t.admin.liensPromotion;
  return l.total(
    visites: '${n.visites}',
    clics: '${n.clics}',
    inscriptions: '${n.inscriptions}',
    payes: '${n.payes}',
  );
}

/// Les liens réunis par endroit, l'endroit du meilleur lien d'abord ; dans
/// chaque endroit, l'ordre du serveur.
List<(SourceLien?, List<LienPromotion>)> liensParEndroit(
  List<LienPromotion> liens,
) {
  final Map<SourceLien?, List<LienPromotion>> par =
      <SourceLien?, List<LienPromotion>>{};
  for (final LienPromotion x in liens) {
    (par[x.source] ??= <LienPromotion>[]).add(x);
  }
  return <(SourceLien?, List<LienPromotion>)>[
    for (final MapEntry<SourceLien?, List<LienPromotion>> e in par.entries)
      (e.key, e.value),
  ];
}

/// « Nom : adresse », une ligne par lien, prêt à envoyer.
String listeDesLiens(List<LienPromotion> liens) =>
    <String>[for (final LienPromotion x in liens) '${x.titre} : ${x.adresse}']
        .join('\n');

/// Les résultats, une colonne par chiffre, à coller dans un tableau.
String tableauDesLiens(List<LienPromotion> liens) {
  final c = t.admin.liensPromotion.colonnes;
  String ligne(Iterable<String> cases) => cases
      .map((String v) => v.replaceAll(RegExp(r'[\t\r\n]+'), ' '))
      .join('\t');
  return <String>[
    ligne(<String>[
      c.lien,
      c.source,
      t.admin.liensPromotion.formulaire.promotion,
      for (final (String titre, _) in _chiffres) titre,
      c.adresse,
    ]),
    for (final LienPromotion x in liens)
      ligne(<String>[
        x.titre,
        libelleSourceLien(x.source),
        x.promotion ?? '',
        for (final (_, int Function(LienPromotion) valeur) in _chiffres)
          '${valeur(x)}',
        '${x.adresse}',
      ]),
  ].join('\n');
}

/// Les quatre chiffres d'un lien, dans l'ordre du chemin d'une famille.
List<(String, int Function(LienPromotion))> get _chiffres {
  final c = t.admin.liensPromotion.colonnes;
  return <(String, int Function(LienPromotion))>[
    (c.visites, (LienPromotion x) => x.visites),
    (c.clics, (LienPromotion x) => x.clics),
    (c.inscriptions, (LienPromotion x) => x.inscriptions),
    (c.payes, (LienPromotion x) => x.payes),
  ];
}

/// Un endroit et le total de ses liens.
class _EnteteEndroit extends StatelessWidget {
  const _EnteteEndroit({required this.source, required this.liens});

  final SourceLien? source;
  final List<LienPromotion> liens;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(libelleSourceLien(source), style: textes.titleLarge),
        ),
        Text(_phraseTotal(TotalLiens(liens)), style: textes.bodySmall),
      ],
    );
  }
}

class _CarteLien extends StatelessWidget {
  const _CarteLien({
    required this.lien,
    required this.avecEndroit,
    required this.onOuvrir,
    super.key,
  });

  final LienPromotion lien;
  final bool avecEndroit;
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return AppCard(
      onPress: onOuvrir,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(isolerSens(lien.titre), style: textes.titleMedium),
          if (avecEndroit)
            Text(libelleSourceLien(lien.source), style: textes.bodySmall),
          Ecart.vMd,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final (String titre, int Function(LienPromotion) valeur)
                  in _chiffres)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('${valeur(lien)}', style: textes.titleMedium),
                      Text(titre, style: textes.bodySmall),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
