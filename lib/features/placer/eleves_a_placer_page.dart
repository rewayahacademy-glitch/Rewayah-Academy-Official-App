/// « Eleves a placer » : ceux qui attendent, et pour chacun l'enseignant qui
/// convient le mieux. La direction propose, l'enseignant repond.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/fraicheur/avis_ephemere.dart' show NatureAvis;
import '../../core/fraicheur/lectures_vivantes.dart' show RelitAuTirage;
import '../../core/gestion_eleves/reponse_geste.dart' show phraseDuCode;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/placer/modele_reunir.dart';
import '../../core/placer/port_placer.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_tile.dart' show AppAvatar;
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import 'classes_existantes.dart';
import 'composants_placer.dart';
import 'gestes_placer.dart';
import 'noter_langue.dart';
import 'phrases_placer.dart';
import 'places_automatiquement.dart';
import 'reunir.dart';

/// La liste de ceux qui attendent.
class ElevesAPlacerPage extends ConsumerStatefulWidget {
  const ElevesAPlacerPage({super.key});

  @override
  ConsumerState<ElevesAPlacerPage> createState() => _EtatElevesAPlacer();
}

class _EtatElevesAPlacer extends ConsumerState<ElevesAPlacerPage>
    with GestesPlacer<ElevesAPlacerPage>, RelitAuTirage {
  AsyncValue<List<EleveAPlacer>> _eleves =
      const AsyncValue<List<EleveAPlacer>>.loading();
  int? _suite;

  /// Les eleves relus avec leur enseignant ; une valeur nulle : la recherche
  /// n'a pas abouti pour lui.
  final Map<String, EleveAPlacer?> _trouves = <String, EleveAPlacer?>{};
  static const int _lot = 4;
  int _tour = 0;
  bool _suiteEnCours = false;
  Reunions _reunions = const Reunions();
  bool _reunionsEnPanne = false;
  PlacementsAutomatiques _auto = const PlacementsAutomatiques();

  @override
  void initState() {
    super.initState();
    unawaited(_lire());
  }

  @override
  void relire() => unawaited(_lire());

  @override
  void relireAuTirage() => relire();

  Future<void> _lire() async {
    final int tour = ++_tour;
    final AsyncValue<PageAPlacer> lu = await AsyncValue.guard<PageAPlacer>(
      () => ref.read(portPlacerProvider).elevesAPlacer(enseignants: false),
    );
    if (!mounted || tour != _tour) return;
    setState(() {
      _trouves.clear();
      _eleves = lu.whenData((PageAPlacer p) => p.eleves);
      _suite = lu.value?.suite;
    });
    // Ceux qu'on peut reunir se placent au-dessus : ils arrivent avant les
    // boutons de la liste, pour qu'aucun ne bouge sous le doigt.
    await _lireAutour(tour);
    await _chercher(tour, 0, lu.value?.eleves.length ?? 0);
  }

  Future<void> _lireAutour(int tour) async {
    final PortPlacer port = ref.read(portPlacerProvider);
    final (
      AsyncValue<Reunions> r,
      AsyncValue<PlacementsAutomatiques> a,
    ) = await (
      AsyncValue.guard(port.reunions),
      AsyncValue.guard(port.placementsAutomatiques),
    ).wait;
    if (!mounted || tour != _tour) return;
    setState(() {
      _reunions = r.value ?? const Reunions();
      _reunionsEnPanne = r.hasError;
      _auto = a.value ?? const PlacementsAutomatiques();
    });
  }

  /// La liste est a l'ecran ; l'enseignant de chacun arrive par petits lots.
  Future<void> _chercher(int tour, int depuis, int nombre) async {
    for (int i = depuis; i < depuis + nombre; i += _lot) {
      List<EleveAPlacer> lus;
      try {
        lus =
            (await ref
                    .read(portPlacerProvider)
                    .elevesAPlacer(depuis: i, taille: _lot))
                .eleves;
      } on Object {
        // La carte garde « Voir les enseignants », qui relit.
        lus = const <EleveAPlacer>[];
      }
      if (!mounted || tour != _tour) return;
      setState(() {
        for (final EleveAPlacer e in lus) {
          _trouves[e.eleve.id] = e;
        }
        for (final EleveAPlacer e
            in (_eleves.value ?? const <EleveAPlacer>[]).skip(i).take(_lot)) {
          _trouves.putIfAbsent(e.eleve.id, () => null);
        }
      });
    }
  }

  Future<void> _lireSuite() async {
    final int? depuis = _suite;
    if (depuis == null || _suiteEnCours) return;
    setState(() => _suiteEnCours = true);
    try {
      final PageAPlacer p = await ref
          .read(portPlacerProvider)
          .elevesAPlacer(depuis: depuis, enseignants: false);
      if (!mounted) return;
      final List<EleveAPlacer> deja = _eleves.value ?? const <EleveAPlacer>[];
      final Set<String> vus = <String>{
        for (final EleveAPlacer e in deja) e.eleve.id,
      };
      setState(() {
        _suite = p.suite;
        _eleves = AsyncValue<List<EleveAPlacer>>.data(<EleveAPlacer>[
          ...deja,
          for (final EleveAPlacer e in p.eleves)
            if (vus.add(e.eleve.id)) e,
        ]);
      });
      unawaited(_chercher(_tour, depuis, p.eleves.length));
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => retour = (message: echecPlacer(e), nature: NatureAvis.echec),
        );
      }
    } finally {
      if (mounted) setState(() => _suiteEnCours = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageShell(
    entete: const SousNavigationDuDomaine(
      domaine: AdminDomaine.elevesFamilles,
      chemin: RoutesGestionEleves.aPlacer,
    ),
    titre: t.placer.titre,
    onRetour: () => retourBureau(context, repli: RoutesGestionEleves.eleves),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        avis,
        if (_reunionsEnPanne) ...<Widget>[
          PhrasePlacer(
            t.placer.reunir.erreur,
            encre: AppPalette.of(context).inkAlert,
          ),
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: const ValueKey<String>('placer-reunir-relire'),
              libelle: t.commun.reessayer,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              onPress: relire,
            ),
          ),
          Ecart.vLg,
        ] else if (!_reunions.vide) ...<Widget>[
          SectionReunir(
            reunions: _reunions,
            enCours: enCours,
            onReunir: (ReunionPossible r) => unawaited(reunir(r)),
            onRetirer: (ReunionDemandee r) => unawaited(retirerReunion(r)),
          ),
          Ecart.vXxl,
        ],
        BlocAsynchrone<List<EleveAPlacer>>(
          key: const ValueKey<String>('placer-liste'),
          valeur: _eleves,
          squelette: const Skeleton.liste(lignes: 4),
          onReessayer: relire,
          vide: EmptyState(
            message: t.placer.vide,
            invitation: t.placer.videSuite,
            icone: AppIcons.creneaux,
            registre: RegistreVide.subi,
          ),
          erreurVersEtat: (Object _, VoidCallback? reessayer) => EtatSysteme(
            nature: NatureEtat.echecServeur,
            phrase: t.placer.erreur,
            onAction: reessayer,
          ),
          construire: (List<EleveAPlacer> eleves) {
            final EleveAPlacer? premier = eleves
                .map((EleveAPlacer e) => _trouves[e.eleve.id])
                .nonNulls
                .where(_proposable)
                .firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                EnColonnes(
                  largeurCarte: 340,
                  enfants: <Widget>[
                    for (final EleveAPlacer e in eleves)
                      _carte(
                        _trouves[e.eleve.id] ?? e,
                        premier: premier?.eleve.id == e.eleve.id,
                        enRecherche: !_trouves.containsKey(e.eleve.id),
                      ),
                  ],
                ),
                if (_suite != null) ...<Widget>[
                  Ecart.vXxl,
                  Center(
                    child: ActionPrincipale(
                      key: const ValueKey<String>('placer-suite'),
                      libelle: t.placer.suite,
                      niveau: NiveauAction.secondaire,
                      pleineLargeur: false,
                      enCours: _suiteEnCours,
                      onPress: () => unawaited(_lireSuite()),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        PlacesAutomatiquement(lu: _auto),
      ],
    ),
  );

  void _ouvrir(EleveAPlacer e) =>
      context.push(RoutesGestionEleves.placerPour(e.eleve.id));

  static bool _proposable(EleveAPlacer e) =>
      e.proposition == null &&
      (e.candidat != null || e.classeProposee != null) &&
      e.voeu.code == null &&
      e.empechement == null;

  /// [premier] : un seul bouton plein par ecran, le premier eleve a proposer.
  Widget _carte(
    EleveAPlacer e, {
    required bool premier,
    required bool enRecherche,
  }) {
    final VoeuPlacer v = e.voeu;
    final PropositionPlacer? p = e.proposition;
    final CandidatPlacer? c = e.candidat;
    final AppPalette palette = AppPalette.of(context);
    final List<HeureCours> heures = v.creneaux;
    return AppCard(
      key: ValueKey<String>('placer-eleve-${e.eleve.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (e.classe case final ClasseEnAttente g)
            TeteClasse(classe: g, ligne: joursDe(heures))
          else
            TetePersonne(
              personne: e.eleve,
              titre: nomEtAge(e.eleve, complet: true),
              ligne: heures.isEmpty ? t.placer.sansHeure : joursDe(heures),
            ),
          if (heures.isNotEmpty) ...<Widget>[
            Ecart.vLg,
            DeuxHeures(
              ici: chezEleve(e.eleve, v.fuseau),
              heuresIci: heures,
              labas: villeEnTete(v.fuseauAcademie),
              heuresLabas: v.academie,
            ),
          ],
          Ecart.vLg,
          if (p != null) ...<Widget>[
            const FiletCarte(),
            Ecart.vLg,
            TetePersonne(
              personne: p.enseignant,
              titre: p.automatique
                  ? t.placer.auto.propose(nom: p.enseignant.nomComplet)
                  : t.placer.propose(nom: p.enseignant.nomComplet),
              ligne: p.perimee
                  ? t.placer.perimee
                  : p.enseignant.feminin
                  ? t.placer.femme.attend
                  : t.placer.homme.attend,
              diametre: AppAvatar.moyen,
            ),
            Ecart.vLg,
            _ouvrirBouton(e, t.placer.voirSuiviProposition),
          ] else if (enRecherche && heures.isNotEmpty && v.code == null)
            PhrasePlacer(t.placer.cherche)
          else if (heures.isEmpty)
            _ouvrirBouton(e, t.placer.direHeures)
          else if (v.code == 'langue_inconnue') ...<Widget>[
            PhrasePlacer(
              t.placer.langue.premiereInconnue,
              encre: palette.inkAlert,
            ),
            Ecart.vLg,
            NoterLangue(eleve: e.eleve, premiere: true, onFait: relire),
          ] else if (e.empechement case final String x) ...<Widget>[
            PhrasePlacer(
              phraseDuCode(t, x, const <String, Object?>{}),
              encre: palette.inkAlert,
            ),
            Ecart.vLg,
            _ouvrirBouton(e, t.placer.titreEleve(prenom: e.eleve.prenom)),
          ] else if (v.code == 'famille_reflechit')
            PhrasePlacer(t.placer.familleReflechit)
          else if (e.classeProposee case final ClassePlacer g) ...<Widget>[
            const FiletCarte(),
            Ecart.vLg,
            ClasseExistante(
              classe: g,
              fuseau: v.fuseauAcademie,
              principale: premier,
              enCours: enCours == 'classe-${e.eleve.id}-${g.id}',
              onMettre: enCours == null
                  ? () => unawaited(mettre(e.eleve, g))
                  : null,
            ),
            Ecart.vXs,
            ActionPrincipale(
              key: ValueKey<String>('placer-autres-${e.eleve.id}'),
              libelle: t.placer.existante.autres,
              niveau: NiveauAction.tertiaire,
              onPress: () => _ouvrir(e),
            ),
          ] else if (c != null) ...<Widget>[
            const FiletCarte(),
            Ecart.vLg,
            TetePersonne(
              personne: c.personne,
              titre: titreCandidat(c),
              ligne: voisinCandidat(c),
              diametre: AppAvatar.moyen,
            ),
            if (phraseLangue(
                  c.langue,
                  seconde: c.seconde,
                  plusieurs: (e.classe?.eleves.length ?? 1) > 1,
                )
                case final String l) ...<Widget>[
              Ecart.vMd,
              PhrasePlacer(l, forte: c.seconde),
            ],
            Ecart.vLg,
            ActionPrincipale(
              key: ValueKey<String>('placer-proposer-${e.eleve.id}'),
              libelle: t.placer.proposerA(nom: c.personne.prenom),
              niveau: premier
                  ? NiveauAction.principale
                  : NiveauAction.secondaire,
              enCours: enCours == 'proposer-${e.eleve.id}-${c.personne.id}',
              onPress: enCours == null
                  ? () => unawaited(proposer(e.eleve, c.personne))
                  : null,
            ),
            Ecart.vXs,
            Wrap(
              alignment: WrapAlignment.center,
              children: <Widget>[
                ActionPrincipale(
                  key: ValueKey<String>('placer-journee-${e.eleve.id}'),
                  libelle: t.placer.voirJournee(
                    deNom: deDevant(c.personne.prenom),
                  ),
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  onPress: () =>
                      unawaited(voirJournee(c.personne, e.eleve, voeu: v)),
                ),
                ActionPrincipale(
                  key: ValueKey<String>('placer-autres-${e.eleve.id}'),
                  libelle: t.placer.autres,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  onPress: () => _ouvrir(e),
                ),
              ],
            ),
          ] else if (_trouves[e.eleve.id]?.sansLangue ?? false) ...<Widget>[
            SansLangue(
              voeu: v,
              eleves: e.classe?.eleves ?? <PersonnePlacer>[e.eleve],
              feminin: e.eleve.feminin,
              onFait: relire,
            ),
            Ecart.vXs,
            _ouvrirBouton(e, t.placer.titreEleve(prenom: e.eleve.prenom)),
          ] else if (_trouves[e.eleve.id] == null)
            // La recherche n'a pas abouti : on ne dit pas « personne ».
            _ouvrirBouton(e, t.placer.voirEnseignants)
          else ...<Widget>[
            PhrasePlacer(
              memeHeure(v.academie)
                  ? t.placer.personneLibre(heure: heureDe(v.academie.first))
                  : t.placer.personneLibreCesHeures,
              encre: palette.inkAlert,
              forte: true,
            ),
            Ecart.vLg,
            _ouvrirBouton(e, t.placer.trouverHeure),
          ],
        ],
      ),
    );
  }

  Widget _ouvrirBouton(EleveAPlacer e, String libelle) => ActionPrincipale(
    key: ValueKey<String>('placer-ouvrir-${e.eleve.id}'),
    libelle: libelle,
    niveau: NiveauAction.secondaire,
    onPress: () => _ouvrir(e),
  );
}
