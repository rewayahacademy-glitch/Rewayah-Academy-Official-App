// GESTION-CLASSES, CL-E3 : les sections du dossier d'une classe (etude §4.3) :
// eleves (avec les eleves conseilles pour la classe), enseignant, seances,
// demandes, pedagogie, reglages, journal. Chacune dit ce que `dossier_classe`
// rend ; un bouton de geste n'est rendu que si la page l'a permis
// (`peutPlacer`, `peutGerer`...). Les blocs de pedagogie sont ceux de
// l'ancienne fiche, deplaces, pas recopies.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/gestion_eleves/modeles_dossier_classe.dart';
import '../../core/gestion_eleves/port_conseils.dart'
    show BandeConseil, RaisonConseil;
import '../../core/gestion_eleves/port_dossier_classe.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/carte_groupee.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_groupes/cahiers_classe.dart';
import '../admin_groupes/niveau_classe.dart';
import '../admin_groupes/reglage_partage.dart';
import '../admin_inscriptions/libelles_inscriptions.dart' show phraseRaison;
import '../fiche_groupe/sourates_retirables_classe.dart';
import '../priere_serveur/bloc_priere_classe.dart';
import 'geste/gestes_communs.dart' show creneauxEnMots;
import 'geste/gestes_seances.dart' show dateHeureEnMots;
import 'libelles_classes.dart';

/// La date courte d'un instant ISO : « 29/11/2026 ».
String dateCourte(String? iso) {
  final DateTime? d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '';
  return '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Les cartes du dossier : detachees, separees de 16 (K-55).
class PileCartesDossier extends StatelessWidget {
  /// Cree la pile.
  const PileCartesDossier({required this.children, super.key});

  /// Les cartes.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PileCartes(children: children);
}

Widget _titre(BuildContext context, String texte, {String? petit}) {
  final TextTheme textes = Theme.of(context).textTheme;
  return Wrap(
    spacing: AppSpacing.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: <Widget>[
      Text(texte, style: textes.titleSmall),
      if (petit != null)
        Text(
          petit,
          style: AppPalette.of(context).inkMuted.applyTo(textes.bodySmall!),
        ),
    ],
  );
}

Widget _ligneCleValeur(BuildContext context, String cle, String valeur) {
  final TextTheme textes = Theme.of(context).textTheme;
  final AppPalette p = AppPalette.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Wrap(
      spacing: AppSpacing.md,
      children: <Widget>[
        Text(cle, style: p.inkMuted.applyTo(textes.bodyMedium!)),
        Text(valeur, style: textes.bodyMedium),
      ],
    ),
  );
}

/// Les quatre dernieres presences d'un eleve : une icone par seance, jamais la
/// couleur seule.
class _Presences extends StatelessWidget {
  const _Presences({required this.etats});

