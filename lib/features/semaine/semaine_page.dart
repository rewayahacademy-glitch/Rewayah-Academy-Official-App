// « La semaine » (maquette vue-semaine, approuvee par le directeur le
// 02/01/2027) : une seule page pour l'enseignant, la famille et l'adulte qui
// suit ses propres cours. Une liste par jour, jamais une grille ni une legende
// ; l'heure de la personne en grand, celle de l'autre dessous. Elle remplace le
// planning par classe de la famille.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/enseignant/absence_remplacement.dart'
    show etatsAbsenceProvider;
import '../../core/enseignant/eleves_a_savoir.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/planning/service_planning.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/port_interlocuteurs.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_tile.dart' show AppAvatar;
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_famille/seances_reportees_famille.dart';
import '../foyer/photo_eleve.dart';
import '../journee/journee_page.dart' show heureEnseignantProvider;
import 'lignes_semaine.dart';
import 'modele_semaine.dart';
import 'semaine_donnees.dart';

/// Pour qui la page se lit.
enum PourQui {
  /// L'enseignant : ses cours et ses heures libres.
  enseignant,

  /// Un parent : tous les enfants du foyer.
  famille,

  /// L'adulte qui suit ses propres cours.
  soi,
}

/// La page de la semaine.
class SemainePage extends ConsumerWidget {
  /// Cree la page.
  const SemainePage({required this.pour, super.key});

  /// Qui la lit.
  final PourQui pour;

  String get _titre =>
      pour == PourQui.famille ? t.semaine.titre : t.semaine.mienne;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // L'heure et le jour se lisent au fuseau du profil : tout se redessine
    // quand il arrive.
    ref.watch(monHorlogeProvider);
    final DateTime Function() lire = ref.watch(heureEnseignantProvider);
    return PageShell(
      titre: _titre,
      sousTitre: lieuDesHeures(lire()),
      mentionHorsLigne: true,
      onRetour: () => retourBureau(
        context,
        repli: switch (pour) {
          PourQui.enseignant => Routes.enseignantJournee,
          PourQui.famille => Routes.tuteurAccueil,
          PourQui.soi => Routes.eleveAdulte,
        },
      ),
      child: switch (pour) {
        PourQui.enseignant => _CorpsEnseignant(titre: _titre, lire: lire),
        PourQui.famille || PourQui.soi => _CorpsFamille(
          titre: _titre,
          lire: lire,
          pourSoi: pour == PourQui.soi,
        ),
      },
    );
  }
}

/// Vrai tant qu'une lecture n'a ni repondu ni echoue.
bool _enRoute(AsyncValue<Object?> v) =>
    v.isLoading && !v.hasValue && !v.hasError;

/// L'heure de l'autre pour chaque classe de [groupes].
Map<String, AsyncValue<InterlocuteursClasse?>> _interlocuteurs(
  WidgetRef ref,
  Iterable<String?> groupes,
) => <String, AsyncValue<InterlocuteursClasse?>>{
  for (final String g in groupes.nonNulls.toSet())
    g: ref.watch(interlocuteursClasseProvider(g)),
};

Map<String, T> _valeurs<T extends Object>(Map<String, AsyncValue<T?>> lues) =>
    <String, T>{
      for (final MapEntry<String, AsyncValue<T?>> e in lues.entries)
        e.key: ?e.value.value,
    };

class _CorpsEnseignant extends ConsumerWidget {
  const _CorpsEnseignant({required this.titre, required this.lire});

