/// La page « Planning » de la direction, les seances de la semaine toutes
/// classes confondues, jour par jour.
///
/// La navigation d'une semaine a l'autre passe par `BarrePrecedentSuivant`
/// (jamais deux boutons a libelle). Le jour porte un en-tete et une carte a
/// lignes fines (K-55) ; une ligne dit la classe (son nom distinct, R16),
/// l'horaire, l'enseignant ou « Sans enseignant », et l'etat en pastille. Rien
/// n'est appuyable : un rapport, jamais un bouton grise (D9).
///
/// Etats : chargement (`Skeleton`), contenu, vide (`EmptyState`), erreur
/// (`EtatSysteme`, « Reessayer »), hors ligne (le bandeau de `PageShell` ;
/// `EtatSansDonnees` seulement si rien n'a pu etre lu), et port absent («
/// disponible au branchement serveur »).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/admin_domaine.dart';
import '../../core/admin/port_planning_direction.dart';
import '../../core/admin/port_remplacements_direction.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/classes/nom_classe_distinct.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/domain/enums.dart' show StatutSeance;
import '../../core/enseignant/port_absences_periode.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../absences_eleve/correction_seance.dart';
import '../absences_eleve/feuille_absence_eleve.dart';
import '../cours_direct/carte_cours_direct.dart';
import '../cours_direct/feuille_remplacer.dart';
import '../cours_direct/gestes_cours.dart';
import '../tc_observation_ui/routes_tc_g.dart';
import 'ligne_seance_direction.dart';
import 'planning_libelles.dart';
import 'section_absences_annoncees.dart';
import 'section_seances_reportees.dart';

/// L'ecran « Planning ».
class PlanningPage extends ConsumerStatefulWidget {
  /// Cree l'ecran. [semaineInitiale] (tout jour de la semaine voulue) sert
  /// aux tests ; par defaut, la semaine en cours.
  const PlanningPage({super.key, this.semaineInitiale});

  /// Un jour de la semaine a ouvrir, ou `null` pour la semaine en cours.
  final DateTime? semaineInitiale;

  @override
  ConsumerState<PlanningPage> createState() => _PlanningPageEtat();
}

class _PlanningPageEtat extends ConsumerState<PlanningPage> {
  // Le lundi courant se recalcule a chaque rendu, au fuseau du profil : quand
  // ce fuseau arrive apres le premier rendu, la semaine affichee suit.
  int _ecart = 0;

  void _aller(int semaines) => setState(() => _ecart += semaines);

  void _relire() => ref
    ..invalidate(planningSemaineProvider)
    ..invalidate(remplacementsSemaineProvider)
    ..invalidate(coursTerminesProvider)
    ..invalidate(seancesReporteesProvider)
    ..invalidate(absencesDirectionProvider)
    ..invalidate(coursDirectProvider);