  final List<String> etats;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final l = t.ge.classes.dossier.presence;
    if (etats.isEmpty) {
      return Text(
        l.aucune,
        style: p.inkMuted.applyTo(Theme.of(context).textTheme.bodySmall!),
      );
    }
    return Semantics(
      label: l.titre,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final String e in etats)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
              child: Tooltip(
                message: e == 'presente'
                    ? l.presente
                    : e == 'absente'
                    ? l.absente
                    : l.decision,
                child: IconTheme(
                  data:
                      (e == 'presente'
                              ? p.inkSuccess
                              : e == 'absente'
                              ? p.inkAlert
                              : p.inkMuted)
                          .asIconTheme(size: 16),
                  child: Icon(
                    e == 'presente'
                        ? AppIcons.succes.actif
                        : e == 'absente'
                        ? AppIcons.fermer.repos
                        : AppIcons.info.repos,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Les eleves de la classe, puis les eleves conseillees pour elle.
class SectionEleves extends StatelessWidget {
  /// Cree la section.
  const SectionEleves({
    required this.dossier,
    required this.peutPlacer,
    required this.onPlacer,
    required this.onRetirer,
    super.key,
  });

  /// Le dossier.
  final DossierClasse dossier;

  /// La personne peut placer des eleves.
  final bool peutPlacer;

  /// Ouvre la page « Placer un eleve » ([eleve] : preselection).
  final void Function(String? eleve) onPlacer;

  /// Ouvre la page « Retirer de la classe ».
  final void Function(String eleve) onRetirer;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier;
    final DossierClasse d = dossier;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    final bool ouverte = !d.classe.fermee;
    return CarteGroupee(
      sections: <Widget>[
        _titre(
          context,
          l.eleves.titre,
          petit: '${d.classe.effectif} / ${d.classe.capacite}',
        ),
        if (d.eleves.isEmpty)
          Text(l.eleves.aucun, style: p.inkMuted.applyTo(textes.bodyMedium!))
        else
          for (final EleveDossierClasse e in d.eleves)
            _LigneEleve(
              eleve: e,
              ouverte: ouverte && d.droits.gerer | d.droits.placer,
              onRetirer: () => onRetirer(e.id),
              peutVoir: d.droits.voirEleves,
              classeId: d.classe.id,
            ),
        if (ouverte && peutPlacer)
          SectionConseilles(classeId: d.classe.id, onPlacer: onPlacer),
      ],
    );
  }
}

class _LigneEleve extends ConsumerWidget {
  const _LigneEleve({
    required this.eleve,
    required this.ouverte,
    required this.onRetirer,
    required this.peutVoir,
    required this.classeId,
  });

  final EleveDossierClasse eleve;
  final bool ouverte;
  final VoidCallback onRetirer;
  final bool peutVoir;
  final String classeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.ge.classes.dossier.eleves;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    final EleveDossierClasse e = eleve;
    final String nom = e.complet.isEmpty
        ? (e.matricule ?? l.masque)
        : e.complet;
    final String age = e.type == 'adulte' ? l.adulte : l.enfant;
    final FamilleEleveClasse? f = e.famille;
    final Widget identite = AvatarNom.enLigne(
      prenom: e.prenom ?? nom,
      nom: nom,
      diametre: AppAvatar.petit,
      role: age,
    );
    final Widget famille = f != null && (f.nom ?? '').isNotEmpty
        ? LienFleche(
            libelle: l.famille(nom: f.nom!, n: '${f.membres}'),
            fleche: false,
            alignerEnDebut: true,
            onPress: () => context.push(RoutesGestionEleves.famillePour(f.id)),
          )
        : const SizedBox.shrink();
    final Widget etape = Text(
      (e.etape ?? '').isEmpty ? l.etapeAPoser : e.etape!,
      style: p.inkMuted.applyTo(textes.bodySmall!),
    );
    final Widget menu = ouverte
        ? MenuActions(
            key: ValueKey<String>('eleve-menu-${e.id}'),
            points: true,
            objet: nom,
            actions: <EntreeAction>[
              if (peutVoir)
                EntreeAction(
                  libelle: l.ouvrirDossierAction,
                  onChoix: () =>
                      context.push(RoutesGestionEleves.elevePour(e.id)),
                ),
              EntreeAction(
                libelle: t.admin.planClasse.dateAction,
                onChoix: () => ouvrirDaterEntreeEtape(
                  context,
                  ref,
                  studentId: e.id,
                  libelleEleve: nom,
                  groupeId: classeId,
                ),
              ),
              EntreeAction(
                libelle: t.ge.classes.geste.retirer.titre,
                destructif: true,
                onChoix: onRetirer,
              ),
            ],
          )
        : const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints b) => b.maxWidth >= 520
            // Au bureau : une ligne, des colonnes qui s'alignent d'une ligne
            // a l'autre (nom, famille, presences, etape, menu).
            ? Row(
                children: <Widget>[
                  Expanded(flex: 4, child: identite),
                  Expanded(flex: 3, child: famille),
                  _Presences(etats: e.presences),
                  Ecart.hLg,
                  Expanded(flex: 2, child: etape),
                  menu,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(child: identite),
                      menu,
                    ],
                  ),
                  Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      famille,
                      _Presences(etats: e.presences),
                      etape,
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

/// « Eleves conseilles pour cette classe » : le moteur inverse, chacun avec
/// sa bande, ses raisons, ses prerequis et « Placer ».
class SectionConseilles extends ConsumerStatefulWidget {
  /// Cree la section.
  const SectionConseilles({
    required this.classeId,
    required this.onPlacer,
    super.key,
  });

  /// La classe.
  final String classeId;

  /// Ouvre la page « Placer » sur cet eleve.
  final void Function(String eleve) onPlacer;

  @override
  ConsumerState<SectionConseilles> createState() => _ConseillesEtat();
}

class _ConseillesEtat extends ConsumerState<SectionConseilles> {
  bool _tous = false;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.conseilles;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    final RequeteConseillesClasse requete = (
      classe: widget.classeId,
      curseur: null,
    );
    final AsyncValue<PageElevesConseilles> lu = ref.watch(
      elevesConseillesClasseProvider(requete),
    );
    Widget corps;
    if (lu.hasError) {
      corps = Wrap(
        spacing: AppSpacing.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(l.erreur, style: p.inkAlert.applyTo(textes.bodyMedium!)),
          LienFleche(
            libelle: t.commun.reessayer,
            fleche: false,
            onPress: () =>
                ref.invalidate(elevesConseillesClasseProvider(requete)),
          ),
        ],
      );
    } else if (!lu.hasValue) {
      corps = const Skeleton.liste(lignes: 2);
    } else {
      final List<EleveConseilleClasse> tous = lu.requireValue.lignes;
      final List<EleveConseilleClasse> bons = <EleveConseilleClasse>[
        for (final EleveConseilleClasse e in tous)
          if (e.bande != BandeConseil.neConvientPas || e.prerequis.isNotEmpty)
            e,
      ];
      final List<EleveConseilleClasse> vus = _tous ? tous : bons;
      final int autres = tous.length - bons.length;
      corps = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (vus.isEmpty)
            Text(l.aucun, style: p.inkMuted.applyTo(textes.bodyMedium!)),
          for (final EleveConseilleClasse e in vus)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _LigneConseillee(
                eleve: e,
                onPlacer: () => widget.onPlacer(e.id),
              ),
            ),
          if (lu.requireValue.tronque)
            Text(l.tronque, style: p.inkMuted.applyTo(textes.bodySmall!)),
          if (autres > 0 || _tous)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: const ValueKey<String>('conseilles-tous'),
                libelle: _tous
                    ? l.moinsDeRaisons
                    : l.voirLesAutres(n: '$autres'),
                fleche: false,
                onPress: () => setState(() => _tous = !_tous),
              ),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l.titre, style: textes.titleSmall),
        Ecart.vSm,
        corps,
      ],
    );
  }
}