  final String titre;
  final DateTime Function() lire;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<SeanceEnseignant>> lues = ref.watch(
      seancesEnseignantProvider,
    );
    final AsyncValue<List<Seance>> parEleve = ref.watch(coursParEleveProvider);
    final AsyncValue<Set<AbsenceDuCours>> absences = ref.watch(
      absencesDeMesCoursProvider,
    );
    final DateTime maintenant = lire();
    final List<SeanceEnseignant> seances =
        <SeanceEnseignant>[
          for (final SeanceEnseignant s
              in lues.value ?? const <SeanceEnseignant>[])
            if (dansLaFenetre(s.debut, maintenant)) s,
        ]..sort(
          (SeanceEnseignant a, SeanceEnseignant b) =>
              a.debut.compareTo(b.debut),
        );
    final Map<String, AsyncValue<InterlocuteursClasse?>> interlocuteurs =
        _interlocuteurs(ref, seances.map((SeanceEnseignant s) => s.groupeId));
    // Ou l'on reprend ne se sait que pour la prochaine seance d'une classe.
    final Map<String, AsyncValue<ElevesASavoir?>> aSavoir =
        <String, AsyncValue<ElevesASavoir?>>{
          for (final String id in _prochaines(seances, maintenant))
            id: ref.watch(elevesASavoirProvider(id)),
        };
    final String? moi = ref.watch(profilCourantProvider);
    final List<Creneau> cases = moi == null
        ? const <Creneau>[]
        : ref.watch(disponibilitesProvider(moi)).value ?? const <Creneau>[];
    final FuseauVu? fuseau = ref.watch(monHorlogeProvider).value?.moi;
    final Map<String, List<({String id, String prenom})>> eleves =
        <String, List<({String id, String prenom})>>{};
    for (final Seance s in parEleve.value ?? const <Seance>[]) {
      if (s.elevePrenom.trim().isEmpty) continue;
      eleves.putIfAbsent(s.id, () => <({String id, String prenom})>[]).add((
        id: s.eleveId,
        prenom: s.elevePrenom.trim(),
      ));
    }
    final Set<String> reportees = <String>{
      for (final SeanceReportee r
          in ref.watch(mesSeancesReporteesProvider).value ??
              const <SeanceReportee>[])
        r.seanceId,
    };
    void relire() => ref
      ..invalidate(seancesEnseignantProvider)
      ..invalidate(coursParEleveProvider)
      ..invalidate(absencesDeMesCoursProvider);
    return _Lecture(
      valeur: lues,
      enRoute: <AsyncValue<Object?>>[
        parEleve,
        absences,
        ...interlocuteurs.values,
        ...aSavoir.values,
      ].any(_enRoute),
      onReessayer: relire,
      lire: lire,
      bascules: <DateTime>[
        for (final SeanceEnseignant s in seances) ...<DateTime>[s.debut, s.fin],
      ],
      construire: (DateTime a) {
        final List<LigneSemaine> lignes = lignesEnseignant(
          seances,
          maintenant: a,
          eleves: eleves,
          absences: absences.value ?? const <AbsenceDuCours>{},
          aSavoir: _valeurs(aSavoir),
          interlocuteurs: _valeurs(interlocuteurs),
          reportees: reportees,
          declarees: ref.watch(etatsAbsenceProvider),
        );
        return composerSemaine(
          titre: titre,
          lignes: lignes,
          maintenant: a,
          libres: fuseau == null
              ? const <Intervalle>[]
              : heuresLibres(
                  creneaux: cases,
                  fuseau: fuseau,
                  occupes: <Intervalle>[
                    for (final LigneSemaine l in lignes)
                      if (l.occupe) (debut: l.debut, fin: l.fin),
                  ],
                  maintenant: a,
                ),
        );
      },
      vide: t.semaine.videEnseignant,
      onOuvrir: (LigneSemaine l) => unawaited(
        GoRouter.of(context).push<void>(Routes.groupePour(l.groupeId!)),
      ),
      pied: LienFleche(
        key: const ValueKey<String>('semaine-heures-libres'),
        libelle: t.semaine.changerHeures,
        alignerEnDebut: true,
        onPress: () => unawaited(
          GoRouter.of(context).push<void>(Routes.enseignantCreneaux),
        ),
      ),
    );
  }

  /// La prochaine seance de chaque classe (et celle qui se tient).
  static Iterable<String> _prochaines(
    List<SeanceEnseignant> seances,
    DateTime maintenant,
  ) {
    final Set<String> classes = <String>{};
    return <String>[
      for (final SeanceEnseignant s in seances)
        if (!s.aCreer &&
            (s.statut?.seRejoint ?? true) &&
            maintenant.isBefore(s.fin) &&
            classes.add(s.groupeId ?? s.id))
          s.id,
    ];
  }
}

class _CorpsFamille extends ConsumerWidget {
  const _CorpsFamille({
    required this.titre,
    required this.lire,
    required this.pourSoi,
  });