  /// La salle s'ouvre, ou la raison se dit en haut de l'ecran.
  Future<void> _rejoindre(SeancePlanning s) async {
    final String? refus = await rejoindreEnDirection(
      context,
      ref,
      seanceId: s.id,
    );
    if (refus != null && mounted) {
      ref.read(avisEphemereProvider.notifier).echec(refus);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(monHorlogeProvider);
    final DateTime courante = lundiDe(widget.semaineInitiale ?? DateTime.now());
    final DateTime lundi = DateTime(
      courante.year,
      courante.month,
      courante.day + 7 * _ecart,
    );
    final l = t.admin.planning;
    final AsyncValue<List<SeancePlanning>> lecture = ref.watch(
      planningSemaineProvider(lundi),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final String semaine = libelleSemaine(lundi);
    // Sans port, aucun geste ni bilan : rien n'est invente.
    final bool remplacementsBranches =
        ref.watch(portRemplacementsDirectionProvider) != null;
    final AsyncValue<BilanRemplacements?> bilan = ref.watch(
      remplacementsSemaineProvider(lundi),
    );
    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.classes,
        chemin: Routes.adminOperationsPlanning,
      ),
      titre: l.titre,
      sousTitre: l.sousTitre,
      child: ColonneCorps(
        children: <Widget>[
          // Le cours qui se tient, avant tout : les alertes de seance ouvrent
          // cette page.
          const SectionCoursDirect(),
          // SNT : les seances reportees, un geste attendu, en tete ; rien quand
          // il n'y en a pas.
          const SectionSeancesReportees(),
          // Les absences annoncees par les enseignants, en cours et a venir ;
          // rien quand il n'y en a pas.
          const SectionAbsencesAnnoncees(),
          BarrePrecedentSuivant(
            key: const ValueKey<String>('planning-navigation'),
            position: semaine,
            positionSemantique: semaine,
            libellePrecedent: l.precedente,
            libelleSuivant: l.suivante,
            onPrecedent: () => _aller(-1),
            onSuivant: () => _aller(1),
          ),
          if (lundi != courante) ...<Widget>[
            Ecart.vSm,
            LienFleche(
              key: const ValueKey<String>('planning-cette-semaine'),
              libelle: l.cetteSemaine,
              alignerEnDebut: true,
              onPress: () => setState(() => _ecart = 0),
            ),
          ],
          Ecart.vXl,
          BlocAsynchrone<List<SeancePlanning>>(
            key: const ValueKey<String>('planning-bloc'),
            valeur: lecture,
            squelette: const Skeleton.liste(lignes: 4),
            onReessayer: _relire,
            estVide: (List<SeancePlanning> s) => s.isEmpty,
            vide: EmptyState(
              key: const ValueKey<String>('planning-vide'),
              message: l.vide,
              invitation: l.videDetail,
              icone: AppIcons.planningGlobal,
            ),
            erreurVersEtat: (Object erreur, VoidCallback? reessayer) {
              // Port absent : ni un echec, ni un vide. Rien ne se reessaie.
              if (erreur is CapaciteIndisponible) {
                return EtatSysteme(
                  key: const ValueKey<String>('planning-indisponible'),
                  nature: NatureEtat.indisponible,
                  titre: t.commun.etats.branchementServeur,
                  phrase: l.indisponiblePhrase,
                  dependance: erreur.dependance,
                );
              }
              return horsLigne
                  ? EtatSansDonnees(
                      key: const ValueKey<String>('planning-sans-donnees'),
                      quoi: l.sansDonnees,
                      onAction: reessayer,
                    )
                  : EtatSysteme(
                      key: const ValueKey<String>('planning-erreur'),
                      nature: NatureEtat.echecServeur,
                      phrase: l.erreur,
                      onAction: reessayer,
                    );
            },
            construire: (List<SeancePlanning> seances) => _Jours(
              jours: parJour(seances),
              remplacements:
                  bilan.value?.seances ??
                  const <String, RemplacementSeanceDirection>{},
              termines:
                  ref.watch(coursTerminesProvider(lundi)).value ??
                  const <String, CoursTermine>{},
              peutDesigner: remplacementsBranches,
              onRemplacer: (SeancePlanning s) => ouvrirRemplacerEnseignant(
                context,
                classe: s.classe,
                seanceId: s.id,
              ),
              // La capacite d'observer en direction, lue dans la session
              // (jamais un role en dur dans l'ecran) ; le serveur rejuge tout a
              // l'entree (`entrer_observation`).
              peutRegarder: ref.watch(sessionProvider).observeEnDirection,
              onRejoindre: (SeancePlanning s) => unawaited(_rejoindre(s)),
              onRegarder: (SeancePlanning s) =>
                  context.push(RoutesTcG.versObservation(s.id)),
              // Noter l'absence d'un eleve, et corriger une seance notee a
              // tort « enseignant absent » (01/01/2027).
              gereAbsences:
                  ref
                      .watch(capacitesDirectionProvider)
                      .value
                      ?.a(CapaciteDirection.seancesGerer) ??
                  false,
              onAbsence: (SeancePlanning s) => unawaited(
                ouvrirFeuilleAbsenceEleve(
                  context,
                  cible: (eleveId: null, seanceId: s.id),
                ),
              ),
              onCorriger: (SeancePlanning s) => unawaited(
                ouvrirCorrectionSeance(context, ref, seanceId: s.id),
              ),
            ),
          ),
          if (remplacementsBranches) ...<Widget>[
            Ecart.vXxl,
            _BilanRemplacements(
              bilan: bilan,
              onReessayer: () => ref.invalidate(remplacementsSemaineProvider),
            ),
          ],
        ],
      ),
    );
  }
}

