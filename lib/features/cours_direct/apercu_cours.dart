/// L'apercu d'un cours : un panneau sur le cote a l'ordinateur, une feuille du
/// bas au telephone. Il suit le cours en direct pendant qu'il est ouvert, et
/// s'ouvre de la page Classes comme de la liste des enseignants.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/gestion_eleves/dossier_classe.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/mon_horloge.dart' show fuseauChezMoi;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_classes/vues_classes.dart'
    show fuseauxDesLignes, horaireDeClasse;
import '../semaine/modele_semaine.dart' show dansLaVille;
import '../tc_observation_ui/routes_tc_g.dart';
import 'gestes_cours.dart';
import 'gestes_probleme.dart';
import 'textes_cours.dart';
import 'visages_cours.dart';

/// Ouvre l'apercu de [cours].
Future<void> ouvrirApercuCours(BuildContext context, CoursDirect cours) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: cours.classe,
      panneauLateral: true,
      gardeSaisie: false,
      libelleFermer: t.commun.fermer,
      constructeur: (BuildContext _) => ApercuCours(cours: cours),
    );

/// Le corps de l'apercu.
class ApercuCours extends ConsumerStatefulWidget {
  /// Cree l'apercu, avec ce que la page savait deja.
  const ApercuCours({required this.cours, super.key});

  /// Le cours a l'ouverture.
  final CoursDirect cours;

  /// La cle de l'apercu.
  static const Key cle = ValueKey<String>('apercu-cours');

  /// « Tout voir ».
  static const Key cleToutVoir = ValueKey<String>('apercu-tout-voir');

  @override
  ConsumerState<ApercuCours> createState() => _EtatApercu();
}

class _EtatApercu extends ConsumerState<ApercuCours> {
  late CoursDirect _dernier = widget.cours;
  bool _retour = false;
  String? _message;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CoursDirect?> lu = ref.watch(
      coursDeLaSalleProvider(widget.cours.seanceId),
    );
    final CoursDirect? neuf = lu.value;
    if (neuf != null) _dernier = neuf;
    final bool fini = lu.hasValue && neuf == null;
    final CoursDirect c = _dernier;
    final a = t.coursDirect.moment.apercu;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final String? fuseau = fuseauChezMoi(c.debut);
    final ({String libelle, TonEtat ton}) p = pastilleDuCours(c);
    Widget titre(String s) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
      child: Semantics(header: true, child: Text(s, style: textes.titleMedium)),
    );
    return Column(
      key: ApercuCours.cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (fini)
          TexteSansCoupure(a.fini2, style: textes.bodyLarge)
        else ...<Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: StatusPill(libelle: p.libelle, ton: p.ton),
          ),
          Ecart.vSm,
          TexteSansCoupure(
            <String>[
              a.horaire(
                debut: heureDuCours(c.debut),
                fin: heureDuCours(c.fin),
                aVille: fuseau == null
                    ? t.tuteur.accueil.heureAppareil
                    : dansLaVille(fuseau),
              ),
              if (c.commence)
                c.minutesRestantes == 0
                    ? a.fini
                    : a.reste(n: c.minutesRestantes),
            ].join(' '),
            style: doux,
          ),
          Ecart.vSm,
          TexteSansCoupure(veriteDuCours(c), style: textes.bodyLarge),
          Ecart.vMd,
          GestesDuCours(cours: c, nomme: true),
          if (_message case final String m) ...<Widget>[
            Ecart.vSm,
            TexteSansCoupure(m, style: textes.bodyMedium),
          ],
          if (c.peutRendre)
            LienFleche(
              key: const ValueKey<String>('apercu-rendre'),
              libelle: t.coursDirect.rendre(nom: c.titulaire.nom),
              fleche: false,
              alignerEnDebut: true,
              enCours: _retour,
              onPress: () => unawaited(_rendre(c)),
            ),
          if (c.regarderPermis)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: const ValueKey<String>('apercu-regarder'),
                libelle: t.coursDirect.regarder,
                fleche: false,
                alignerEnDebut: true,
                onPress: () => unawaited(
                  GoRouter.of(context)
                      .push<void>(RoutesTcG.versObservation(c.seanceId)),
                ),
              ),
            ),
          titre(a.salle),
          _Personne(
            id: c.tenuPar.id,
            nom: c.role == RoleDuCours.direction ? a.direction : c.tenuPar.nom,
            detail: switch ((c.role, c.tenuGenre)) {
              (RoleDuCours.direction, _) => a.enseigne,
              (_, GenrePersonne.homme) => a.enseignant,
              (_, GenrePersonne.femme) => a.enseignante,
              (_, GenrePersonne.inconnu) => a.enseigne,
            },
            carre: true,
            present: c.present,
            etat: _etatTenue(c),
          ),
          for (final EleveDuCours e in c.eleves)
            _Personne(
              id: e.id,
              nom: e.nom,
              detail: <String>[
                if (e.age case final int n) a.ans(n: n),
                if (e.fuseau case final String f) dansLaVille(f),
              ].join(', '),
              present: e.etat == EtatEleveDuCours.present,
              etat: _etatEleve(e),
            ),
          if (c.faits case final List<FaitDuCours> f
              when f.isNotEmpty) ...<Widget>[
            titre(a.passe),
            for (final FaitDuCours x in f.take(8))
              _Ligne(
                debut: heureDuCours(x.quand),
                fin: switch (x.nature) {
                  NatureFait.entree => a.entre(nom: x.nom),
                  NatureFait.sortie => a.quitte(nom: x.nom),
                  NatureFait.nomme => a.nomme(nom: x.nom),
                  NatureFait.recherche => t.coursDirect.recherche,
                },
              ),
          ],
        ],
        _LaClasse(classeId: c.classeId, titre: titre),
      ],
    );
  }

  Future<void> _rendre(CoursDirect c) async {
    setState(() {
      _retour = true;
      _message = null;
    });
    final String? refus = await rendreLeCours(context, ref, c);
    if (!mounted) return;
    setState(() {
      _retour = false;
      _message = refus;
    });
  }

  ({String libelle, TonEtat ton}) _etatTenue(CoursDirect c) {
    final a = t.coursDirect.moment.apercu;
    if (c.present) {
      return (
        libelle: a.la(heure: heureDuCours(c.depuis ?? c.debut)),
        ton: TonEtat.succes,
      );
    }
    return switch (c.tenuSortiLe) {
      final DateTime s => (
        libelle: _sorti(c.tenuGenre, s),
        ton: TonEtat.alerte,
      ),
      null => (
        libelle: a.pasLa,
        ton: c.commence ? TonEtat.alerte : TonEtat.neutre,
      ),
    };
  }

  ({String libelle, TonEtat ton}) _etatEleve(EleveDuCours e) {
    final a = t.coursDirect.moment.apercu;
    return switch (e.etat) {
      EtatEleveDuCours.present => (
        libelle: e.depuis == null
            ? t.coursDirect.moment.pastille.tenu
            : a.la(heure: heureDuCours(e.depuis!)),
        ton: TonEtat.succes,
      ),
      _ when e.prevenu => (
        libelle: switch (e.genre) {
          GenrePersonne.homme => a.absent,
          GenrePersonne.femme => a.absente,
          GenrePersonne.inconnu => a.absence,
        },
        ton: TonEtat.neutre,
      ),
      EtatEleveDuCours.bloque => (
        libelle: a.bloque,
        ton: TonEtat.avertissement,
      ),
      EtatEleveDuCours.sorti when e.depuis != null => (
        libelle: _sorti(e.genre, e.depuis!),
        ton: TonEtat.avertissement,
      ),
      _ => (libelle: a.pasLa, ton: TonEtat.neutre),
    };
  }

  static String _sorti(GenrePersonne g, DateTime quand) {
    final a = t.coursDirect.moment.apercu;
    final String h = heureDuCours(quand);
    return switch (g) {
      GenrePersonne.homme => a.sorti(heure: h),
      GenrePersonne.femme => a.sortie(heure: h),
      GenrePersonne.inconnu => a.parti(heure: h),
    };
  }
}