  final String titre;
  final DateTime Function() lire;
  final bool pourSoi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Seance>> lues = ref.watch(
      pourSoi ? seancesProvider : coursParEleveProvider,
    );
    final AsyncValue<Set<AbsenceDuCours>> absences = ref.watch(
      absencesDeMesCoursProvider,
    );
    final List<ReportFamille> reports =
        ref.watch(seancesReporteesFamilleProvider).value ??
        const <ReportFamille>[];
    final DateTime maintenant = lire();
    final List<Seance> seances = <Seance>[
      for (final Seance s in lues.value ?? const <Seance>[])
        if (dansLaFenetre(s.debut, maintenant)) s,
    ];
    final Map<String, AsyncValue<InterlocuteursClasse?>> interlocuteurs =
        _interlocuteurs(ref, seances.map((Seance s) => s.groupeId));
    final GoRouter routeur = GoRouter.of(context);
    return _Lecture(
      valeur: lues,
      enRoute: <AsyncValue<Object?>>[
        absences,
        ...interlocuteurs.values,
      ].any(_enRoute),
      onReessayer: () => ref
        ..invalidate(pourSoi ? seancesProvider : coursParEleveProvider)
        ..invalidate(absencesDeMesCoursProvider),
      lire: lire,
      bascules: <DateTime>[
        for (final Seance s in seances) ...<DateTime>[s.debut, s.fin],
      ],
      // Une seance d'avant aujourd'hui, reportee : sa ligne n'est plus la, sa
      // nouvelle date se dit en tete.
      tete: BlocSeancesReporteesFamille(
        eleveId: pourSoi ? ref.watch(profilCourantProvider) ?? '' : null,
        enTete: true,
        sauf: <String>{
          for (final Seance s in seances) ?reportDe(s, reports)?.id,
        },
      ),
      construire: (DateTime a) => composerSemaine(
        titre: titre,
        lignes: lignesFamille(
          seances,
          maintenant: a,
          absences: absences.value ?? const <AbsenceDuCours>{},
          interlocuteurs: _valeurs(interlocuteurs),
          reports: reports,
          pourSoi: pourSoi,
        ),
        maintenant: a,
      ),
      vide: pourSoi ? t.semaine.videAdulte : t.semaine.videFamille,
      onOuvrir: (LigneSemaine l) => pourSoi
          ? routeur.go(Routes.eleveAdulteClasse)
          : unawaited(
              routeur.push<void>(
                Routes.classePour(l.groupeId!, eleveId: l.eleveId),
              ),
            ),
    );
  }
}

/// Les etats de la page, les memes pour tous : chargement, echec (et hors
/// ligne), vide, contenu. L'heure de l'autre et le prenom des eleves arrivent
/// avec la liste : rien ne pousse la page apres coup ; un echec d'une de ces
/// lectures n'emporte que ce qu'elle disait.
class _Lecture extends StatelessWidget {
  const _Lecture({
    required this.valeur,
    required this.enRoute,
    required this.onReessayer,
    required this.lire,
    required this.bascules,
    required this.construire,
    required this.vide,
    required this.onOuvrir,
    this.tete,
    this.pied,
  });

  final AsyncValue<List<Object>> valeur;
  final bool enRoute;
  final VoidCallback onReessayer;
  final DateTime Function() lire;
  final List<DateTime> bascules;
  final Semaine Function(DateTime maintenant) construire;
  final String vide;
  final void Function(LigneSemaine ligne) onOuvrir;
  final Widget? tete;
  final Widget? pied;

  @override
  Widget build(BuildContext context) {
    final Widget? enTete = tete;
    final Widget? dessous = pied;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?enTete,
        BlocAsynchrone<List<Object>>(
          valeur: valeur.hasValue && enRoute
              ? const AsyncValue<List<Object>>.loading()
              : valeur,
          squelette: const Skeleton.liste(lignes: 5),
          titreEchec: t.semaine.erreur,
          onReessayer: onReessayer,
          construire: (List<Object> _) => CadenceSeance(
            lire: lire,
            instants: bascules,
            constructeur: (DateTime maintenant) {
              final Semaine s = construire(maintenant);
              return s.vide
                  ? EmptyState(
                      key: const ValueKey<String>('semaine-vide'),
                      message: t.semaine.videTitre,
                      invitation: vide,
                      icone: AppIcons.journee,
                      registre: RegistreVide.subi,
                    )
                  : _Contenu(semaine: s, onOuvrir: onOuvrir);
            },
          ),
        ),
        if (dessous != null) ...<Widget>[
          Ecart.vLg,
          Align(alignment: AlignmentDirectional.centerStart, child: dessous),
        ],
      ],
    );
  }
}

/// Telephone : cette semaine, puis la suivante. Des 840 : cote a cote.
class _Contenu extends StatelessWidget {
  const _Contenu({required this.semaine, required this.onOuvrir});

  final Semaine semaine;
  final void Function(LigneSemaine ligne) onOuvrir;

  @override
  Widget build(BuildContext context) {
    final Widget ceci = _Partie(
      titre: t.semaine.cetteSemaine,
      jours: semaine.cetteSemaine,
      rien: t.semaine.rienCetteSemaine,
      onOuvrir: onOuvrir,
    );
    final Widget suite = _Partie(
      titre: t.semaine.suivante,
      jours: semaine.suivante,
      rien: t.semaine.rienSuivante,
      onOuvrir: onOuvrir,
    );
    return AppGabarit.classe(MediaQuery.sizeOf(context).width).index >=
            ClasseLargeur.etendue.index
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: ceci),
              const SizedBox(width: AppSpacing.xl),
              Expanded(child: suite),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[ceci, Ecart.vXl, suite],
          );
  }
}

