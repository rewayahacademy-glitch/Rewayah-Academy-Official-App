// CL-E3 : ce que le dossier d'une classe ajoute a sa fiche (`dossier_classe`,
// contrat CL-S2) et les gestes du dossier (contrat CL-S3) : regler la classe
// (`regler_classe`), la fermer (`fermer_classe`), fixer la nouvelle date d'une
// seance reportee (`fixer_date_seance`).
//
// Le serveur decide de tout ; l'ecran montre ce qu'il rend, ouvre les gestes
// que la capacite permet, et dit un refus en une phrase par code (`ge.codes`).
// Chaque geste part avec une cle d'envoi tiree a l'ouverture : un envoi sans
// reponse se renvoie avec la meme cle (rien n'est fait deux fois) ; apres un
// refus, une cle neuve part avec le nouveau choix.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/enseignants_classe.dart';
import '../../core/admin/port_classes_admin.dart';
import '../../core/admin/service_groupes.dart';
import '../../core/capacites/port_cours_individuel.dart';
import '../../core/capacites/port_partage_pedagogique.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/dossier_classe.dart';
import '../../core/gestion_eleves/lecture_classes.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours;
import '../../core/offres/service_offres.dart' show languesCoursProvider;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/champ_heure.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/selecteur_motif.dart' show SelecteurEntier;
import '../../core/widgets/skeleton.dart';
import '../admin_regroupements/feuille_classe_regroupement.dart'
    show nouvelleCleEnvoi;
import 'affecter_enseignant_classe.dart' show phraseEchecGeste;
import 'niveau_classe.dart' show FeuilleGesteDirection;
import 'reglage_partage.dart' show partageClasseProvider;

/// Relit tout ce qu'un geste du dossier change : le dossier, la liste, les
/// eleves de la classe, la charge des enseignants.
void relireDossierClasse(WidgetRef ref, String classeId) {
  relireListesClasses(ref);
  ref
    ..invalidate(dossierClasseProvider(classeId))
    ..invalidate(groupesProvider)
    ..invalidate(pageClassesAdminProvider)
    ..invalidate(membresGroupeProvider(classeId))
    ..invalidate(enseignantsDuPortProvider);
}

/// Une seance, a l'heure de l'appareil : « Lundi 21 septembre, 18:00 ».
String dateSeance(DateTime debut) => t.admin.groupes.dossier.dateSeance(
  jour: dateDeLAppareil(debut),
  heure: heureDeLAppareil(debut),
);

/// Les sections que le dossier ajoute a la fiche : les seances a
/// reprogrammer (et « Fixer la date »), les prochaines seances, le journal
/// de la classe. Lecture seule hors du geste de la date.
class SectionsDossierClasse extends ConsumerWidget {
  /// Cree les sections de la classe [classeId].
  const SectionsDossierClasse({required this.classeId, super.key});

  /// L'identifiant de la classe.
  final String classeId;

  /// La cle des sections.
  static const Key cle = ValueKey<String>('classe-dossier-sections');

  /// La cle de « Fixer la date » d'un report.
  static Key cleFixer(String report) =>
      ValueKey<String>('classe-dossier-fixer-$report');

  /// Combien de seances a venir et de gestes du journal sont montres.
  static const int nombreMontre = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DossierClasse?> dossier = ref.watch(
      dossierClasseProvider(classeId),
    );
    final bool seancesGerer =
        ref
            .watch(capacitesDirectionProvider)
            .value
            ?.a(CapaciteDirection.seancesGerer) ??
        false;
    final d = t.admin.groupes.dossier;
    return KeyedSubtree(
      key: cle,
      child: switch (dossier) {
        AsyncValue<DossierClasse?>(hasValue: true, :final DossierClasse? value)
            when value != null =>
          _Corps(dossier: value, seancesGerer: seancesGerer),
        AsyncValue<DossierClasse?>(hasValue: true) => const SizedBox.shrink(),
        AsyncValue<DossierClasse?>(hasError: true) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(d.erreur, style: Theme.of(context).textTheme.bodyMedium),
            Ecart.vMd,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                libelle: t.commun.reessayer,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: () => ref.invalidate(dossierClasseProvider(classeId)),
              ),
            ),
          ],
        ),
        _ => const Skeleton.liste(lignes: 3),
      },
    );
  }
}