/// Une personne du cours : son visage, son nom, ou elle en est.
class _Personne extends StatelessWidget {
  const _Personne({
    required this.id,
    required this.nom,
    required this.detail,
    required this.present,
    required this.etat,
    this.carre = false,
  });

  final String id;
  final String nom;
  final String detail;
  final bool present;
  final bool carre;
  final ({String libelle, TonEtat ton}) etat;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        spacing: AppSpacing.md,
        children: <Widget>[
          VisageDuCours(
            id: id,
            nom: nom,
            cote: 36,
            carre: carre,
            present: present,
          ),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TexteSansCoupure(nom, style: textes.labelLarge),
                    if (detail.isNotEmpty)
                      TexteSansCoupure(
                        detail,
                        style: AppPalette.of(context).inkMuted
                            .applyTo(textes.bodySmall ?? const TextStyle()),
                      ),
                  ],
                ),
                StatusPill(libelle: etat.libelle, ton: etat.ton),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Un mot doux a gauche, sa valeur a droite.
class _Ligne extends StatelessWidget {
  const _Ligne({required this.debut, required this.fin});

  final String debut;
  final String fin;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.lg,
        children: <Widget>[
          Text(
            debut,
            style: AppPalette.of(context).inkMuted
                .applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
          Expanded(
            child: TexteSansCoupure(
              fin,
              textAlign: TextAlign.end,
              style: textes.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

/// Les jours, le niveau et les places de la classe ; « Tout voir » ouvre sa
/// fiche. Une lecture en echec ne montre que le lien.
class _LaClasse extends ConsumerWidget {
  const _LaClasse({required this.classeId, required this.titre});

  final String classeId;
  final Widget Function(String) titre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = t.coursDirect.moment.apercu;
    final LigneClasse? c = ref
        .watch(dossierClasseProvider(classeId))
        .value
        ?.classe;
    final String? niveau = c?.etape ?? c?.niveau;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (c != null) ...<Widget>[
          titre(a.classe),
          _Ligne(
            debut: a.jours,
            fin: horaireDeClasse(c, fuseauxDesLignes(ref, <LigneClasse>[c])),
          ),
          if (niveau != null && niveau.isNotEmpty)
            _Ligne(debut: a.niveau, fin: niveau),
          _Ligne(
            debut: a.places,
            fin: a.placesValeur(n: c.effectif, cap: '${c.capacite}'),
          ),
        ],
        Ecart.vMd,
        LienFleche(
          key: ApercuCours.cleToutVoir,
          libelle: a.toutVoir,
          alignerEnDebut: true,
          onPress: () => unawaited(
            GoRouter.of(context)
                .push<void>(Routes.adminOperationsGroupePour(classeId)),
          ),
        ),
      ],
    );
  }
}
