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
import '../../core/documents/service_papier.dart';
import '../../core/domain/enums.dart';
import '../../core/enseignant/absence_remplacement.dart'
    show etatsAbsenceProvider;
import '../../core/enseignant/eleves_a_savoir.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/port_absences_periode.dart';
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
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_famille/seances_reportees_famille.dart';
import '../exporter/dessin_semaine.dart';
import '../exporter/exporter.dart';
import '../fiches_personnes/imprimer_fiches.dart' show pageFiche;
import '../fiches_personnes/lecture_fiches.dart';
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

/// Vrai pour une seance annulee ou qui n'a pas ete tenue.
bool _change(StatutSeance? s) =>
    (s?.estAnnulee ?? false) || s == StatutSeance.enseignantAbsent;

/// Relit l'heure de la personne et celle de l'autre.
void _relireLesHeures(WidgetRef ref) => ref
  ..invalidate(monHorlogeProvider)
  ..invalidate(interlocuteursClasseProvider);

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
    final AsyncValue<List<SeanceReportee>?> mesReports = ref.watch(
      mesSeancesReporteesProvider,
    );
    final Set<String> reportees = <String>{
      for (final SeanceReportee r
          in mesReports.value ?? const <SeanceReportee>[])
        r.seanceId,
    };
    final DateTime maintenant = lire();
    final List<SeanceEnseignant> seances =
        <SeanceEnseignant>[
          for (final SeanceEnseignant s
              in lues.value ?? const <SeanceEnseignant>[])
            if (surLaPage(
              s.debut,
              maintenant,
              change: _change(s.statut) || reportees.contains(s.id),
            ))
              s,
        ]..sort(
          (SeanceEnseignant a, SeanceEnseignant b) =>
              a.debut.compareTo(b.debut),
        );
    final Map<String, AsyncValue<InterlocuteursClasse?>> interlocuteurs =
        _interlocuteurs(ref, seances.map((SeanceEnseignant s) => s.groupeId));
    final String? moi = ref.watch(profilCourantProvider);
    final AsyncValue<List<Creneau>> disponibilites = moi == null
        ? const AsyncValue<List<Creneau>>.data(<Creneau>[])
        : ref.watch(disponibilitesProvider(moi));
    final AsyncValue<MesAbsencesPeriode?> periodes = ref.watch(
      mesAbsencesPeriodeProvider,
    );
    final AsyncValue<MonHorloge?> horloge = ref.watch(monHorlogeProvider);
    final FuseauVu? fuseau = horloge.value?.moi;
    final List<Seance> eleves = parEleve.value ?? const <Seance>[];
    final Set<String> nommees = <String>{
      for (final Seance s in eleves)
        if (s.elevePrenom.trim().isNotEmpty) s.id,
    };
    // Ou l'on reprend ne se sait que pour la prochaine seance d'une classe ;
    // une seance dont la vue ne nomme personne est un remplacement, et « a
    // savoir » est seul a dire qui s'y trouve et qui a prevenu.
    final Map<String, AsyncValue<ElevesASavoir?>> aSavoir =
        <String, AsyncValue<ElevesASavoir?>>{
          for (final String id in _aLire(
            seances,
            maintenant,
            sansNom: (String id) => parEleve.hasValue && !nommees.contains(id),
          ))
            id: ref.watch(elevesASavoirProvider(id)),
        };
    final List<AsyncValue<Object?>> autres = <AsyncValue<Object?>>[
      parEleve,
      disponibilites,
      periodes,
      mesReports,
      horloge,
      ...interlocuteurs.values,
      ...aSavoir.values,
    ];
    final declarees = ref.watch(etatsAbsenceProvider);
    return _Lecture(
      valeur: lues,
      pour: PourQui.enseignant,
      autres: autres,
      onReessayer: () {
        ref
          ..invalidate(seancesEnseignantProvider)
          ..invalidate(coursParEleveProvider)
          ..invalidate(mesSeancesReporteesProvider)
          ..invalidate(mesAbsencesPeriodeProvider)
          ..invalidate(disponibilitesProvider)
          ..invalidate(elevesASavoirProvider);
        _relireLesHeures(ref);
      },
      lire: lire,
      bascules: <DateTime>[
        for (final SeanceEnseignant s in seances) ...<DateTime>[s.debut, s.fin],
      ],
      construire: (DateTime a) {
        final List<LigneSemaine> lignes = lignesEnseignant(
          seances,
          maintenant: a,
          eleves: eleves,
          aSavoir: _valeurs(aSavoir),
          interlocuteurs: _valeurs(interlocuteurs),
          reportees: reportees,
          declarees: declarees,
        );
        return composerSemaine(
          titre: titre,
          lignes: lignes,
          maintenant: a,
          libres: fuseau == null
              ? const <Intervalle>[]
              : heuresLibres(
                  creneaux: disponibilites.value ?? const <Creneau>[],
                  fuseau: fuseau,
                  occupes: <Intervalle>[
                    for (final LigneSemaine l in lignes)
                      if (l.occupe) (debut: l.debut, fin: l.fin),
                    for (final AbsencePeriode p
                        in periodes.value?.absences ?? const <AbsencePeriode>[])
                      if (p.etat != EtatAbsencePeriode.annulee)
                        (
                          debut: _minuit(p.depart),
                          // Le jour du retour, il enseigne.
                          fin: _minuit(p.retour),
                        ),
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

  static DateTime _minuit(DateTime jour) =>
      instantChezMoi(jour.year, jour.month, jour.day).toUtc();

  /// La prochaine seance de chaque classe (et celle qui se tient), et toutes
  /// celles dont la vue ne nomme aucun eleve ([sansNom]).
  static Iterable<String> _aLire(
    List<SeanceEnseignant> seances,
    DateTime maintenant, {
    required bool Function(String id) sansNom,
  }) {
    final Set<String> classes = <String>{};
    return <String>[
      for (final SeanceEnseignant s in seances)
        if (!s.aCreer &&
            (s.statut?.seRejoint ?? true) &&
            maintenant.isBefore(s.fin) &&
            (classes.add(s.groupeId ?? s.id) || sansNom(s.id)))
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
    final AsyncValue<List<ReportFamille>?> mesReports = ref.watch(
      seancesReporteesFamilleProvider,
    );
    final List<ReportFamille> reports =
        mesReports.value ?? const <ReportFamille>[];
    final DateTime maintenant = lire();
    final List<Seance> seances = <Seance>[
      for (final Seance s in lues.value ?? const <Seance>[])
        if (surLaPage(
          s.debut,
          maintenant,
          change: _change(s.statut) || reportDe(s, reports) != null,
        ))
          s,
    ];
    final Map<String, AsyncValue<InterlocuteursClasse?>> interlocuteurs =
        _interlocuteurs(ref, seances.map((Seance s) => s.groupeId));
    final GoRouter routeur = GoRouter.of(context);
    return _Lecture(
      valeur: lues,
      autresPapiers: _papiersEnseignants(
        ref,
        seances,
        interlocuteurs: _valeurs(interlocuteurs),
        pourSoi: pourSoi,
        lire: lire,
      ),
      pour: pourSoi ? PourQui.soi : PourQui.famille,
      // L'echec des reports se dit deja dans leur bloc, en tete.
      attendre: <AsyncValue<Object?>>[mesReports],
      autres: <AsyncValue<Object?>>[
        ref.watch(monHorlogeProvider),
        ...interlocuteurs.values,
      ],
      onReessayer: () {
        ref
          ..invalidate(pourSoi ? seancesProvider : coursParEleveProvider)
          ..invalidate(seancesReporteesFamilleProvider);
        _relireLesHeures(ref);
      },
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

/// « Votre enseignant » : un papier par eleve et par enseignant attitre (un
/// remplacant n'en a pas). Les seances sont celles que le serveur donne au
/// foyer ; la page de l'enseignant, celle de « Nos enseignants ».
List<PapierPret> _papiersEnseignants(
  WidgetRef ref,
  List<Seance> seances, {
  required Map<String, InterlocuteursClasse> interlocuteurs,
  required bool pourSoi,
  required DateTime Function() lire,
}) {
  final Map<String, List<Seance>> paires = <String, List<Seance>>{};
  for (final Seance s in seances) {
    if (s.remplacee ||
        s.enseignantId.isEmpty ||
        s.enseignantPrenom.trim().isEmpty ||
        (s.statut?.estAnnulee ?? false)) {
      continue;
    }
    paires
        .putIfAbsent('${s.eleveId}-${s.enseignantId}', () => <Seance>[])
        .add(s);
  }
  return <PapierPret>[
    for (final MapEntry<String, List<Seance>> p in paires.entries)
      PapierPret(
        cle: 'votre-enseignant-${p.key}',
        nom: (Traductions l) => pourSoi || paires.length == 1
            ? l.exporter.papier.votreEnseignant
            : l.exporter.papier.pourEleve(
                papier: l.exporter.papier.votreEnseignant,
                prenom: p.value.first.elevePrenom,
              ),
        service: ServicePapier.planification,
        preparer: () async {
          final DateTime m = lire();
          final Seance s = p.value.first;
          final EnseignantInterlocuteur? e =
              interlocuteurs[s.groupeId]?.enseignant;
          final FicheLue f = await lireVotreEnseignantFamille(
            ref,
            prenomEleve: s.elevePrenom,
            enseignantId: s.enseignantId,
            prenomEnseignant: s.enseignantPrenom.trim(),
            seances: p.value,
            zoneEnseignant:
                e != null &&
                    !e.remplacant &&
                    e.prenom?.trim() == s.enseignantPrenom.trim()
                ? e.fuseau
                : null,
            maintenant: m,
          );
          if (fuseauChezMoi(m) == null) {
            throw PapierImpossible(() => t.exporter.villeInconnue);
          }
          return <Widget Function()>[
            () => pageFiche(f(), date: m, signataire: null),
          ];
        },
      ),
  ];
}

/// Les etats de la page, les memes pour tous : chargement, echec (et hors
/// ligne), vide, contenu. Tout ce que la liste dit arrive avec elle : rien ne
/// pousse la page apres coup. L'echec d'une lecture secondaire n'emporte que ce
/// qu'elle disait, et se dit en une phrase.
class _Lecture extends StatelessWidget {
  const _Lecture({
    required this.valeur,
    required this.pour,
    required this.autres,
    required this.onReessayer,
    required this.lire,
    required this.bascules,
    required this.construire,
    required this.vide,
    required this.onOuvrir,
    this.attendre = const <AsyncValue<Object?>>[],
    this.autresPapiers = const <PapierPret>[],
    this.tete,
    this.pied,
  });

  final AsyncValue<List<Object>> valeur;

  /// Qui lit : le service et le titre du papier en decoulent.
  final PourQui pour;

  /// Les lectures secondaires.
  final List<AsyncValue<Object?>> autres;

  /// Attendues aussi, sans que leur echec se dise ici.
  final List<AsyncValue<Object?>> attendre;
  final VoidCallback onReessayer;
  final DateTime Function() lire;
  final List<DateTime> bascules;
  final Semaine Function(DateTime maintenant) construire;
  final String vide;
  final void Function(LigneSemaine ligne) onOuvrir;
  final Widget? tete;
  final Widget? pied;

  /// Les autres papiers de la page, apres l'emploi du temps.
  final List<PapierPret> autresPapiers;

  /// L'emploi du temps de cette page, sur papier.
  PapierPret _papier(
    Semaine Function(DateTime) composer,
    DateTime Function() lire,
  ) {
    final ServicePapier service = pour == PourQui.enseignant
        ? ServicePapier.enseignants
        : ServicePapier.planification;
    return PapierPret(
      cle: 'emploi-du-temps',
      nom: (Traductions l) => l.exporter.papier.emploi,
      service: service,
      preparer: () async => pagesSemaine(
        () => composer(lire()),
        titre: () =>
            pour == PourQui.famille ? t.semaine.titre : t.semaine.mienne,
        service: service,
        date: lire(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget? enTete = tete;
    final Widget? dessous = pied;
    final bool enRoute = <AsyncValue<Object?>>[
      ...autres,
      ...attendre,
    ].any(_enRoute);
    bool echouee(AsyncValue<Object?> v) => v.hasError && !v.hasValue;
    final bool manque = autres.any(echouee);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Avec la liste, jamais avant elle.
        if (!enRoute && !_enRoute(valeur)) ?enTete,
        if (manque && valeur.hasValue && !enRoute) ...<Widget>[
          _EchecPartiel(
            phrase: t.semaine.partielle,
            enCours: autres.any(
              (AsyncValue<Object?> v) => v.isLoading && echouee(v),
            ),
            onReessayer: onReessayer,
          ),
          Ecart.vLg,
        ],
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
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // « Exporter » la semaine que l'ecran montre.
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: BoutonExporter.papiers(
                            papiers: <PapierPret>[
                              _papier(construire, lire),
                              ...autresPapiers,
                            ],
                          ),
                        ),
                        Ecart.vMd,
                        _Contenu(semaine: s, onOuvrir: onOuvrir),
                      ],
                    );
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

/// Ce qui n'a pas pu etre lu, en une phrase, et le geste qui le relit.
class _EchecPartiel extends StatelessWidget {
  const _EchecPartiel({
    required this.phrase,
    required this.enCours,
    required this.onReessayer,
  });

  final String phrase;
  final bool enCours;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) => Wrap(
    key: const ValueKey<String>('semaine-echec-partiel'),
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: AppSpacing.md,
    children: <Widget>[
      Text(
        phrase,
        style: AppPalette.of(context).inkMuted.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
      LienFleche(
        libelle: t.commun.reessayer,
        fleche: false,
        alignerEnDebut: true,
        enCours: enCours,
        onPress: onReessayer,
      ),
    ],
  );
}

/// Telephone : cette semaine, la suivante, puis ce qui change plus tard. Des
/// 840 : cote a cote.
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
    final Widget apres = semaine.plusTard.isEmpty
        ? suite
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              suite,
              Ecart.vXl,
              _Partie(
                titre: t.semaine.plusTard,
                jours: semaine.plusTard,
                rien: '',
                onOuvrir: onOuvrir,
              ),
            ],
          );
    return AppGabarit.classe(MediaQuery.sizeOf(context).width).index >=
            ClasseLargeur.etendue.index
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: ceci),
              const SizedBox(width: AppSpacing.xl),
              Expanded(child: apres),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[ceci, Ecart.vXl, apres],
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
                        _UnCours(ligne: l, onOuvrir: onOuvrir),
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
class _UnCours extends StatelessWidget {
  const _UnCours({required this.ligne, required this.onOuvrir});

  final LigneSemaine ligne;
  final void Function(LigneSemaine ligne) onOuvrir;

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
    final Widget qui = AvatarNom.enLigne(
      prenom: ligne.titre,
      role: ligne.detail,
      diametre: AppAvatar.petit,
      cercleEnHaut: true,
      texteEtire: true,
      styleNom: palette.inkStrong.applyTo(
        textes.titleSmall ?? const TextStyle(),
      ),
      styleRole:
          (ligne.ton == TonLigne.alerte ? palette.inkAlert : palette.inkMuted)
              .applyTo(textes.bodyMedium ?? const TextStyle()),
      avatar: PhotoEleve(
        prenom: ligne.portrait ?? ligne.titre,
        cleAvatar: null,
        personneId: personne,
        teinte: palette.teintePersonne(
          personne ?? ligne.groupeId ?? ligne.titre,
        ),
        diametre: AppAvatar.petit,
      ),
    );
    final Widget ligneDuCours = Padding(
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
    final String? raison = ligne.raison;
    return Column(
      key: ValueKey<String>('semaine-${ligne.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (ligne.groupeId == null)
          MergeSemantics(child: ligneDuCours)
        else
          Pressable(
            onPress: () => onOuvrir(ligne),
            lien: true,
            child: ligneDuCours,
          ),
        if (raison != null)
          _EnRetrait(child: LigneRaisonSeance(raison: raison, repliable: true)),
      ],
    );
  }
}