class _LigneConseillee extends StatelessWidget {
  const _LigneConseillee({required this.eleve, required this.onPlacer});

  final EleveConseilleClasse eleve;
  final VoidCallback onPlacer;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.conseilles;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    final EleveConseilleClasse e = eleve;
    final List<String> pour = <String>[
      for (final RaisonConseil r in e.raisons)
        if (r.sens == 'plus') phraseRaison(r),
    ];
    final List<String> contre = <String>[
      for (final RaisonConseil r in e.raisons)
        if (r.sens != 'plus') phraseRaison(r),
      for (final String c in e.prerequis)
        phraseRaison(RaisonConseil(code: c, sens: 'bloque')),
    ];
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
          child: AvatarNom.enLigne(
            prenom: e.prenom ?? e.complet,
            nom: e.complet,
            diametre: AppAvatar.petit,
            role: <String>[
              if (e.type == 'adulte')
                t.ge.classes.dossier.eleves.adulte
              else if ((e.tranche ?? '').isNotEmpty)
                e.tranche!,
              l.sansClasse,
            ].join(' · '),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (pour.isNotEmpty)
                Text(
                  '${t.ge.classes.geste.convient} ${pour.join(' · ')}',
                  style: p.inkSuccess.applyTo(textes.bodySmall!),
                ),
              if (contre.isNotEmpty)
                Text(
                  '${t.ge.classes.geste.neConvientPas} ${contre.join(' · ')}',
                  style: p.inkAlert.applyTo(textes.bodySmall!),
                ),
            ],
          ),
        ),
        if (e.placementPossible)
          ActionPrincipale(
            key: ValueKey<String>('conseille-placer-${e.id}'),
            libelle: l.placer,
            niveau: NiveauAction.secondaire,
            pleineLargeur: false,
            compacte: true,
            onPress: onPlacer,
          ),
      ],
    );
  }
}

/// L'enseignant attitre : qui, la charge, la prochaine seance, les
/// remplacements recents, et le geste pour le changer.
class SectionEnseignant extends StatelessWidget {
  /// Cree la section.
  const SectionEnseignant({
    required this.dossier,
    required this.peutChanger,
    required this.onChanger,
    super.key,
  });

  /// Le dossier.
  final DossierClasse dossier;

  /// La personne peut changer l'enseignant.
  final bool peutChanger;

  /// Ouvre la page du geste.
  final VoidCallback onChanger;