/// Les jours de la semaine qui ont des seances, chacun avec sa carte.
class _Jours extends StatelessWidget {
  const _Jours({
    required this.jours,
    required this.remplacements,
    required this.termines,
    required this.peutDesigner,
    required this.onRemplacer,
    this.peutRegarder = false,
    this.onRejoindre,
    this.onRegarder,
    this.gereAbsences = false,
    this.onAbsence,
    this.onCorriger,
  });

  final Map<DateTime, List<SeancePlanning>> jours;
  final Map<String, RemplacementSeanceDirection> remplacements;

  /// Presents et point de fin de seance de chaque cours termine.
  final Map<String, CoursTermine> termines;
  final bool peutDesigner;
  final void Function(SeancePlanning seance) onRemplacer;

  /// La direction peut regarder la salle d'une seance en direct.
  final bool peutRegarder;
  final void Function(SeancePlanning seance)? onRejoindre;
  final void Function(SeancePlanning seance)? onRegarder;

  /// Noter l'absence annoncee d'un eleve et corriger une seance
  /// (`seances.gerer`).
  final bool gereAbsences;
  final void Function(SeancePlanning seance)? onAbsence;
  final void Function(SeancePlanning seance)? onCorriger;

  /// Une seance passee « enseignant absent » se corrige ; une seance prevue ou
  /// en cours recoit l'absence d'un eleve. Le serveur rejuge tout.
  bool _corrigeable(SeancePlanning s) =>
      gereAbsences &&
      onCorriger != null &&
      s.statut == StatutSeance.enseignantAbsent;

  bool _absenceANoter(SeancePlanning s, DateTime maintenant) =>
      gereAbsences &&
      onAbsence != null &&
      // Une seance « enseignant absent » a corriger attend d'abord l'absence
      // de chacun de ses eleves.
      (s.statut == StatutSeance.enseignantAbsent ||
          s.fin.isAfter(maintenant) &&
              (s.statut == StatutSeance.planifiee ||
                  s.statut == StatutSeance.preflight ||
                  s.statut == StatutSeance.enCours));

  /// « Regarder la salle » n'est propose que pendant la seance (salle ouverte
  /// ou seance commencee, avant sa fin) : un geste qui ne peut pas aboutir
  /// n'est pas rendu. Le serveur rejuge la fenetre a l'entree.
  bool _regardable(SeancePlanning s, DateTime maintenant) =>
      peutRegarder && onRegarder != null && s.enCoursA(maintenant);