class _Corps extends ConsumerWidget {
  const _Corps({required this.dossier, required this.seancesGerer});

  final DossierClasse dossier;
  final bool seancesGerer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final d = t.admin.groupes.dossier;
    final List<SeanceDossier> aVenir = dossier.aVenir
        .take(SectionsDossierClasse.nombreMontre)
        .toList();
    // Le partage a son propre registre : son dernier changement est aussi un
    // geste de la direction sur cette classe.
    final PartageClasse? partage = ref
        .watch(partageClasseProvider(dossier.classe.id))
        .value;
    final List<GesteJournalClasse> journal =
        (<GesteJournalClasse>[
              ...dossier.journal,
              if (partage?.modifiePar case final String par)
                GesteJournalClasse(
                  id: 'partage',
                  geste: 'partage_modifie',
                  issue: 'fait',
                  le: partage?.modifieLe,
                  par: par,
                ),
            ]..sort(
              (GesteJournalClasse a, GesteJournalClasse b) =>
                  switch ((a.le, b.le)) {
                    (final DateTime x, final DateTime y) => y.compareTo(x),
                    (null, null) => 0,
                    (null, _) => 1,
                    (_, null) => -1,
                  },
            ))
            .take(SectionsDossierClasse.nombreMontre)
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (dossier.aReprogrammer.isNotEmpty) ...<Widget>[
          Text(d.aReprogrammer, style: textes.titleMedium),
          Ecart.vSm,
          Text(d.aReprogrammerDetail, style: textes.bodySmall),
          Ecart.vMd,
          for (final SeanceAReprogrammer r in dossier.aReprogrammer)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      r.debut == null
                          ? d.seanceSansDate
                          : d.seancePrevue(date: dateSeance(r.debut!)),
                      style: textes.bodyMedium,
                    ),
                  ),
                  if (seancesGerer && !dossier.fermee) ...<Widget>[
                    Ecart.hMd,
                    ActionPrincipale(
                      key: SectionsDossierClasse.cleFixer(r.id),
                      libelle: d.fixer.action,
                      niveau: NiveauAction.secondaire,
                      pleineLargeur: false,
                      onPress: () => ouvrirFixerDate(
                        context,
                        ref,
                        classeId: dossier.classe.id,
                        report: r,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Ecart.vXl,
        ],
        Text(d.prochaines, style: textes.titleMedium),
        Ecart.vMd,
        if (aVenir.isEmpty)
          Text(d.aucuneProchaine, style: textes.bodyMedium)
        else
          for (final SeanceDossier s in aVenir)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                <String>[
                  if (s.debut != null) dateSeance(s.debut!),
                  if (s.remplace) d.remplacee,
                  if (s.fermee) d.jourFerme,
                ].join(' · '),
                style: textes.bodyMedium,
              ),
            ),
        Ecart.vXl,
        Text(d.journal, style: textes.titleMedium),
        Ecart.vMd,
        if (journal.isEmpty)
          Text(d.journalVide, style: textes.bodyMedium)
        else
          for (final GesteJournalClasse g in journal)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    <String>[
                      libelleGesteJournal(g.geste),
                      if (g.issue == 'refuse') d.refuse,
                      ?g.par,
                      if (g.le != null) dateSeance(g.le!),
                    ].join(' · '),
                    style: textes.bodyMedium,
                  ),
                  if (g.motif case final String motif
                      when motif.trim().isNotEmpty)
                    Text(motif, style: textes.bodySmall),
                ],
              ),
            ),
      ],
    );
  }
}

/// Le nom d'un geste du journal, jamais le nom technique.
String libelleGesteJournal(String geste) {
  final j = t.admin.groupes.dossier.gestes;
  return switch (geste) {
    'creer_classe' => j.creer,
    'changer_enseignant_classe' => j.changerEnseignant,
    'regler_classe' => j.regler,
    'modifier_creneaux_classe' => j.creneaux,
    'fermer_classe' => j.fermer,
    'fixer_date_seance' => j.fixerDate,
    'designer_remplacant' => j.remplacant,
    'placer_eleve' || 'placer_plusieurs' => j.placer,
    'retirer_de_classe' => j.retirer,
    'partage_modifie' => j.partage,
    _ => j.autre,
  };
}