  String _evenement(RemplacementDossier r) {
    final l = t.ge.classes.dossier.enseignant;
    final String date = dateCourte(r.le);
    return r.evenement == 'remplacement_pris'
        ? l.remplacementPris(date: date, nom: r.remplacant ?? '')
        : l.absenceDeclaree(date: date);
  }

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.enseignant;
    final EnseignantDossierClasse? e = dossier.enseignant;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _titre(context, l.titre),
          Ecart.vSm,
          if (e == null)
            Text(l.aucun, style: p.inkMuted.applyTo(textes.bodyMedium!))
          else ...<Widget>[
            AvatarNom.enLigne(
              prenom: e.prenom ?? e.complet,
              nom: e.complet,
              diametre: AppAvatar.moyen,
              fin: (e.titre ?? '').isEmpty
                  ? null
                  : Text(
                      e.titre!,
                      style: p.inkMuted.applyTo(textes.bodySmall!),
                    ),
            ),
            Ecart.vSm,
            if (!e.recrute)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: StatusPill(
                  libelle: t.ge.classes.signal.enseignantNonRecrute,
                  ton: TonEtat.alerte,
                ),
              ),
            _ligneCleValeur(
              context,
              l.charge,
              l.chargeValeur(n: '${e.classes}', max: '${e.classesMax}'),
            ),
            if ((e.prochaineSeance ?? '').isNotEmpty)
              _ligneCleValeur(
                context,
                l.prochaine,
                dateHeureEnMots(e.prochaineSeance),
              ),
            _ligneCleValeur(
              context,
              l.remplacements,
              e.remplacements.isEmpty
                  ? l.aucunRemplacement
                  : e.remplacements.map(_evenement).join(' · '),
            ),
            Text(l.regle, style: p.inkMuted.applyTo(textes.bodySmall!)),
          ],
          if (peutChanger) ...<Widget>[
            Ecart.vMd,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                key: const ValueKey<String>('dossier-changer-enseignant'),
                libelle: e == null
                    ? t.ge.classes.geste.enseignant.titrePremier
                    : t.ge.classes.geste.enseignant.titre,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: onChanger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _etatPasse(SeanceDossierClasse s) {
  final l = t.ge.classes.dossier.seances;
  return switch (s.etat) {
    'ended' => l.tenue(n: '${s.presents ?? 0}'),
    'teacher_absent' || 'tech_failure' => l.nonTenue,
    _ => l.annulee,
  };
}

/// Les seances : a reprogrammer, a venir, passees.
class SectionSeances extends StatelessWidget {
  /// Cree la section.
  const SectionSeances({
    required this.dossier,
    required this.peutGerer,
    required this.onDate,
    required this.onRemplacant,
    super.key,
  });

  /// Le dossier.
  final DossierClasse dossier;

  /// La personne peut dater une seance et designer un remplacant.
  final bool peutGerer;

  /// Ouvre la page « Fixer la nouvelle date » (id du report).
  final void Function(String report) onDate;

  /// Ouvre la page « Designer un remplacant » (id de la seance).
  final void Function(String seance) onRemplacant;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.seances;
    final DossierClasse d = dossier;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    Widget ligne(String gauche, Widget droite) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(gauche, style: textes.bodyMedium),
          droite,
        ],
      ),
    );
    return CarteGroupee(
      sections: <Widget>[
        _titre(
          context,
          l.titre,
          petit: d.aReprogrammer.isEmpty
              ? null
              : l.aReprogrammerN(n: '${d.aReprogrammer.length}'),
        ),
        if (d.aReprogrammer.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l.aReprogrammer, style: textes.titleSmall),
              for (final SeanceDossierClasse s in d.aReprogrammer)
                ligne(
                  dateHeureEnMots(s.debut),
                  Wrap(
                    spacing: AppSpacing.md,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        l.attendDepuis(date: dateCourte(s.depuis)),
                        style: p.inkMuted.applyTo(textes.bodySmall!),
                      ),
                      if (peutGerer && d.eleves.isNotEmpty)
                        ActionPrincipale(
                          key: ValueKey<String>('seance-date-${s.id}'),
                          libelle: t.ge.classes.geste.date.titre,
                          niveau: NiveauAction.secondaire,
                          pleineLargeur: false,
                          compacte: true,
                          onPress: () => onDate(s.id),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.aVenir, style: textes.titleSmall),
            if (d.aVenir.isEmpty)
              Text(
                l.aucuneAVenir,
                style: p.inkMuted.applyTo(textes.bodyMedium!),
              ),
            for (final SeanceDossierClasse s in d.aVenir)
              ligne(
                dateHeureEnMots(s.debut),
                Wrap(
                  spacing: AppSpacing.md,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (s.etat == 'canceled' || s.etat == 'canceled_late')
                      const PastilleEtatSeance(etat: EtatPastilleSeance.annulee)
                    else if (s.etat == 'in_progress')
                      const PastilleEtatSeance(
                        etat: EtatPastilleSeance.enDirect,
                      )
                    else
                      StatusPill(
                        libelle: s.etat == 'teacher_absent'
                            ? l.absencePrevenue
                            : s.remplace
                            ? l.remplacee
                            : s.fermee
                            ? l.fermee
                            : l.prevue,
                        ton: s.etat == 'teacher_absent'
                            ? TonEtat.avertissement
                            : s.remplace
                            ? TonEtat.accent
                            : TonEtat.neutre,
                      ),
                    if (peutGerer &&
                        !s.remplace &&
                        (s.etat == 'planned' ||
                            s.etat == 'preflight' ||
                            s.etat == 'teacher_absent'))
                      LienFleche(
                        key: ValueKey<String>('seance-remplacant-${s.id}'),
                        libelle: t.ge.classes.geste.remplacant.titre,
                        fleche: false,
                        onPress: () => onRemplacant(s.id),
                      ),
                  ],
                ),
              ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.passees, style: textes.titleSmall),
            if (d.passees.isEmpty)
              Text(
                l.aucunePassee,
                style: p.inkMuted.applyTo(textes.bodyMedium!),
              ),
            for (final SeanceDossierClasse s in d.passees)
              ligne(
                dateHeureEnMots(s.debut),
                s.etat == 'canceled' || s.etat == 'canceled_late'
                    ? const PastilleEtatSeance(etat: EtatPastilleSeance.annulee)
                    : StatusPill(
                        libelle: s.remplace ? l.remplacee : _etatPasse(s),
                        ton: s.etat == 'ended'
                            ? TonEtat.succes
                            : s.remplace
                            ? TonEtat.accent
                            : TonEtat.alerte,
                      ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Les choix des familles et les horaires contestes.
class SectionDemandes extends StatelessWidget {
  /// Cree la section.
  const SectionDemandes({required this.dossier, super.key});

  /// Le dossier.
  final DossierClasse dossier;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.demandes;
    final DossierClasse d = dossier;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _titre(context, l.titre),
          Ecart.vSm,
          if (d.choixFamilles.isEmpty && d.horaireNeConvientPas == 0)
            Text(l.aucune, style: p.inkMuted.applyTo(textes.bodyMedium!)),
          if (d.choixFamilles.isNotEmpty)
            _ligneCleValeur(
              context,
              l.choix,
              d.choixFamilles.where((String s) => s.isNotEmpty).join(', '),
            ),
          if (d.horaireNeConvientPas > 0)
            _ligneCleValeur(context, l.horaire, '${d.horaireNeConvientPas}'),
        ],
      ),
    );
  }
}

