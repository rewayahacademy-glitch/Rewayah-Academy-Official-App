/// VT-CARTES-E : « Créneaux de la vitrine », la vitrine telle qu'une famille la
/// voit, pour un profil choisi par la direction.
///
/// Directeur, 01/12/2026 : « Les vitrines doivent être visibles sinon on
/// navigue à l'aveugle » ; « il ne doit pas y avoir une différence entre
/// vitrine de la main et d'autres vitrines ». La page choisit un profil en
/// quatre champs compacts (tranche, public, langue, ville : un toucher chacun,
/// jamais une longue liste sur la page), puis montre **les memes cartes que la
/// famille** (`CarteVitrineVue`), en lecture seule, page par page
/// (`vitrine_profil_direction`). Un creneau publie a la main y est une place
/// comme les autres ; sa carte porte seulement la petite action « Retirer ».
/// L'ancienne liste des offres a part n'existe plus (une page par chose).
///
/// Un seul bouton plein, « Nouveau creneau » (K-56) ; le creneau cree est
/// publie dans le meme geste (`NouvelleOffrePage`).
///
/// L'ecran lit le port, jamais un role : le serveur refuse tout compte qui
/// n'est pas de la direction.
///
/// Etats : chargement (`Skeleton`), contenu, vide (`EmptyState`), erreur
/// (`EtatSysteme`, « Reessayer »), hors ligne (phrase sous le bouton,
/// `EtatSansDonnees` si rien n'a pu etre lu).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/admin_domaine.dart';
import '../../core/admin/service_programme.dart' show tranchesProgramme;
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/gestion_eleves/port_vitrine_direction.dart'
    hide CarteVitrine;
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/service_offres.dart';
import '../../core/offres/tranche_age.dart' as tranches;
import '../../core/offres/vitrine.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/skeleton.dart';
import '../parcours_offres/libelles_vitrine.dart' as vitrine;
import '../parcours_offres/vitrine_carte.dart';
import 'feuille_retrait_offre.dart';
import 'nouvelle_offre_page.dart';
import 'offres_libelles.dart';

/// Le profil montre a l'ouverture : une fille de 6 a 9 ans, en francais, a
/// Paris. La direction le change en un toucher par champ.
const ProfilVitrine profilVitrineDepart = ProfilVitrine(
  cohorte: 'enfant_6_9',
  genre: 'female',
  langue: 'francais',
  fuseau: 'Europe/Paris',
);

/// L'ecran « Creneaux de la vitrine ».
class AdminOffresPage extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  const AdminOffresPage({super.key});

  @override
  ConsumerState<AdminOffresPage> createState() => _AdminOffresPageEtat();
}

class _AdminOffresPageEtat extends ConsumerState<AdminOffresPage> {
  ProfilVitrine _profil = profilVitrineDepart;

  /// Les curseurs des pages ouvertes : `null` pour la premiere.
  List<String?> _curseurs = const <String?>[null];

  /// Ce que la derniere action a donne, lu des qu'il parait.
  String? _message;

  void _changer(ProfilVitrine profil) => setState(() {
    _profil = profil;
    _curseurs = const <String?>[null];
  });

  void _relire() {
    for (final String? c in _curseurs) {
      ref.invalidate(vitrineProfilProvider((_profil, c)));
    }
    setState(() => _curseurs = const <String?>[null]);
  }