// ---------------------------------------------------------------------------
// Regler la classe : nom, capacite, langue de cours (`regler_classe`).
// ---------------------------------------------------------------------------

/// Ouvre « Regler la classe ». Le genre reste dans « Creneaux et genre ».
void ouvrirReglerClasse(
  BuildContext context,
  WidgetRef ref, {
  required String classeId,
  required String nom,
  required int capacite,
  String? langue,
}) {
  unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.groupes.dossier.regler.titre,
      constructeur: (BuildContext _) => FeuilleReglerClasse(
        classeId: classeId,
        nom: nom,
        capacite: capacite,
        langue: langue,
        onRegle: () {
          if (context.mounted) relireDossierClasse(ref, classeId);
        },
      ),
    ),
  );
}

/// La feuille « Regler la classe ».
class FeuilleReglerClasse extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleReglerClasse({
    required this.classeId,
    required this.nom,
    required this.capacite,
    required this.onRegle,
    this.langue,
    super.key,
  });

  /// La classe.
  final String classeId;

  /// Le nom actuel.
  final String nom;

  /// La capacite actuelle.
  final int capacite;

  /// Le code de la langue actuelle.
  final String? langue;

  /// Appele apres le reglage, avant la fermeture.
  final VoidCallback onRegle;

  /// La cle du champ du nom.
  static const Key cleNom = ValueKey<String>('classe-regler-nom');

  @override
  ConsumerState<FeuilleReglerClasse> createState() =>
      _FeuilleReglerClasseEtat();
}

class _FeuilleReglerClasseEtat extends ConsumerState<FeuilleReglerClasse> {
  late final TextEditingController _nom = TextEditingController(
    text: widget.nom,
  );
  late int? _capacite = widget.capacite >= 1 && widget.capacite <= 6
      ? widget.capacite
      : null;
  late String? _langue = widget.langue;
  String _cle = nouvelleCleEnvoi();

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  ChangementsClasse get _changements {
    final String nom = _nom.text.trim();
    return ChangementsClasse(
      nom: nom.isNotEmpty && nom != widget.nom ? nom : null,
      capacite: _capacite != null && _capacite != widget.capacite
          ? _capacite
          : null,
      langue: _langue != null && _langue != widget.langue ? _langue : null,
    );
  }

  String? _manque() {
    final r = t.admin.groupes.dossier.regler;
    if (_nom.text.trim().isEmpty) return r.manqueNom;
    if (_changements.vide) return r.rienAChanger;
    return null;
  }