  /// Le geste est propose sur une seance prevue, a venir, pas encore remplacee
  /// ; H28 : et pendant la seance, remplacee ou non (le remplacant retenu a pu
  /// la laisser). Le serveur rejuge tout a l'envoi : fenetre
  /// (`seance_non_tenue_minutes`), enseignant dans la salle, eleves, enseignant
  /// libre et jamais deja retenu.
  bool _designable(SeancePlanning s, DateTime maintenant) =>
      peutDesigner &&
      remplacements[s.id]?.etat != EtatRemplacementSeance.absencesAnnoncees &&
      (s.enCoursA(maintenant) ||
          (s.statut == StatutSeance.planifiee &&
              s.debut.isAfter(maintenant) &&
              remplacements[s.id]?.etat != EtatRemplacementSeance.remplacee));

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey<String>('planning-jours'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xl,
      children: <Widget>[
        for (final MapEntry<DateTime, List<SeancePlanning>> jour
            in jours.entries)
          Column(
            key: ValueKey<String>('planning-jour-${jour.key.weekday}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SectionHeader(
                titre: libelleJour(jour.key),
                compteur: jour.value.length,
              ),
              Ecart.vMd,
              CarteLignes(
                lignes: <Widget>[
                  for (final SeancePlanning s in jour.value)
                    LigneSeanceDirection(
                      key: ValueKey<String>('planning-seance-${s.id}'),
                      classe: s.classe,
                      detail: <String>[
                        libelleHorairePlanning(s),
                        libelleEnseignantPlanning(s.enseignant),
                        ?libelleRemplacementSeance(remplacements[s.id]),
                        ?libelleCoursTermine(termines[s.id]),
                      ].join('\n'),
                      statut: s.statut,
                      mot: libelleStatutPlanning(s.statut, remplacements[s.id]),
                      actions: <EntreeAction>[
                        if (_regardable(s, DateTime.now()))
                          EntreeAction(
                            libelle: t.coursDirect.rejoindre,
                            onChoix: () => onRejoindre!(s),
                          ),
                        if (_designable(s, DateTime.now()))
                          EntreeAction(
                            libelle: t.coursDirect.remplacer,
                            onChoix: () => onRemplacer(s),
                          ),
                        if (_regardable(s, DateTime.now()))
                          EntreeAction(
                            libelle: t.coursDirect.regarder,
                            onChoix: () => onRegarder!(s),
                          ),
                        if (_absenceANoter(s, DateTime.now()))
                          EntreeAction(
                            libelle: t.absenceEleve.action(
                              deClasse: deDevant(s.classe),
                            ),
                            onChoix: () => onAbsence!(s),
                          ),
                        if (_corrigeable(s))
                          EntreeAction(
                            libelle: t.absenceEleve.corriger.action(
                              deClasse: deDevant(s.classe),
                            ),
                            onChoix: () => onCorriger!(s),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

/// Le bilan des remplacements de la semaine, par titulaire et par classe.
/// Aucun seuil : les chiffres sont dits, la decision reste a la direction.
class _BilanRemplacements extends StatelessWidget {
  const _BilanRemplacements({required this.bilan, required this.onReessayer});

  final AsyncValue<BilanRemplacements?> bilan;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final r = t.admin.planning.remplacement;
    final TextTheme textes = Theme.of(context).textTheme;
    final List<RemplacementsTitulaire> lignes =
        bilan.value?.parTitulaire ?? const <RemplacementsTitulaire>[];
    return Column(
      key: const ValueKey<String>('planning-remplacements'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SectionHeader(
          titre: r.bilanTitre,
          compteur: bilan.hasValue ? lignes.length : null,
        ),
        Ecart.vXs,
        TexteSansCoupure(r.bilanContexte, style: textes.bodyMedium),
        Ecart.vMd,
        if (bilan.hasError && !bilan.hasValue)
          EtatSysteme(
            key: const ValueKey<String>('planning-remplacements-erreur'),
            nature: NatureEtat.echecServeur,
            phrase: r.bilanErreur,
            onAction: onReessayer,
          )
        else if (!bilan.hasValue)
          const Skeleton.liste(lignes: 2)
        else if (lignes.isEmpty)
          TexteSansCoupure(
            r.bilanVide,
            key: const ValueKey<String>('planning-remplacements-vide'),
            style: textes.bodyMedium,
          )
        else ...<Widget>[
          CarteLignes(
            lignes: <Widget>[
              for (final RemplacementsTitulaire l in lignes)
                SettingRow(
                  key: ValueKey<String>(
                    'planning-remplacements-${l.titulaireId}-${l.groupeId}',
                  ),
                  title: r.bilanLigne(
                    titulaire: l.titulaire,
                    classe: nomClasseDistinct(
                      l.classe,
                      numero: l.numeroDansFamille,
                    ),
                  ),
                  description: r.bilanDetail(
                    seances: '${l.seances}',
                    remplacees: '${l.remplacees}',
                    sans: '${l.sansRemplacant}',
                  ),
                  // La direction peut retirer la classe et la confier a un
                  // autre enseignant.
                  lien: true,
                  onPress: () => ouvrirRemplacerEnseignant(
                    context,
                    classe: nomClasseDistinct(
                      l.classe,
                      numero: l.numeroDansFamille,
                    ),
                    classeId: l.groupeId,
                    titulaire: l.titulaire,
                  ),
                ),
            ],
          ),
          Ecart.vSm,
          LienFleche(
            key: const ValueKey<String>('planning-remplacements-classes'),
            libelle: r.voirClasses,
            alignerEnDebut: true,
            onPress: () => context.go(Routes.adminOperationsGroupes),
          ),
        ],
      ],
    );
  }
}