/// La pedagogie : les blocs de l'ancienne fiche, deplaces.
class SectionPedagogie extends ConsumerWidget {
  /// Cree la section.
  const SectionPedagogie({required this.dossier, super.key});

  /// Le dossier.
  final DossierClasse dossier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DossierClasse d = dossier;
    final String id = d.classe.id;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _titre(context, t.ge.classes.dossier.pedagogie.titre),
          Ecart.vSm,
          LigneEtapeClasse(groupeId: id),
          if (!d.classe.fermee) ...<Widget>[
            Ecart.vXs,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: const ValueKey<String>('dossier-donner-etape'),
                libelle: (d.reglages.etape ?? '').isEmpty
                    ? t.admin.planClasse.donnerEtape
                    : t.admin.planClasse.changerEtape,
                fleche: false,
                onPress: () => ouvrirDonnerEtapeClasse(
                  context,
                  ref,
                  groupeId: id,
                  nomClasse: nomDeClasse(d.classe),
                ),
              ),
            ),
          ],
          Ecart.vMd,
          GroupePartageClasse(classeId: id, nomClasse: nomDeClasse(d.classe)),
          Ecart.vMd,
          LienCahiersClasse(classeId: id),
          Ecart.vLg,
          BlocPriereClasse(classeId: id),
          Ecart.vLg,
          SouratesRetirablesClasse(
            groupeId: id,
            noms: <String, String>{
              for (final EleveDossierClasse e in d.eleves)
                if (e.complet.isNotEmpty) e.id: e.complet,
            },
          ),
        ],
      ),
    );
  }
}

/// Les reglages, puis « Fermer la classe », destructif et a part.
class SectionReglages extends StatelessWidget {
  /// Cree la section.
  const SectionReglages({
    required this.dossier,
    required this.peutGerer,
    required this.onRegler,
    required this.onCreneaux,
    required this.onFermer,
    super.key,
  });

