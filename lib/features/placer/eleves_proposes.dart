/// « Un nouvel eleve pour vous » : ce que l'enseignant lit sur son accueil, et
/// sa reponse. Une carte par eleve, et sa journee avec lui.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/placer/port_placer.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/local_feedback.dart';
import 'composants_placer.dart';
import 'feuille_refus_eleve.dart';
import 'phrases_placer.dart';

/// Un eleve que l'enseignant vient d'accepter.
typedef _Accepte = ({
  String id,
  PersonnePlacer eleve,
  String? classe,
  DateTime? premier,
});

/// Les eleves proposes, en tete d'« Aujourd'hui ». Rien quand il n'y en a pas,
/// ni tant que la lecture n'a pas repondu : la direction, elle, voit qu'elle
/// attend une reponse.
class ElevesProposes extends ConsumerStatefulWidget {
  const ElevesProposes({super.key});

  @override
  ConsumerState<ElevesProposes> createState() => _EtatElevesProposes();
}

class _EtatElevesProposes extends ConsumerState<ElevesProposes> {
  final List<_Accepte> _acceptes = <_Accepte>[];
  String? _enCours;
  RetourAvis? _retour;

  Future<bool> _repondre(
    EleveRecu e, {
    required bool accepte,
    String? raison,
    String? mot,
  }) async {
    if (_enCours != null) return false;
    setState(() {
      _enCours = e.id;
      _retour = null;
    });
    try {
      final ReponseGeste r = await ref
          .read(portPlacerProvider)
          .repondre(e.id, accepte: accepte, raison: raison, mot: mot);
      if (!mounted) return true;
      final Object? premier = r.donnees['premier'];
      setState(() {
        if (accepte) {
          _acceptes.add((
            id: e.id,
            eleve: e.eleve,
            classe: r.donnees['classe'] as String?,
            premier: premier is String ? DateTime.tryParse(premier) : null,
          ));
        }
        _retour = (
          message: accepte
              ? t.placer.moi.accepte(prenom: e.eleve.prenom)
              : t.placer.moi.merci,
          nature: NatureAvis.reussite,
        );
      });
      ref.invalidate(mesElevesProposesProvider);
      return true;
    } on Object catch (x) {
      if (mounted) {
        setState(
          () => _retour = (
            message: x is GesteRefuse && x.code == 'heures_changees'
                ? t.placer.moi.heuresChangees
                : echecPlacer(x),
            nature: NatureAvis.echec,
          ),
        );
        if (x is GesteRefuse) ref.invalidate(mesElevesProposesProvider);
      }
      return false;
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  Future<void> _refuser(EleveRecu e) async {
    final ReponseRefus? r = await ouvrirRefusEleve(context);
    if (r == null || !mounted) return;
    await _repondre(e, accepte: false, raison: r.raison, mot: r.mot);
  }

  Future<void> _voirJournee(EleveRecu e) async {
    final bool? accepte = await AppBottomSheet.ouvrir<bool>(
      context,
      titre: t.placer.journee.maJournee,
      panneauLateral: true,
      constructeur: (BuildContext ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          JourneeAvecEleve(
            jours: e.jours,
            siAccepte: t.placer.journee.siVous,
            finDite: true,
          ),
          Ecart.vXl,
          ..._boutons(
            e,
            accepter: () => Navigator.of(ctx).pop(true),
            refuser: () => Navigator.of(ctx).pop(false),
          ),
        ],
      ),
    );
    if (!mounted || accepte == null) return;
    accepte ? await _repondre(e, accepte: true) : await _refuser(e);
  }

  List<Widget> _boutons(
    EleveRecu e, {
    required VoidCallback accepter,
    required VoidCallback refuser,
    VoidCallback? journee,
  }) {
    return <Widget>[
      ActionPrincipale(
        key: ValueKey<String>('placer-accepter-${e.id}'),
        libelle: e.eleves.length > 1
            ? t.placer.moi.accepterTous
            : t.placer.moi.accepter(prenom: e.eleve.prenom),
        enCours: _enCours == e.id,
        onPress: _enCours == null ? accepter : null,
      ),
      if (journee != null) ...<Widget>[
        Ecart.vMd,
        ActionPrincipale(
          key: ValueKey<String>('placer-ma-journee-${e.id}'),
          libelle: e.eleves.length > 1
              ? t.placer.moi.journeeTous
              : e.eleve.feminin
              ? t.placer.femme.voirMaJournee
              : t.placer.homme.voirMaJournee,
          niveau: NiveauAction.secondaire,
          onPress: _enCours == null ? journee : null,
        ),
      ],
      Ecart.vXs,
      ActionPrincipale(
        key: ValueKey<String>('placer-refuser-${e.id}'),
        libelle: t.placer.moi.nePeuxPas,
        niveau: NiveauAction.tertiaire,
        onPress: _enCours == null ? refuser : null,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final List<EleveRecu> recus =
        ref.watch(mesElevesProposesProvider).value ?? const <EleveRecu>[];
    final List<Widget> cartes = <Widget>[
      for (final _Accepte a in _acceptes) _CarteAccepte(accepte: a),
      for (final EleveRecu e in recus)
        if (!_acceptes.any((_Accepte a) => a.id == e.id)) _carte(e),
    ];
    if (cartes.isEmpty && _retour == null) return const SizedBox.shrink();
    return Column(
      key: const ValueKey<String>('placer-proposes'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        LocalFeedback.de(_retour),
        for (final Widget c in cartes) ...<Widget>[
          c,
          const SizedBox(height: AppSpacing.xxl),
        ],
      ],
    );
  }

  Widget _carte(EleveRecu e) {
    final AppPalette palette = AppPalette.of(context);
    final String? voisin = phraseVoisine(e.jours);
    final bool? longue = attendLongtemps(e.jours);
    return AppCard(
      key: ValueKey<String>('placer-propose-${e.id}'),
      entete: Semantics(
        header: true,
        child: Text(
          e.eleves.length > 1
              ? t.placer.moi.nouveaux
              : e.eleve.feminin
              ? t.placer.femme.nouveau
              : t.placer.homme.nouveau,
          style: palette.inkStrong.applyTo(
            Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (e.eleves.length > 1)
            TetePersonnes(
              personnes: e.eleves,
              titre: t.placer.moi.ensemble,
              ligne: niveauDe(e.eleve),
            )
          else
            TetePersonne(
              personne: e.eleve,
              titre: nomEtAge(e.eleve),
              ligne: niveauDe(e.eleve),
            ),
          Ecart.vLg,
          const FiletCarte(),
          Ecart.vLg,
          PhrasePlacer(joursDe(e.chezVous), forte: true),
          Ecart.vMd,
          DeuxHeures(
            ici: t.placer.moi.chezVous,
            heuresIci: e.chezVous,
            labas: chezEleve(e.eleve, e.fuseauEleve),
            heuresLabas: e.chezLui,
          ),
          Ecart.vMd,
          PhrasePlacer(
            t.placer.duree(
              duree: dureeMinutes(e.chezVous.firstOrNull?.duree ?? 0),
            ),
          ),
          if (phraseLangue(
                e.langue,
                seconde: e.seconde,
                plusieurs: e.eleves.length > 1,
              )
              case final String l)
            PhrasePlacer(l, forte: e.seconde),
          if (voisin != null) ...<Widget>[
            Ecart.vMd,
            PhrasePlacer(
              voisin,
              encre: longue == null
                  ? null
                  : longue
                  ? palette.inkWarning
                  : palette.inkSuccess,
            ),
          ],
          Ecart.vXl,
          ..._boutons(
            e,
            accepter: () => unawaited(_repondre(e, accepte: true)),
            journee: () => unawaited(_voirJournee(e)),
            refuser: () => unawaited(_refuser(e)),
          ),
        ],
      ),
    );
  }
}

class _CarteAccepte extends StatelessWidget {
  const _CarteAccepte({required this.accepte});

  final _Accepte accepte;

  @override
  Widget build(BuildContext context) {
    final DateTime? premier = accepte.premier;
    final String? classe = accepte.classe;
    return AppCard(
      key: ValueKey<String>('placer-accepte-${accepte.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TetePersonne(
            personne: accepte.eleve,
            titre: premier == null
                ? accepte.eleve.prenom
                : t.placer.moi.premier,
            ligne: premier == null ? null : dateEtHeureLisible(premier),
          ),
          Ecart.vMd,
          PhrasePlacer(t.placer.moi.accepte(prenom: accepte.eleve.prenom)),
          if (classe != null) ...<Widget>[
            Ecart.vLg,
            ActionPrincipale(
              key: const ValueKey<String>('placer-voir-classe'),
              libelle: t.placer.moi.voirClasse,
              niveau: NiveauAction.secondaire,
              onPress: () => unawaited(context.push(Routes.groupePour(classe))),
            ),
          ],
        ],
      ),
    );
  }
}

/// Vrai si l'attente entre le cours de l'eleve et son voisin le plus proche
/// est longue ; `null` sans voisin.
bool? attendLongtemps(List<JourJournee> jours) => _voisin(jours)?.longue;

/// « C'est juste apres votre cours avec Lina. »
String? phraseVoisine(List<JourJournee> jours) {
  if (jours.isEmpty) return null;
  final _Voisin? v = _voisin(jours);
  if (v == null) return t.placer.moi.vide;
  if (v.longue || v.noms.isEmpty) {
    return v.longue
        ? t.placer.moi.attente(duree: dureeMinutes(v.minutes))
        : null;
  }
  return v.apres
      ? t.placer.moi.apres(noms: v.noms)
      : t.placer.moi.avant(noms: v.noms);
}

typedef _Voisin = ({int minutes, bool longue, bool apres, String noms});

_Voisin? _voisin(List<JourJournee> jours) {
  for (final JourJournee j in jours) {
    final int i = j.cours.indexWhere((CoursJournee c) => c.nouveau);
    if (i < 0) continue;
    String noms(CoursJournee c) =>
        c.eleves.map((PersonnePlacer p) => p.prenom).join(t.vitrine.virgule);
    final int? avant = i > 0 ? j.cours[i].debut - j.cours[i - 1].fin : null;
    final int? apres = i + 1 < j.cours.length
        ? j.cours[i + 1].debut - j.cours[i].fin
        : null;
    if (avant != null && (apres == null || avant <= apres)) {
      return (
        minutes: avant,
        longue: avant > j.attenteLongue,
        apres: true,
        noms: noms(j.cours[i - 1]),
      );
    }
    if (apres != null) {
      return (
        minutes: apres,
        longue: apres > j.attenteLongue,
        apres: false,
        noms: noms(j.cours[i + 1]),
      );
    }
  }
  return null;
}
