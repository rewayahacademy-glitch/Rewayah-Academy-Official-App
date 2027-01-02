/// « Toutes les classes » : qui enseigne, quels eleves, quels jours, quand est
/// le prochain cours et combien de places. L'etat d'un cours qui se tient vient
/// de `cours_en_ce_moment`, comme « En ce moment ».
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cours_direct/cours_direct.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/dates_appareil.dart' show jourDuCours;
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart' show villeDuFuseauLibelle;
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_groupes/groupes_page.dart' show entreesGestesClasse;
import '../cours_direct/textes_cours.dart';
import '../cours_direct/visages_cours.dart';
import '../semaine/modele_semaine.dart' show dansLaVille, heureEnPhrase;
import 'classes_page.dart' show ClassesPage;
import 'libelles_classes.dart';
import 'ligne_vers_classe.dart';
import 'vues_classes.dart';

/// Les jours d'une classe a la meme heure : « Lundi et mercredi, 18 h » et,
/// dessous, « Paris. 20 h a La Mecque ».
typedef HeuresDeClasse = ({String jours, String lieu});

/// Les jours et heures d'une classe, chez la personne qui lit, puis a La Mecque.
List<HeuresDeClasse> heuresDeClasse(
  LigneClasse c,
  Map<String, FuseauVu?> fuseaux,
) {
  String phrase(String hhmm) {
    final List<String> p = hhmm.split(':');
    return heureEnPhrase(
      DateTime.utc(2000, 1, 1, int.parse(p.first), int.parse(p.last)),
    );
  }

  final Map<(String, String), List<int>> groupes =
      <(String, String), List<int>>{};
  for (final CreneauLigneClasse k in c.creneaux) {
    final int jour = k.jour.clamp(1, 7);
    final CreneauChezMoi? lu = creneauLu(fuseaux, (
      jour: jour,
      heure: k.heure,
      fuseau: c.fuseau,
    ), minute: k.minute);
    final String? ici = fuseauChezMoi(maintenantDesCreneaux().toUtc());
    final String lieu = lu == null || ici == null
        ? nomFuseauClasse(c.fuseau)
        : lu.mecque == null
        ? villeDuFuseauLibelle(ici)
        : t.coursDirect.moment.liste.ailleurs(
            ville: villeDuFuseauLibelle(ici),
            heure: phrase(lu.mecque!),
            aVille: dansLaVille('Asia/Riyadh'),
          );
    groupes
        .putIfAbsent((
          lu == null
              ? heureEnPhrase(DateTime.utc(2000, 1, 1, k.heure, k.minute))
              : phrase(lu.heure),
          lieu,
        ), () => <int>[])
        .add(lu?.jour ?? jour);
  }
  return <HeuresDeClasse>[
    for (final MapEntry<(String, String), List<int>> g in groupes.entries)
      (jours: '${_jours(g.value)}$_virgule${g.key.$1}', lieu: g.key.$2),
  ];
}

String get _virgule =>
    LocaleSettings.currentLocale == AppLocale.ar ? '، ' : ', ';

String _jours(List<int> jours) {
  final List<int> tries = jours.toSet().toList()..sort();
  final bool fr = LocaleSettings.currentLocale == AppLocale.fr;
  final List<String> noms = <String>[
    for (final (int i, int j) in tries.indexed)
      i == 0 || !fr
          ? t.commun.dates.jours[j - 1]
          : t.commun.dates.jours[j - 1].toLowerCase(),
  ];
  if (noms.length == 1) return noms.single;
  return t.coursDirect.moment.liste.dernier(
    debut: noms.take(noms.length - 1).join(_virgule),
    fin: noms.last,
  );
}