  Future<void> _envoyer(String motif) async {
    try {
      await ref
          .read(portDossierClasseProvider)
          .reglerClasse(widget.classeId, _changements, motif: motif, cle: _cle);
    } on GesteRefuse {
      _cle = nouvelleCleEnvoi();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = t.admin.groupes.dossier.regler;
    final AsyncValue<List<LangueCours>> langues = ref.watch(
      languesCoursProvider,
    );
    // Une seule place, que le serveur garde.
    final bool unSeulEleve =
        widget.capacite == 1 &&
        ref.watch(coursIndividuelProvider(widget.classeId)).value != null;
    return FeuilleGesteDirection(
      intro: r.intro(nom: widget.nom),
      champs: <Widget>[
        ChampEtiquete(
          key: FeuilleReglerClasse.cleNom,
          libelle: r.champNom,
          controller: _nom,
          obligatoire: true,
          aide: t.admin.groupes.nomClasse.aide,
          onChanged: (String _) => setState(() {}),
        ),
        if (!unSeulEleve) ...<Widget>[
          Ecart.vLg,
          Text(r.champCapacite, style: Theme.of(context).textTheme.bodySmall),
          Ecart.vSm,
          SelecteurEntier(
            proposees: const <int>[1, 2, 3, 4, 5, 6],
            min: 1,
            max: 6,
            libelleChamp: r.champCapacite,
            affichage: (int n) => t.admin.groupes.formulaire.seuilValeur(n: n),
            valeurInitiale: _capacite,
            onChange: (int? v) => setState(() => _capacite = v),
          ),
        ],
        if (langues.value case final List<LangueCours> liste
            when liste.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(r.champLangue, style: Theme.of(context).textTheme.bodySmall),
          Ecart.vSm,
          ChoiceCardGroup(
            key: const ValueKey<String>('classe-regler-langue'),
            autoriserSaisieLibre: false,
            compacte: true,
            valeurInitiale: _langue == null
                ? null
                : ReponseChoix(valeurs: <String>{_langue!}),
            options: <OptionChoix>[
              for (final LangueCours l in liste)
                OptionChoix(valeur: l.code, libelle: l.nom),
            ],
            onChange: (ReponseChoix c) => setState(
              () => _langue = c.valeurs.isEmpty ? null : c.valeurs.first,
            ),
          ),
        ],
      ],
      manque: _manque,
      motifs: MotifsProposes.reglagesClasses(),
      libelleEnvoyer: r.envoyer,
      onEnvoyer: _envoyer,
      messageErreur: (Object e) =>
          phraseEchecGeste(e, nonConfirme: t.admin.groupes.dossier.nonConfirme),
      onSucces: widget.onRegle,
    );
  }
}

// ---------------------------------------------------------------------------
// Fermer la classe (`fermer_classe`) : la classe change d'etat, rien n'est
// supprime. Aucune ecriture d'argent (decisions D3 et D4 non prises).
// ---------------------------------------------------------------------------

/// Ouvre « Fermer la classe ». [apres] : appele apres la fermeture, la
/// feuille fermee (la fiche revient a la liste).
void ouvrirFermerClasse(
  BuildContext context,
  WidgetRef ref, {
  required String classeId,
  required String nom,
  VoidCallback? apres,
}) {
  unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.groupes.dossier.fermer.titre(nom: nom),
      constructeur: (BuildContext _) => FeuilleFermerClasse(
        classeId: classeId,
        onFermee: () {
          if (!context.mounted) return;
          relireDossierClasse(ref, classeId);
          if (apres != null) {
            WidgetsBinding.instance
              ..addPostFrameCallback((_) => apres())
              ..ensureVisualUpdate();
          }
        },
      ),
    ),
  );
}

/// La feuille « Fermer la classe » : la raison, le motif, le geste.
class FeuilleFermerClasse extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleFermerClasse({
    required this.classeId,
    required this.onFermee,
    super.key,
  });

  /// La classe.
  final String classeId;

  /// Appele apres la fermeture.
  final VoidCallback onFermee;

  @override
  ConsumerState<FeuilleFermerClasse> createState() =>
      _FeuilleFermerClasseEtat();
}

class _FeuilleFermerClasseEtat extends ConsumerState<FeuilleFermerClasse> {
  NatureFermeture? _nature;
  String _cle = nouvelleCleEnvoi();

  Future<void> _envoyer(String motif) async {
    try {
      await ref
          .read(portDossierClasseProvider)
          .fermerClasse(widget.classeId, _nature!, motif: motif, cle: _cle);
    } on GesteRefuse {
      _cle = nouvelleCleEnvoi();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = t.admin.groupes.dossier.fermer;
    return FeuilleGesteDirection(
      intro: f.intro,
      destructif: true,
      champs: <Widget>[
        Text(f.champNature, style: Theme.of(context).textTheme.bodySmall),
        Ecart.vSm,
        ChoiceCardGroup(
          key: const ValueKey<String>('classe-fermer-nature'),
          autoriserSaisieLibre: false,
          compacte: true,
          options: <OptionChoix>[
            for (final NatureFermeture n in NatureFermeture.values)
              OptionChoix(
                cle: ValueKey<String>('classe-fermer-${n.name}'),
                valeur: n.valeurSql,
                libelle: libelleNatureFermeture(n),
              ),
          ],
          onChange: (ReponseChoix c) => setState(
            () => _nature = NatureFermeture.values
                .where((NatureFermeture n) => c.valeurs.contains(n.valeurSql))
                .firstOrNull,
          ),
        ),
      ],
      manque: () => _nature == null ? f.manqueNature : null,
      motifs: MotifsProposes.clotureClasse(),
      libelleEnvoyer: f.envoyer,
      onEnvoyer: _envoyer,
      messageErreur: (Object e) =>
          phraseEchecGeste(e, nonConfirme: t.admin.groupes.dossier.nonConfirme),
      onSucces: widget.onFermee,
    );
  }
}

/// Le nom d'une raison de fermeture.
String libelleNatureFermeture(NatureFermeture n) {
  final f = t.admin.groupes.dossier.fermer;
  return switch (n) {
    NatureFermeture.fin => f.natureFin,
    NatureFermeture.fauteEleves => f.natureFauteEleves,
    NatureFermeture.fusionnee => f.natureFusionnee,
    NatureFermeture.scindee => f.natureScindee,
    NatureFermeture.erreur => f.natureErreur,
  };
}

// ---------------------------------------------------------------------------
// Fixer la nouvelle date d'une seance reportee (`fixer_date_seance`).
// ---------------------------------------------------------------------------

/// Ouvre « Fixer la date » pour le report [report].
void ouvrirFixerDate(
  BuildContext context,
  WidgetRef ref, {
  required String classeId,
  required SeanceAReprogrammer report,
}) {
  unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.groupes.dossier.fixer.titre,
      constructeur: (BuildContext _) => FeuilleFixerDate(
        report: report,
        onFixee: () {
          if (context.mounted) relireDossierClasse(ref, classeId);
        },
      ),
    ),
  );
}

