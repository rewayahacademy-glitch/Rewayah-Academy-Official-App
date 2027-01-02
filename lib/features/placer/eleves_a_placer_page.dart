/// « Eleves a placer » : ceux qui attendent, et pour chacun l'enseignant qui
/// convient le mieux. La direction propose, l'enseignant repond.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/fraicheur/avis_ephemere.dart' show NatureAvis;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/placer/modele_placer.dart';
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
import 'composants_placer.dart';
import 'gestes_placer.dart';
import 'phrases_placer.dart';

/// La liste de ceux qui attendent.
class ElevesAPlacerPage extends ConsumerStatefulWidget {
  const ElevesAPlacerPage({super.key});

  @override
  ConsumerState<ElevesAPlacerPage> createState() => _EtatElevesAPlacer();
}

class _EtatElevesAPlacer extends ConsumerState<ElevesAPlacerPage>
    with GestesPlacer<ElevesAPlacerPage> {
  AsyncValue<List<EleveAPlacer>> _eleves =
      const AsyncValue<List<EleveAPlacer>>.loading();
  int? _suite;
  bool _suiteEnCours = false;

  @override
  void initState() {
    super.initState();
    unawaited(_lire());
  }

  @override
  void relire() => unawaited(_lire());

  Future<void> _lire() async {
    final AsyncValue<PageAPlacer> lu = await AsyncValue.guard<PageAPlacer>(
      () => ref.read(portPlacerProvider).elevesAPlacer(),
    );
    if (!mounted) return;
    setState(() {
      _eleves = lu.whenData((PageAPlacer p) => p.eleves);
      _suite = lu.value?.suite;
    });
  }

  Future<void> _lireSuite() async {
    final int? depuis = _suite;
    if (depuis == null || _suiteEnCours) return;
    setState(() => _suiteEnCours = true);
    try {
      final PageAPlacer p = await ref
          .read(portPlacerProvider)
          .elevesAPlacer(depuis: depuis);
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
    titre: t.placer.titre,
    onRetour: () => retourBureau(context, repli: RoutesGestionEleves.eleves),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        avis,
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
          construire: (List<EleveAPlacer> eleves) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              EnColonnes(
                largeurCarte: 340,
                enfants: <Widget>[
                  for (final EleveAPlacer e in eleves)
                    _carte(
                      e,
                      premier: identical(
                        e,
                        eleves.where(_proposable).firstOrNull,
                      ),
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
          ),
        ),
      ],
    ),
  );

  void _ouvrir(EleveAPlacer e) =>
      context.push(RoutesGestionEleves.placerPour(e.eleve.id));

  static bool _proposable(EleveAPlacer e) =>
      e.proposition == null && e.candidat != null && e.voeu.code == null;

  /// [premier] : un seul bouton plein par ecran, le premier eleve a proposer.
  Widget _carte(EleveAPlacer e, {required bool premier}) {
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
              titre: t.placer.propose(nom: p.enseignant.nomComplet),
              ligne: p.perimee
                  ? t.placer.perimee
                  : p.enseignant.feminin
                  ? t.placer.femme.attend
                  : t.placer.homme.attend,
              diametre: AppAvatar.moyen,
            ),
            Ecart.vLg,
            _ouvrirBouton(e, t.placer.voirSuiviProposition),
          ] else if (heures.isEmpty)
            _ouvrirBouton(e, t.placer.direHeures)
          else if (v.code == 'famille_reflechit')
            PhrasePlacer(t.placer.familleReflechit)
          else if (c != null) ...<Widget>[
            const FiletCarte(),
            Ecart.vLg,
            TetePersonne(
              personne: c.personne,
              titre: titreCandidat(c),
              ligne: voisinCandidat(c),
              diametre: AppAvatar.moyen,
            ),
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
          ] else ...<Widget>[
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
