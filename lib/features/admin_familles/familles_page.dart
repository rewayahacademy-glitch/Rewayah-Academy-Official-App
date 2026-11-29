// La page Familles de la direction (GESTION-ELEVES, V1-E-ELEVES-FAMILLES) :
// une liste pleine page, une ligne ouvre la famille (son arbre) a la place de
// la liste. Memes regles que la page Eleves : vues choisies par le serveur,
// recherche faite par le serveur, suite par curseur, cinq etats.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_eleves.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/avatar_tile.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/controle_segmente.dart' show Segment;
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_eleves/libelles_eleves.dart';

/// Ce que la liste demande au serveur.
@immutable
class RequeteFamilles {
  /// Cree une requete.
  const RequeteFamilles({
    required this.vue,
    this.recherche = '',
    this.accesEchus = false,
  });

  /// La vue.
  final VueFamilles vue;

  /// Le texte cherche.
  final String recherche;

  /// Vrai : seules les familles au titulaire a l'acces echu.
  final bool accesEchus;

  @override
  bool operator ==(Object other) =>
      other is RequeteFamilles &&
      other.vue == vue &&
      other.recherche == recherche &&
      other.accesEchus == accesEchus;

  @override
  int get hashCode => Object.hash(vue, recherche, accesEchus);
}

/// La premiere page de la requete (pas de relance automatique).
final FutureProviderFamily<PageCurseur<LigneFamille>, RequeteFamilles>
famillesPremierePageProvider = FutureProvider.autoDispose
    .family<PageCurseur<LigneFamille>, RequeteFamilles>(
      (Ref ref, RequeteFamilles r) => ref
          .watch(portFamillesProvider)
          .lister(
            r.vue,
            recherche: r.recherche.isEmpty ? null : r.recherche,
            signal: r.accesEchus ? SignalEleve.accesEchu : null,
          ),
      retry: (int _, Object _) => null,
    );

/// La page Familles.
class FamillesPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const FamillesPage({super.key, this.signalInitial});

  /// Le signal de l'adresse (`?signal=acces_echu`) ; seul celui-la est lu.
  final String? signalInitial;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('familles-page');

  /// La cle d'une ligne de famille.
  static Key cleLigne(String id) => ValueKey<String>('famille-$id');

  /// La cle du filtre « Acces echus ».
  static const Key cleAccesEchus = ValueKey<String>('familles-acces-echus');

  /// La cle du lien « Voir la suite ».
  static const Key cleSuite = ValueKey<String>('familles-suite');

  @override
  ConsumerState<FamillesPage> createState() => _FamillesPageState();
}

class _FamillesPageState extends ConsumerState<FamillesPage> {
  late VueFamilles _vue = widget.signalInitial == 'acces_echu'
      ? VueFamilles.toutes
      : VueFamilles.actives;
  late bool _accesEchus = widget.signalInitial == 'acces_echu';
  String _recherche = '';
  final TextEditingController _saisie = TextEditingController();
  Timer? _attente;

  RequeteFamilles? _suiteDe;
  List<LigneFamille> _suite = <LigneFamille>[];
  String? _curseur;
  bool _suiteEnCours = false;
  bool _suiteEchec = false;