  Future<void> _creer() async {
    final GoRouter? routeur = GoRouter.maybeOf(context);
    final bool? creee = routeur != null
        ? await routeur.push<bool>(Routes.adminOperationsOffresNouvelle)
        : await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (BuildContext _) => const NouvelleOffrePage(),
            ),
          );
    if (!mounted || creee != true) return;
    _relire();
    setState(() => _message = t.admin.offres.creee);
  }

  Future<void> _retirer(String offre, String resume) async {
    final bool? retiree = await AppBottomSheet.ouvrir<bool>(
      context,
      titre: t.admin.offres.retraitTitre,
      constructeur: (BuildContext _) =>
          FeuilleRetraitOffre(offre: offre, resume: resume),
    );
    if (!mounted || retiree != true) return;
    _relire();
    setState(() => _message = t.admin.offres.retiree);
  }

  @override
  Widget build(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final o = t.admin.offres;
    final AsyncValue<PageVitrineDirection> premiere = ref.watch(
      vitrineProfilProvider((_profil, null)),
    );

    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.classes,
        chemin: Routes.adminOperationsOffres,
      ),
      titre: o.titre,
      sousTitre: o.sousTitre,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: const ValueKey<String>('offres-nouvelle'),
              libelle: o.nouvelle,
              pleineLargeur: false,
              onPress: () => unawaited(_creer()),
            ),
          ),
          Ecart.vXl,
          if (_message != null) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: TexteSansCoupure(
                _message!,
                key: const ValueKey<String>('offres-message'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            Ecart.vLg,
          ],
          if (horsLigne && premiere.hasValue) ...<Widget>[
            TexteSansCoupure(
              o.horsLigneAction,
              key: const ValueKey<String>('offres-hors-ligne'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Ecart.vLg,
          ],
          ChampsProfilVitrine(profil: _profil, onChange: _changer),
          Ecart.vXl,
          BlocAsynchrone<PageVitrineDirection>(
            key: const ValueKey<String>('offres-bloc'),
            valeur: premiere,
            squelette: const Skeleton.liste(lignes: 3),
            onReessayer: _relire,
            estVide: (PageVitrineDirection p) => p.cartes.isEmpty,
            vide: EmptyState(
              key: const ValueKey<String>('offres-vide'),
              message: o.videProfil,
              icone: AppIcons.classes,
            ),
            erreurVersEtat: (Object _, VoidCallback? reessayer) => horsLigne
                ? EtatSansDonnees(
                    key: const ValueKey<String>('offres-sans-donnees'),
                    quoi: o.sansDonneesVitrine,
                    onAction: reessayer,
                  )
                : EtatSysteme(
                    key: const ValueKey<String>('offres-erreur'),
                    nature: NatureEtat.echecServeur,
                    phrase: o.erreurVitrine,
                    onAction: reessayer,
                  ),
            construire: (PageVitrineDirection p) =>
                _pages(p, horsLigne: horsLigne),
          ),
        ],
      ),
    );
  }

  /// Les pages ouvertes, a la suite, puis « Voir d'autres places » tant que
  /// le serveur en a.
  Widget _pages(PageVitrineDirection premiere, {required bool horsLigne}) {
    final List<CarteVitrineDirection> cartes = <CarteVitrineDirection>[
      ...premiere.cartes,
    ];
    String? suivant = premiere.curseurSuivant;
    Widget? attente;
    for (final String? c in _curseurs.skip(1)) {
      final AsyncValue<PageVitrineDirection> page = ref.watch(
        vitrineProfilProvider((_profil, c)),
      );
      if (page.hasValue) {
        cartes.addAll(page.requireValue.cartes);
        suivant = page.requireValue.curseurSuivant;
      } else {
        suivant = null;
        attente = page.hasError
            ? EtatSysteme(
                key: const ValueKey<String>('offres-erreur-suite'),
                nature: NatureEtat.echecServeur,
                phrase: t.admin.offres.erreurVitrine,
                onAction: () =>
                    ref.invalidate(vitrineProfilProvider((_profil, c))),
              )
            : const Skeleton.liste(lignes: 1);
        break;
      }
    }
    final Map<String, CarteVitrineDirection> parJeton =
        <String, CarteVitrineDirection>{
          for (final CarteVitrineDirection k in cartes) k.carte.jeton: k,
        };
    final String? prochain = suivant;
    return Column(
      key: const ValueKey<String>('offres-contenu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GrilleVitrine(
          cartes: <CarteVitrine>[
            for (final CarteVitrineDirection k in cartes) k.carte,
          ],
          choisie: null,
          onChoisir: null,
          tranche: vitrine.libelleTranche(_profil.cohorte),
          adulte: _profil.adulte,
          actionDe: (CarteVitrine carte) {
            final String? offre = parJeton[carte.jeton]?.offre;
            if (offre == null || horsLigne) return null;
            final String resume = vitrine.creneauDeCarte(carte);
            return Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ActionPrincipale(
                key: ValueKey<String>('offre-retirer-$offre'),
                libelle: t.admin.offres.retirer,
                libelleSemantique: t.admin.offres.retirerCreneauPour(
                  resume: resume,
                ),
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: () => unawaited(_retirer(offre, resume)),
              ),
            );
          },
        ),
        if (attente != null) ...<Widget>[Ecart.vLg, attente],
        if (prochain != null) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: const ValueKey<String>('offres-voir-autres'),
              libelle: t.vitrine.voirAutres,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () =>
                  setState(() => _curseurs = <String?>[..._curseurs, prochain]),
            ),
          ),
        ],
      ],
    );
  }
}