/// Une semaine : son titre, puis une carte ou les jours se suivent.
class _Partie extends StatelessWidget {
  const _Partie({
    required this.titre,
    required this.jours,
    required this.rien,
    required this.onOuvrir,
  });

  final String titre;
  final List<JourSemaine> jours;
  final String rien;
  final void Function(LigneSemaine ligne) onOuvrir;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: TexteSansCoupure(titre, style: textes.titleMedium),
        ),
        Ecart.vMd,
        AppCard(
          marge: AppSpacing.lg,
          child: jours.isEmpty
              ? Text(
                  rien,
                  style: palette.inkMuted.applyTo(
                    textes.bodyLarge ?? const TextStyle(),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final (int i, JourSemaine j)
                        in jours.indexed) ...<Widget>[
                      if (i > 0) ...<Widget>[
                        Ecart.vSm,
                        const FiletCarte(),
                        Ecart.vLg,
                      ],
                      Semantics(
                        header: true,
                        child: TexteSansCoupure(
                          j.titre,
                          style: textes.titleMedium,
                        ),
                      ),
                      Ecart.vSm,
                      for (final LigneSemaine l in j.lignes)
                        _Ligne(
                          ligne: l,
                          onPress: l.groupeId == null
                              ? null
                              : () => onOuvrir(l),
                        ),
                      if (j.libre case final String libre)
                        _EnRetrait(
                          child: Text(
                            libre,
                            style: palette.inkMuted.applyTo(
                              textes.bodyMedium ?? const TextStyle(),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Vrai quand l'heure passe au-dessus du nom : texte agrandi.
bool _enPile(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.3;

/// La largeur de la colonne des heures : « 19 h 45 à Paris » y tient.
const double largeurHeures = 104;

/// Ce qui se range sous les noms, pas sous les heures.
class _EnRetrait extends StatelessWidget {
  const _EnRetrait({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(
      start: _enPile(context) ? 0 : largeurHeures + AppSpacing.sm,
      bottom: AppSpacing.md,
    ),
    child: child,
  );
}

/// Un cours : l'heure, le portrait, le nom et la seule chose a savoir. Toucher
/// ouvre la classe.
class _Ligne extends StatelessWidget {
  const _Ligne({required this.ligne, required this.onPress});

  final LigneSemaine ligne;
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final Widget heures = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TexteHeureSeance(
          heure: ligne.heure,
          annulee: ligne.barree,
          // Le detail dit deja « Séance annulée » ou « reportée ».
          annoncer: false,
          style: AppTypography.tabulaire(
            palette.inkStrong.applyTo(textes.titleLarge ?? const TextStyle()),
          ),
        ),
        for (final String a in ligne.ailleurs) Text(a, style: discret),
      ],
    );
    final String? personne = ligne.personneId;
    final Widget qui = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ExcludeSemantics(
          child: PhotoEleve(
            prenom: ligne.portrait ?? ligne.titre,
            cleAvatar: null,
            personneId: personne,
            teinte: palette.teintePersonne(
              personne ?? ligne.groupeId ?? ligne.titre,
            ),
            diametre: AppAvatar.petit,
          ),
        ),
        Ecart.hMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteSansCoupure(
                ligne.titre,
                style: palette.inkStrong.applyTo(
                  textes.titleSmall ?? const TextStyle(),
                ),
              ),
              Text(
                ligne.detail,
                style:
                    (ligne.ton == TonLigne.alerte
                            ? palette.inkAlert
                            : palette.inkMuted)
                        .applyTo(textes.bodyMedium ?? const TextStyle()),
              ),
            ],
          ),
        ),
      ],
    );
    final Widget corps = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: _enPile(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[heures, Ecart.vSm, qui],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(width: largeurHeures, child: heures),
                Ecart.hSm,
                Expanded(child: qui),
              ],
            ),
    );
    final VoidCallback? ouvrir = onPress;
    final String? raison = ligne.raison;
    return Column(
      key: ValueKey<String>('semaine-${ligne.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (ouvrir == null)
          MergeSemantics(child: corps)
        else
          Pressable(onPress: ouvrir, lien: true, child: corps),
        if (raison != null)
          _EnRetrait(child: LigneRaisonSeance(raison: raison, repliable: true)),
      ],
    );
  }
}