  @override
  void didUpdateWidget(FamillesPage ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.signalInitial != widget.signalInitial) {
      // L'adresse a change (la tuile du tableau de bord, une alerte) : la page
      // la suit.
      _accesEchus = widget.signalInitial == 'acces_echu';
      if (_accesEchus) _vue = VueFamilles.toutes;
    }
  }

  @override
  void dispose() {
    _attente?.cancel();
    _saisie.dispose();
    super.dispose();
  }

  void _appliquer(String texte) {
    final String q = texte.trim();
    final String applique = q.length >= 2 ? q : '';
    if (mounted && applique != _recherche) {
      setState(() => _recherche = applique);
    }
  }

  Future<void> _chargerSuite(RequeteFamilles r, String curseur) async {
    setState(() {
      _suiteEnCours = true;
      _suiteEchec = false;
    });
    try {
      final PageCurseur<LigneFamille> page = await ref
          .read(portFamillesProvider)
          .lister(
            r.vue,
            recherche: r.recherche.isEmpty ? null : r.recherche,
            signal: r.accesEchus ? SignalEleve.accesEchu : null,
            curseur: curseur,
          );
      if (!mounted || _suiteDe != r) return;
      setState(() {
        _suite = <LigneFamille>[..._suite, ...page.lignes];
        _curseur = page.suivant;
        _suiteEnCours = false;
      });
    } on Object {
      if (!mounted || _suiteDe != r) return;
      setState(() {
        _suiteEnCours = false;
        _suiteEchec = true;
      });
    }
  }

  String _libelleVue(VueFamilles v) => switch (v) {
    VueFamilles.actives => t.ge.familles.vue.actives,
    VueFamilles.aSuivre => t.ge.familles.vue.aSuivre,
    VueFamilles.enDemande => t.ge.familles.vue.enDemande,
    VueFamilles.parties => t.ge.familles.vue.parties,
    VueFamilles.refusees => t.ge.familles.vue.refusees,
    VueFamilles.interrompues => t.ge.familles.vue.interrompues,
    VueFamilles.toutes => t.ge.familles.vue.toutes,
  };

  @override
  Widget build(BuildContext context) {
    final RequeteFamilles requete = RequeteFamilles(
      vue: _vue,
      recherche: _recherche,
      accesEchus: _accesEchus,
    );
    if (_suiteDe != requete) {
      _suiteDe = requete;
      _suite = <LigneFamille>[];
      _curseur = null;
      _suiteEnCours = false;
      _suiteEchec = false;
    }
    final AsyncValue<PageCurseur<LigneFamille>> premiere = ref.watch(
      famillesPremierePageProvider(requete),
    );
    return PageShell(
      key: FamillesPage.clePage,
      titre: t.ge.familles.titre,
      teteAvecLaListe: true,
      listeBureau: true,
      defilante: false,
      child: ColonneCorps(
        children: <Widget>[
          Expanded(
            child: BlocAsynchrone<PageCurseur<LigneFamille>>(
              valeur: premiere,
              squelette: LayoutBuilder(
                builder: (BuildContext _, BoxConstraints c) {
                  final double pas =
                      AppMetriques.of(context).cibleTactile + AppSpacing.sm;
                  final int n = c.hasBoundedHeight
                      ? (c.maxHeight / pas).floor().clamp(2, 12)
                      : 8;
                  return Skeleton.tableDense(lignes: n);
                },
              ),
              titreEchec: t.ge.familles.erreur,
              onReessayer: () =>
                  ref.invalidate(famillesPremierePageProvider(requete)),
              construire: (PageCurseur<LigneFamille> page) =>
                  _corps(page, requete),
            ),
          ),
        ],
      ),
    );
  }

  Widget _commandes() {
    final Widget vues = SelecteurSection<VueFamilles>(
      key: const ValueKey<String>('familles-vues'),
      libelle: t.ge.familles.vues,
      valeur: _vue,
      onChange: (VueFamilles v) => setState(() => _vue = v),
      sections: <Segment<VueFamilles>>[
        for (final VueFamilles v in VueFamilles.values)
          Segment<VueFamilles>(valeur: v, libelle: _libelleVue(v)),
      ],
    );
    final Widget recherche = ChampRecherche(
      cleChamp: const ValueKey<String>('familles-recherche'),
      cleEffacer: const ValueKey<String>('familles-recherche-effacer'),
      controleur: _saisie,
      libelle: t.ge.familles.recherche,
      aide: t.ge.familles.rechercheAide,
      onChange: (String s) {
        _attente?.cancel();
        _attente = Timer(AppMouvement.delaiFrappe, () => _appliquer(s));
      },
      onValider: (String s) {
        _attente?.cancel();
        _appliquer(s);
      },
    );
    final Widget accesEchus = Align(
      alignment: AlignmentDirectional.centerStart,
      child: FilterPill(
        key: FamillesPage.cleAccesEchus,
        libelle: t.ge.familles.filtreAccesEchu,
        retenue: _accesEchus,
        onPress: () => setState(() => _accesEchus = !_accesEchus),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        vues,
        Ecart.vMd,
        if (DataCollection.enTableau(context))
          Row(
            spacing: AppSpacing.md,
            children: <Widget>[
              SizedBox(width: AppPage.largeurVolet, child: recherche),
              accesEchus,
            ],
          )
        else ...<Widget>[recherche, Ecart.vMd, accesEchus],
        Ecart.vMd,
      ],
    );
  }

  Widget _corps(PageCurseur<LigneFamille> page, RequeteFamilles requete) {
    _curseur ??= _suite.isEmpty ? page.suivant : _curseur;
    final List<LigneFamille> lignes = <LigneFamille>[...page.lignes, ..._suite];
    final Widget commandes = _commandes();
    if (lignes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          commandes,
          EmptyState(
            key: const ValueKey<String>('familles-vide'),
            message: requete.recherche.isEmpty
                ? t.ge.familles.vide
                : t.ge.familles.videRecherche,
            invitation: requete.recherche.isEmpty
                ? t.ge.familles.videDetail
                : t.ge.familles.videRechercheDetail,
            registre: RegistreVide.subi,
            icone: AppIcons.rienAAfficher,
          ),
        ],
      );
    }
    final String? curseur = _curseur;
    final Widget pied = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.ge.familles.position(
              n: '${lignes.length}',
              total: '${page.total}',
            ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (_suiteEchec) ...<Widget>[
            Ecart.vSm,
            Text(
              t.ge.eleves.suiteErreur,
              style: AppPalette.of(context).inkAlert
                  .applyTo(Theme.of(context).textTheme.bodyMedium!),
            ),
          ],
          if (curseur != null && !_suiteEnCours) ...<Widget>[
            Ecart.vSm,
            LienFleche(
              key: FamillesPage.cleSuite,
              libelle: t.ge.familles.suite,
              onPress: () => _chargerSuite(requete, curseur),
            ),
          ],
        ],
      ),
    );
    return DataCollection<LigneFamille>(
      key: ValueKey<String>('familles-table-${requete.hashCode}'),
      prendTeteDePage: true,
      tete: commandes,
      densiteTelephone: true,
      lignesCartes: true,
      lignes: lignes,
      cle: (LigneFamille f) => FamillesPage.cleLigne(f.id),
      colonnes: <ColonneDonnees<LigneFamille>>[
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.famille,
          role: RoleColonne.identifiante,
          flex: 3,
          texte: (LigneFamille f) => f.nom,
          portrait: (BuildContext _, LigneFamille f) =>
              AvatarTile(prenom: f.nom, diametre: AppAvatar.petit),
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.titulaire,
          flex: 3,
          texte: (LigneFamille f) =>
              nomComplet(f.titulairePrenom, f.titulaireNom),
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.eleves,
          flex: 2,
          texte: (LigneFamille f) => t.ge.familles.elevesNombre(
            n: '${f.eleves}',
            actifs: '${f.elevesActifs}',
          ),
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.etat,
          role: RoleColonne.aPart,
          flex: 3,
          texte: (LigneFamille f) => <String>[
            libelleEtatFamille(f.etat),
            ...f.signaux.map(libelleSignal),
            if (f.dette) t.ge.familles.dette,
          ].join(', '),
          rendu: (BuildContext _, LigneFamille f) => Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              StatusPill(
                libelle: libelleEtatFamille(f.etat),
                ton: tonEtatFamille(f.etat),
              ),
              if (f.dette)
                StatusPill(libelle: t.ge.familles.dette, ton: TonEtat.alerte),
              for (final SignalEleve s in f.signaux.take(1))
                StatusPill(libelle: libelleSignal(s), ton: tonSignal(s)),
            ],
          ),
        ),
        ColonneDonnees<LigneFamille>(
          titre: t.ge.familles.col.responsable,
          flex: 2,
          ligneDense: false,
          texte: (LigneFamille f) =>
              f.responsable ?? t.ge.familles.sansResponsable,
        ),
      ],
      onSelectionner: (LigneFamille f) =>
          context.push(RoutesGestionEleves.famillePour(f.id)),
      piedDePage: pied,
    );
  }
}