/// Le prochain cours en mots : « En ce moment », « Dans 44 minutes »,
/// « Aujourd'hui », « Vendredi 8 janvier ».
String prochainCoursEnMots(LigneClasse c, {CoursDirect? direct}) {
  final l = t.coursDirect.moment.liste;
  if (c.fermee) return '';
  if (direct != null && direct.commence && direct.termineTotLe == null) {
    return l.enCeMoment;
  }
  final ProchainCoursClasse? p = c.prochainCours;
  if (p == null) return l.aucunCours;
  final DateTime maintenant = maintenantDesCreneaux().toUtc();
  final int minutes = p.debut.difference(maintenant).inMinutes;
  if (!p.debut.isAfter(maintenant)) return l.enCeMoment;
  if (minutes < 60) return l.dans(n: minutes < 1 ? 1 : minutes);
  final DateTime ici = chezMoi(p.debut);
  final DateTime ce = chezMoi(maintenant);
  return ici.year == ce.year && ici.month == ce.month && ici.day == ce.day
      ? l.aujourdhui
      : _enTete(jourDuCours(ici));
}

/// Une majuscule en tete : la date est seule dans sa case.
String _enTete(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// L'etat d'une classe en une pastille : le cours qui se tient d'abord, puis ce
/// qui reste a regler, puis sa phase. [autres] : ce qui reste a regler en plus.
({String libelle, TonEtat ton, int autres}) etatDeClasse(
  LigneClasse c, {
  CoursDirect? direct,
}) {
  final List<SignalDit> signaux = signauxDeClasse(c);
  if (direct != null && (direct.commence || direct.aBesoinDeVous)) {
    final ({String libelle, TonEtat ton}) p = pastilleCourteDuCours(direct);
    return (libelle: p.libelle, ton: p.ton, autres: signaux.length);
  }
  if (c.fermee || c.phase == PhaseClasse.sansEnseignant) {
    return (
      libelle: libellePhaseClasse(c.phase),
      ton: tonPhaseClasse(c.phase),
      autres: signaux.length,
    );
  }
  if (direct != null) {
    return (
      libelle: t.coursDirect.moment.liste.bientot,
      ton: TonEtat.neutre,
      autres: signaux.length,
    );
  }
  if (signaux.isNotEmpty) {
    return (
      libelle: signaux.first.libelle,
      ton: signaux.first.ton,
      autres: signaux.length - 1,
    );
  }
  return c.phase == PhaseClasse.active
      ? (
          libelle: t.coursDirect.moment.liste.toutVaBien,
          ton: TonEtat.neutre,
          autres: 0,
        )
      : (
          libelle: libellePhaseClasse(c.phase),
          ton: tonPhaseClasse(c.phase),
          autres: 0,
        );
}

class _Etat extends StatelessWidget {
  const _Etat({required this.classe, required this.direct});

  final LigneClasse classe;
  final CoursDirect? direct;

  @override
  Widget build(BuildContext context) {
    final e = etatDeClasse(classe, direct: direct);
    return Wrap(
      spacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        StatusPill(libelle: e.libelle, ton: e.ton),
        if (e.autres > 0)
          Text(
            '+${e.autres}',
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.labelMedium,
          ),
      ],
    );
  }
}

/// Deux lignes : le fait, puis le detail a l'encre douce.
class _Deux extends StatelessWidget {
  const _Deux(this.haut, this.bas);

  final String haut;
  final String bas;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(haut, style: textes.labelLarge),
        if (bas.isNotEmpty)
          Text(
            bas,
            style: AppPalette.of(context).inkMuted.applyTo(textes.bodySmall!),
          ),
      ],
    );
  }
}

/// Les eleves d'une classe : un visage et un prenom chacun, six au plus. Pendant
/// le cours, un eleve qui n'est pas dans la salle est en pointille.
class _Eleves extends StatelessWidget {
  const _Eleves({required this.classe, required this.direct});

  final LigneClasse classe;
  final CoursDirect? direct;