/// La feuille « Fixer la date » : le jour, l'heure (de l'appareil), le motif.
class FeuilleFixerDate extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleFixerDate({
    required this.report,
    required this.onFixee,
    super.key,
  });

  /// Le report a redater.
  final SeanceAReprogrammer report;

  /// Appele apres le geste.
  final VoidCallback onFixee;

  @override
  ConsumerState<FeuilleFixerDate> createState() => _FeuilleFixerDateEtat();
}

class _FeuilleFixerDateEtat extends ConsumerState<FeuilleFixerDate> {
  DateTime? _jour;
  late int? _minutes = widget.report.debut == null
      ? null
      : widget.report.debut!.hour * 60 +
            (widget.report.debut!.minute ~/ 15) * 15;
  String _cle = nouvelleCleEnvoi();

  DateTime? get _debut {
    final DateTime? j = _jour;
    final int? m = _minutes;
    if (j == null || m == null) return null;
    return DateTime(j.year, j.month, j.day, m ~/ 60, m % 60);
  }

  String? _manque() {
    final f = t.admin.groupes.dossier.fixer;
    if (_jour == null) return f.manqueJour;
    if (_minutes == null) return f.manqueHeure;
    final DateTime debut = _debut!;
    if (!debut.isAfter(ref.read(horlogeFormulairesProvider)())) {
      return f.manqueAVenir;
    }
    return null;
  }

  Future<void> _envoyer(String motif) async {
    try {
      await ref
          .read(portDossierClasseProvider)
          .fixerDateSeance(
            widget.report.id,
            _debut!,
            cle: _cle,
            motif: motif.isEmpty ? null : motif,
          );
    } on GesteRefuse {
      _cle = nouvelleCleEnvoi();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = t.admin.groupes.dossier.fixer;
    final DateTime? debut = widget.report.debut;
    return FeuilleGesteDirection(
      intro: debut == null ? f.introSansDate : f.intro(date: dateSeance(debut)),
      motifObligatoire: false,
      champs: <Widget>[
        ChampDate(
          key: const ValueKey<String>('classe-fixer-jour'),
          libelle: f.champJour,
          valeur: _jour,
          aujourdhui: ref.watch(horlogeFormulairesProvider)(),
          onChoix: (DateTime j) => setState(() => _jour = j),
        ),
        Ecart.vLg,
        ChampHeure.minutes(
          key: const ValueKey<String>('classe-fixer-heure'),
          libelle: f.champHeure,
          minutes: _minutes,
          libelleMinutes: (int m) =>
              '${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}',
          onChangeMinutes: (int? m) => setState(() => _minutes = m),
        ),
      ],
      manque: _manque,
      motifs: const <String>[],
      libelleEnvoyer: f.envoyer,
      onEnvoyer: _envoyer,
      messageErreur: (Object e) =>
          phraseEchecGeste(e, nonConfirme: t.admin.groupes.dossier.nonConfirme),
      onSucces: widget.onFixee,
    );
  }
}