  /// Le dossier.
  final DossierClasse dossier;

  /// La personne peut gerer la classe.
  final bool peutGerer;

  /// Ouvre « Regler la classe ».
  final VoidCallback onRegler;

  /// Ouvre « Modifier les creneaux ».
  final VoidCallback onCreneaux;

  /// Ouvre « Fermer la classe ».
  final VoidCallback onFermer;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.reglages;
    final DossierClasse d = dossier;
    final LigneClasse c = d.classe;
    final ReglagesClasse r = d.reglages;
    final String genre = c.mixte || r.mixte
        ? t.ge.classes.geste.regler.mixte
        : switch (r.genre ?? c.genre) {
            'hommes' =>
              c.type == 'enfant'
                  ? t.ge.classes.public.garcons
                  : t.ge.classes.public.hommes,
            'femmes' =>
              c.type == 'enfant'
                  ? t.ge.classes.public.filles
                  : t.ge.classes.public.femmes,
            _ => l.genreAPoser,
          };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _titre(context, l.titre),
          Ecart.vSm,
          _ligneCleValeur(context, l.nom, r.nom ?? c.libelle),
          _ligneCleValeur(context, l.capacite, '${r.capacite}'),
          _ligneCleValeur(context, l.creneaux, creneauxEnMots(c)),
          _ligneCleValeur(context, l.genre, genre),
          _ligneCleValeur(context, l.langue, c.langue?.nom ?? l.langueAPoser),
          if (peutGerer) ...<Widget>[
            Ecart.vMd,
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                ActionPrincipale(
                  key: const ValueKey<String>('dossier-regler'),
                  libelle: t.ge.classes.geste.regler.titre,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  onPress: onRegler,
                ),
                ActionPrincipale(
                  key: const ValueKey<String>('dossier-creneaux'),
                  libelle: t.ge.classes.geste.creneaux.titre,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  onPress: onCreneaux,
                ),
              ],
            ),
            Ecart.vLg,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                key: const ValueKey<String>('dossier-fermer'),
                libelle: t.ge.classes.geste.fermer.titre,
                niveau: NiveauAction.destructive,
                doux: true,
                pleineLargeur: false,
                onPress: onFermer,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _nomGeste(String code) {
  final l = t.ge.classes.dossier.journal.gestes;
  return switch (code) {
    'creer_classe' => l.creerClasse,
    'changer_enseignant_classe' => l.changerEnseignant,
    'regler_classe' => l.reglerClasse,
    'modifier_creneaux_classe' => l.modifierCreneaux,
    'fermer_classe' => l.fermerClasse,
    'fixer_date_seance' => l.fixerDate,
    'designer_remplacant' => l.designerRemplacant,
    'placer_eleve' => l.placerEleve,
    'retirer_de_classe' => l.retirerEleve,
    _ => l.autre,
  };
}

String _nomMouvement(String code) {
  final l = t.ge.classes.dossier.journal.mouvements;
  return switch (code) {
    'placement' || 'placer' => l.placement,
    'retrait' || 'retirer' => l.retrait,
    'transfert' || 'transferer' => l.transfert,
    'fusion' || 'fusionner' => l.fusion,
    _ => l.autre,
  };
}

/// Le journal : un seul fil date (geste, auteur, motif).
class SectionJournal extends StatelessWidget {
  /// Cree la section.
  const SectionJournal({required this.dossier, super.key});

  /// Le dossier.
  final DossierClasse dossier;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.journal;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    final List<LigneJournalClasse> lignes = dossier.journal;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _titre(context, l.titre, petit: l.sousTitre),
          Ecart.vSm,
          if (lignes.isEmpty)
            Text(l.aucun, style: p.inkMuted.applyTo(textes.bodyMedium!)),
          for (final LigneJournalClasse x in lignes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    <String>[
                      dateCourte(x.le),
                      x.nombre == null
                          ? _nomGeste(x.nature)
                          : _nomMouvement(x.nature),
                      if (x.issue == 'refuse') l.refuse,
                    ].join(' · '),
                    style: textes.bodyMedium,
                  ),
                  Text(
                    <String>[
                      if ((x.par ?? '').isNotEmpty) x.par!,
                      if ((x.motif ?? '').isNotEmpty) x.motif!,
                    ].join(' · '),
                    style: p.inkMuted.applyTo(textes.bodySmall!),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