  static const double _cote = 20;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle doux = AppPalette.of(context).inkMuted
        .applyTo(textes.bodySmall!);
    if (classe.effectif == 0) {
      return Text(t.coursDirect.moment.liste.aucunEleve, style: doux);
    }
    final Map<String, EtatEleveDuCours> etats = <String, EtatEleveDuCours>{
      if (direct case final CoursDirect d when d.commence)
        for (final EleveDuCours e in d.eleves) e.id: e.etat,
    };
    final int reste = classe.effectif - classe.eleves.length;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final EleveLigneClasse e in classe.eleves)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: <Widget>[
              VisageDuCours(
                id: e.id,
                nom: e.prenom,
                cote: _cote,
                present:
                    etats.isEmpty || etats[e.id] == EtatEleveDuCours.present,
              ),
              Flexible(
                child: Text(
                  e.prenom,
                  style:
                      etats.isEmpty || etats[e.id] == EtatEleveDuCours.present
                      ? textes.bodySmall
                      : doux,
                ),
              ),
            ],
          ),
        if (reste > 0) PlusDeVisages(nombre: reste, cote: _cote),
      ],
    );
  }
}

/// La liste en tableau (cartes sur telephone).
class TableClasses extends ConsumerWidget {
  /// Cree le tableau.
  const TableClasses({
    required this.lignes,
    required this.tete,
    required this.pied,
    required this.cleTable,
    required this.onOuvrir,
    super.key,
  });

  /// Les classes de la page.
  final List<LigneClasse> lignes;

  /// Ce qui defile avec elles.
  final Widget tete;

  /// La pagination.
  final Widget pied;

  /// La cle du tableau.
  final String cleTable;