/// Les quatre champs du profil : tranche, public, langue, ville. Un menu
/// chacun, qui montre la valeur retenue ; jamais une liste sur la page.
class ChampsProfilVitrine extends ConsumerWidget {
  /// Cree les champs.
  const ChampsProfilVitrine({
    required this.profil,
    required this.onChange,
    super.key,
  });

  /// Le profil courant.
  final ProfilVitrine profil;

  /// Rend le profil change.
  final void Function(ProfilVitrine profil) onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = t.admin.offres;
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final List<(String, String)> langues = <(String, String)>[
      for (final LangueCours l in lues) (l.code, l.nom),
      if (!lues.any((LangueCours l) => l.code == profil.langue))
        (
          profil.langue,
          vitrine.majuscule(
            vitrine.nomLangueVitrine(profil.langue, lues) ?? '',
          ),
        ),
    ];
    final List<String> villes = <String>[
      ...fuseauxProposes,
      if (!fuseauxProposes.contains(profil.fuseau)) profil.fuseau,
    ];
    // En panneau : les quatre champs toujours visibles, a la ligne si la
    // place manque, jamais derriere « Plus » (un toucher chacun).
    return RangeeFiltres(
      key: const ValueKey<String>('offres-profil'),
      enPanneau: true,
      filtres: <Widget>[
        MenuFiltre<String>(
          key: const ValueKey<String>('profil-tranche'),
          libelle: o.profilTranche,
          valeur: profil.cohorte,
          entrees: <EntreeFiltre<String>>[
            for (final String c in tranchesProgramme)
              EntreeFiltre<String>(
                valeur: c,
                libelle: tranches.libelleTranche(c),
              ),
          ],
          onChoix: (String? v) {
            if (v != null) onChange(profil.copie(cohorte: v));
          },
        ),
        MenuFiltre<String>(
          key: const ValueKey<String>('profil-cote'),
          libelle: o.profilCote,
          valeur: profil.genre,
          entrees: <EntreeFiltre<String>>[
            EntreeFiltre<String>(
              valeur: 'female',
              libelle: profil.adulte
                  ? t.vitrine.publicFemmes
                  : t.vitrine.publicFilles,
            ),
            EntreeFiltre<String>(
              valeur: 'male',
              libelle: profil.adulte
                  ? t.vitrine.publicHommes
                  : t.vitrine.publicGarcons,
            ),
          ],
          onChoix: (String? v) {
            if (v != null) onChange(profil.copie(genre: v));
          },
        ),
        MenuFiltre<String>(
          key: const ValueKey<String>('profil-langue'),
          libelle: o.profilLangue,
          valeur: profil.langue,
          entrees: <EntreeFiltre<String>>[
            for (final (String code, String nom) in langues)
              EntreeFiltre<String>(valeur: code, libelle: nom),
          ],
          onChoix: (String? v) {
            if (v != null) onChange(profil.copie(langue: v));
          },
        ),
        MenuFiltre<String>(
          key: const ValueKey<String>('profil-ville'),
          libelle: o.profilVille,
          valeur: profil.fuseau,
          entrees: <EntreeFiltre<String>>[
            for (final String f in villes)
              EntreeFiltre<String>(valeur: f, libelle: villeDuFuseauLibelle(f)),
          ],
          onChoix: (String? v) {
            if (v != null) onChange(profil.copie(fuseau: v));
          },
        ),
      ],
    );
  }
}