  /// Ouvre une classe.
  final void Function(LigneClasse c) onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool bureau = DataCollection.enTableau(context);
    final Map<String, FuseauVu?> fuseaux = fuseauxDesLignes(ref, lignes);
    final l = t.coursDirect.moment.liste;
    final CapacitesDirection capacites =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    // Les cours lus manquent (hors ligne, lecture en echec) : la liste garde
    // tout le reste.
    final Map<String, CoursDirect> directs = <String, CoursDirect>{
      for (final CoursDirect c
          in ref.watch(coursDirectProvider(null)).value ??
              const <CoursDirect>[])
        c.classeId: c,
    };
    String heures(LigneClasse c) => c.fermee
        ? (c.motifFin ?? '')
        : heuresDeClasse(
            c,
            fuseaux,
          ).map((HeuresDeClasse h) => '${h.jours} (${h.lieu})').join('\n');
    return DataCollection<LigneClasse>(
      key: ValueKey<String>(cleTable),
      prendTeteDePage: true,
      tete: tete,
      densiteTelephone: true,
      lignesCartes: true,
      lignes: lignes,
      cle: (LigneClasse c) => ClassesPage.cleLigne(c.id),
      onSelectionner: onOuvrir,
      // Au telephone, la place du bouton flottant sous le pied.
      piedDePage: AppGabarit.de(context) == Gabarit.mobile
          ? const SizedBox(height: AppTouchTarget.standard + AppSpacing.lg)
          : null,
      piedCollant: pied,
      actionsLigne: (BuildContext contexte, LigneClasse c) => c.fermee
          ? const SizedBox.shrink()
          : MenuActions(
              points: true,
              objet: nomDeClasse(c),
              actions: <EntreeAction>[
                EntreeAction(
                  libelle: t.ge.classes.menuOuvrir,
                  onChoix: () => onOuvrir(c),
                ),
                ...entreesGestesClasse(
                  contexte,
                  ref,
                  classeListeDeLigne(c, capacites),
                ),
              ],
            ),
      colonnes: <ColonneDonnees<LigneClasse>>[
        ColonneDonnees<LigneClasse>(
          titre: t.ge.classes.col.classe,
          role: RoleColonne.identifiante,
          flex: 170,
          largeurMin: 150,
          partTablette: 12,
          texte: nomDeClasse,
          rendu: bureau
              ? (BuildContext contexte, LigneClasse c) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.xs / 2,
                  children: <Widget>[
                    Text(
                      nomDeClasse(c),
                      style: Theme.of(contexte).textTheme.titleSmall,
                    ),
                    _Etat(classe: c, direct: directs[c.id]),
                  ],
                )
              : null,
        ),
        ColonneDonnees<LigneClasse>(
          titre: l.avec,
          flex: 150,
          largeurMin: 116,
          partTablette: 6,
          texte: (LigneClasse c) =>
              c.fermee ? '' : (nomEnseignantClasse(c) ?? l.aTrouver),
          rendu: !bureau
              ? null
              : (BuildContext _, LigneClasse c) {
                  if (c.fermee) return const SizedBox.shrink();
                  final String? nom = nomEnseignantClasse(c);
                  // Le prenom, puis le nom et la langue : deux lignes, aucun nom
                  // coupe.
                  final String? prenom = c.enseignant?.prenom;
                  final bool deux = prenom != null && prenom.isNotEmpty;
                  return Row(
                    spacing: AppSpacing.sm,
                    children: <Widget>[
                      VisageDuCours(
                        id: c.enseignant?.id ?? c.id,
                        nom: nom ?? '?',
                        cote: 28,
                        carre: true,
                        present: nom != null,
                      ),
                      Expanded(
                        child: _Deux(
                          deux ? prenom : nom ?? l.aTrouver,
                          <String>[
                            if (deux) ?c.enseignant?.nom,
                            c.langue?.nom ?? t.ge.classes.langueAPoser,
                          ].where((String s) => s.isNotEmpty).join(' · '),
                        ),
                      ),
                    ],
                  );
                },
        ),
        ColonneDonnees<LigneClasse>(
          titre: l.eleves,
          flex: 250,
          largeurMin: 150,
          partTablette: 8,
          texte: (LigneClasse c) => c.fermee
              ? ''
              : c.effectif == 0
              ? l.aucunEleve
              : <String>[
                  for (final EleveLigneClasse e in c.eleves) e.prenom,
                  if (c.effectif > c.eleves.length)
                    '+${c.effectif - c.eleves.length}',
                ].join(', '),
          rendu: !bureau
              ? null
              : (BuildContext _, LigneClasse c) => c.fermee
                    ? const SizedBox.shrink()
                    : _Eleves(classe: c, direct: directs[c.id]),
        ),
        ColonneDonnees<LigneClasse>(
          titre: l.joursHeures,
          flex: 190,
          largeurMin: 150,
          texte: heures,
          rendu: !bureau
              ? null
              : (BuildContext _, LigneClasse c) => c.fermee
                    ? Text(c.motifFin ?? '')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (final HeuresDeClasse h in heuresDeClasse(
                            c,
                            fuseaux,
                          ))
                            _Deux(h.jours, h.lieu),
                        ],
                      ),
        ),
        ColonneDonnees<LigneClasse>(
          titre: l.prochain,
          flex: 110,
          largeurMin: 88,
          texte: (LigneClasse c) =>
              prochainCoursEnMots(c, direct: directs[c.id]),
        ),
        ColonneDonnees<LigneClasse>(
          titre: l.places,
          flex: 84,
          largeurMin: 70,
          texte: (LigneClasse c) => c.fermee
              ? ''
              : '${l.placesSur(n: '${c.effectif}', cap: '${c.capacite}')} · '
                    '${libellePublicClasse(c)}',
          rendu: !bureau
              ? null
              : (BuildContext _, LigneClasse c) => c.fermee
                    ? const SizedBox.shrink()
                    : _Deux(
                        l.placesSur(n: '${c.effectif}', cap: '${c.capacite}'),
                        libellePublicClasse(c),
                      ),
        ),
        if (!bureau)
          ColonneDonnees<LigneClasse>(
            titre: l.etat,
            role: RoleColonne.aPart,
            partTablette: 7,
            texte: (LigneClasse c) =>
                etatDeClasse(c, direct: directs[c.id]).libelle,
            rendu: (BuildContext _, LigneClasse c) =>
                _Etat(classe: c, direct: directs[c.id]),
          ),
      ],
    );
  }
}
