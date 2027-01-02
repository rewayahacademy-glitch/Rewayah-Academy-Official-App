/// « Remplacer l'enseignant » : la seule feuille qui change qui tient un cours,
/// une classe, ou les deux. Elle s'ouvre de la carte « Cours en direct », de la
/// salle, du planning et de la classe.
///
/// « Ce cours » passe par `confier_cours`, « Les prochains » par
/// `changer_enseignant_classe` ; « Les deux » enchaine les deux gestes, et dit
/// franchement ce qui est fait quand le second n'aboutit pas.
///
/// Etats : chargement, liste (`SelecteurPersonne` : squelette, vide, echec avec
/// « Reessayer »), refus du serveur en phrase, hors ligne (`BasDeFeuille`),
/// attente sur le bouton, confirmation.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_remplacements_direction.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/port_placement.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/selecteur_personne.dart';
import '../../core/widgets/selecteur_section.dart';
import '../admin_groupes/affecter_enseignant_classe.dart'
    show phraseCoursEnCours, phraseEchecGeste;
import '../admin_groupes/bas_de_feuille.dart';
import '../admin_regroupements/feuille_classe_regroupement.dart'
    show nouvelleCleEnvoi;
import 'gestes_cours.dart';
import 'textes_cours.dart';

/// Pour quels cours l'enseignant change.
enum PorteeRemplacement {
  /// La seance seule : la classe garde son enseignant.
  ceCours,

  /// La classe, a partir du prochain cours.
  prochains,

  /// La seance, puis la classe.
  lesDeux,
}

/// Ouvre la feuille. [seanceId] : la seance visee, absente quand la classe n'a
/// pas de cours en direct ; [classeId] et [titulaire] : connus de la classe.
/// [apres] : appele quand ce cours a change de main.
void ouvrirRemplacerEnseignant(
  BuildContext context, {
  required String classe,
  String? seanceId,
  String? classeId,
  String? titulaire,
  PorteeRemplacement? portee,
  VoidCallback? apres,
}) {
  assert(seanceId != null || classeId != null, 'une seance ou une classe');
  unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.coursDirect.feuille.titre(deClasse: deDevant(classe)),
      constructeur: (BuildContext _) => FeuilleRemplacer(
        seanceId: seanceId,
        classeId: classeId,
        titulaire: titulaire,
        portee: portee,
        apres: apres,
      ),
    ),
  );
}

/// Le contenu de la feuille.
class FeuilleRemplacer extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleRemplacer({
    super.key,
    this.seanceId,
    this.classeId,
    this.titulaire,
    this.portee,
    this.apres,
  });

  /// La seance visee.
  final String? seanceId;

  /// La classe, quand l'ecran la connait.
  final String? classeId;

  /// Le nom de son enseignant, quand l'ecran le connait.
  final String? titulaire;

  /// La portee a l'ouverture ; par defaut ce cours, ou la classe sans seance.
  final PorteeRemplacement? portee;

  /// Appele quand ce cours a change de main.
  final VoidCallback? apres;

  @override
  ConsumerState<FeuilleRemplacer> createState() => _FeuilleRemplacerEtat();
}

class _FeuilleRemplacerEtat extends ConsumerState<FeuilleRemplacer> {
  late PorteeRemplacement _portee =
      widget.portee ??
      (widget.seanceId == null
          ? PorteeRemplacement.prochains
          : PorteeRemplacement.ceCours);
  final TextEditingController _motif = TextEditingController();
  bool _motifSuggere = false;
  String _cle = nouvelleCleEnvoi();
  String? _choisie;
  bool _envoi = false;
  String? _message;
  String? _motifManquant;

  /// « Les deux » : ce cours est confie, la classe pas encore.
  ({String id, String nom})? _resteLaClasse;

  bool get _toucheCours => _portee != PorteeRemplacement.prochains;
  bool get _toucheClasse => _portee != PorteeRemplacement.ceCours;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  AsyncValue<ChoixPourCours>? _lireCours({required bool ecoute}) {
    final String? seance = widget.seanceId;
    if (seance == null) return null;
    return ecoute
        ? ref.watch(choixPourCoursProvider(seance))
        : ref.read(choixPourCoursProvider(seance));
  }

  String? _classe(ChoixPourCours? choix) => choix?.classeId ?? widget.classeId;

  /// Le motif lu dans les entrees et les sorties, propose une seule fois.
  void _suggerer(ChoixPourCours choix) {
    if (_motifSuggere) return;
    _motifSuggere = true;
    if (!choix.commence || _motif.text.isNotEmpty) return;
    final f = t.coursDirect.feuille;
    final String texte = choix.motif == MotifRemplacement.connexion
        ? f.motifConnexion
        : f.motifAbsent;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted && _motif.text.isEmpty) _motif.text = texte;
    });
  }

  List<String> _motifs() {
    final f = t.coursDirect.feuille;
    return <String>[
      f.motifAbsent,
      f.motifConnexion,
      if (_toucheClasse) ...MotifsProposes.affectationEnseignant(),
    ];
  }

  AsyncValue<List<PersonneProposee>> _personnes(
    AsyncValue<ChoixPourCours>? cours,
    AsyncValue<List<RemplacantPossible>>? classe,
  ) {
    for (final AsyncValue<Object?>? lecture in <AsyncValue<Object?>?>[
      if (_toucheCours) cours,
      if (_toucheClasse) classe,
    ]) {
      if (lecture == null || (!lecture.hasValue && !lecture.hasError)) {
        return const AsyncLoading<List<PersonneProposee>>();
      }
      if (!lecture.hasValue) {
        return AsyncError<List<PersonneProposee>>(
          lecture.error!,
          lecture.stackTrace ?? StackTrace.empty,
        );
      }
    }
    final f = t.coursDirect.feuille;
    final List<RemplacantPossible> pourClasse =
        classe?.value ?? const <RemplacantPossible>[];
    if (!_toucheCours) {
      return AsyncData<List<PersonneProposee>>(<PersonneProposee>[
        for (final RemplacantPossible p in pourClasse)
          PersonneProposee(
            id: p.id,
            nom: p.nom,
            identifiant: p.identifiant,
            mention: f.mentionClasse,
          ),
      ]);
    }
    return AsyncData<List<PersonneProposee>>(<PersonneProposee>[
      for (final EnseignantPourCours e in cours!.requireValue.enseignants)
        if (!(_toucheClasse && e.titulaire))
          PersonneProposee(
            id: e.id,
            nom: e.nom,
            identifiant: e.identifiant,
            mention: e.titulaire
                ? f.mentionTitulaire
                : e.dejaPasse
                ? f.mentionDejaPasse
                : !e.libre
                ? null
                : e.genreCompatible
                ? f.mentionLibre
                : f.mentionHorsGenre,
            raisonIndisponible: e.tient && cours.requireValue.commence
                ? (cours.requireValue.present ? f.raisonTient : f.raisonPrevu)
                : !e.libre
                ? f.raisonOccupe
                : _toucheClasse &&
                      !pourClasse.any((RemplacantPossible p) => p.id == e.id)
                ? f.raisonHoraires
                : null,
          ),
    ]);
  }

  EnseignantPourCours? _enseignant(ChoixPourCours? choix) => choix?.enseignants
      .where((EnseignantPourCours e) => e.id == _choisie)
      .firstOrNull;

  bool _horsGenre(ChoixPourCours? choix) {
    final EnseignantPourCours? e = _enseignant(choix);
    return _toucheCours &&
        e != null &&
        !e.genreCompatible &&
        !e.titulaire &&
        !e.dejaPasse;
  }

  Future<void> _confirmer(List<PersonneProposee> personnes) async {
    final f = t.coursDirect.feuille;
    final PersonneProposee? choisi = personnes
        .where(
          (PersonneProposee p) =>
              p.id == _choisie && p.raisonIndisponible == null,
        )
        .firstOrNull;
    if (choisi == null) {
      setState(() => _message = f.choixManquant);
      return;
    }
    final String motif = _motif.text.trim();
    if (motif.isEmpty) {
      setState(() => _motifManquant = f.motifManquant);
      return;
    }
    final ProviderContainer portee = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final ChoixPourCours? choix = _lireCours(ecoute: false)?.value;
    final String classeId = _classe(choix)!;
    setState(() {
      _envoi = true;
      _message = null;
      _motifManquant = null;
    });
    if (_toucheCours) {
      final bool horsGenre = _horsGenre(choix);
      try {
        await ref
            .read(portCoursDirectProvider)!
            .confier(
              seanceId: widget.seanceId!,
              enseignantId: choisi.id,
              cle: _cle,
              motif: motif == f.motifAbsent
                  ? MotifRemplacement.absent
                  : motif == f.motifConnexion
                  ? MotifRemplacement.connexion
                  : MotifRemplacement.autre,
              precision: motif == f.motifAbsent || motif == f.motifConnexion
                  ? null
                  : motif,
              horsGenre: horsGenre,
              // La phrase « est dans la salle » n'est montree que si le serveur
              // l'a dit : sans elle, le serveur refuse et la feuille se relit.
              confirme: choix?.present ?? false,
            );
      } on Object catch (e) {
        if (e is CoursRefuse) _cle = nouvelleCleEnvoi();
        if (!mounted) return;
        portee.invalidate(choixPourCoursProvider(widget.seanceId!));
        setState(() {
          _envoi = false;
          _message = refusDuCours(e);
        });
        return;
      }
      relireLesCours(portee, classeId: classeId, seanceId: widget.seanceId);
      widget.apres?.call();
      _cle = nouvelleCleEnvoi();
      if (!_toucheClasse) {
        _fini(
          portee,
          choix?.commence ?? false
              ? f.faitCours(nom: choisi.nom)
              : f.faitAVenir(nom: choisi.nom),
        );
        return;
      }
    }
    await _confierClasse(
      portee,
      classeId,
      (id: choisi.id, nom: choisi.nom),
      motif,
      coursConfie: _toucheCours,
    );
  }

  Future<void> _confierClasse(
    ProviderContainer portee,
    String classeId,
    ({String id, String nom}) choisi,
    String motif, {
    required bool coursConfie,
  }) async {
    final f = t.coursDirect.feuille;
    if (mounted && !_envoi) {
      setState(() {
        _envoi = true;
        _message = null;
      });
    }
    final ReponseGeste reponse;
    try {
      reponse = await portee
          .read(portPlacementProvider)
          .changerEnseignantClasse(
            classeId,
            choisi.id,
            motif: motif,
            cle: _cle,
          );
    } on Object catch (e) {
      _cle = nouvelleCleEnvoi();
      if (!mounted) return;
      final String raison = phraseEchecGeste(
        e,
        nonConfirme: t.coursDirect.refus.nonConfirme,
      );
      setState(() {
        _envoi = false;
        _resteLaClasse = coursConfie ? choisi : null;
        _message = coursConfie
            ? f.moitie(nom: choisi.nom, raison: raison)
            : raison;
      });
      return;
    }
    relireLesCours(
      portee,
      classeId: classeId,
      seanceId: widget.seanceId,
      classeChangee: true,
    );
    _fini(
      portee,
      // « Les prochains » : le serveur dit ce que devient le cours en cours.
      coursConfie
          ? f.faitDeux(nom: choisi.nom)
          : phraseCoursEnCours(
                  reponse.donnees['seanceEnCours'] as String?,
                  DateTime.tryParse('${reponse.donnees['peutEntrerJusqua']}'),
                ) ??
                f.faitClasse(nom: choisi.nom),
    );
  }

  /// C'est fait : la feuille se ferme, la carte ou la salle le montre, et l'avis
  /// en haut le redit.
  void _fini(ProviderContainer portee, String phrase) {
    portee.read(avisEphemereProvider.notifier).reussite(phrase);
    if (mounted) Navigator.of(context).pop();
  }

  String _explication(ChoixPourCours? choix) {
    final f = t.coursDirect.feuille;
    final String titulaire =
        choix?.titulaire.nom ?? widget.titulaire ?? f.mentionTitulaire;
    return switch (_portee) {
      PorteeRemplacement.ceCours => f.ceCoursDetail(titulaire: titulaire),
      // Un cours que personne ne tient suit la classe : le nouvel enseignant le
      // prend aussi.
      PorteeRemplacement.prochains
          when choix != null && choix.commence && !choix.present =>
        f.prochainsSeul(titulaire: titulaire),
      PorteeRemplacement.prochains => f.prochainsDetail(titulaire: titulaire),
      PorteeRemplacement.lesDeux => f.lesDeuxDetail,
    };
  }

  /// Ce qui arrive a la personne qui tient le cours.
  String? _consequence(ChoixPourCours? choix) {
    if (!_toucheCours || choix == null) return null;
    final f = t.coursDirect.feuille;
    if (!choix.commence) return f.aVenir;
    if (!choix.present) return null;
    final bool enseignant = choix.enseignants.any(
      (EnseignantPourCours e) => e.id == choix.tenuPar.id,
    );
    return enseignant || choix.tenuPar.id == choix.titulaire.id
        ? f.presentAvertissement(nom: choix.tenuPar.nom)
        : f.directionTient;
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final f = t.coursDirect.feuille;
    final AsyncValue<ChoixPourCours>? cours = _lireCours(ecoute: true);
    final ChoixPourCours? choix = cours?.value;
    if (choix != null) _suggerer(choix);
    final String? classeId = _classe(choix);
    if (_resteLaClasse case final ({String id, String nom}) reste) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_message case final String message)
            MessageAlerte(
              message,
              key: const ValueKey<String>('remplacer-message'),
            ),
          Ecart.vXxl,
          BasDeFeuille(
            key: const ValueKey<String>('remplacer-confirmer'),
            libelle: f.reprendreClasse(nom: reste.nom),
            enCours: _envoi,
            horsLigne: f.horsLigne,
            onPress: () => unawaited(
              _confierClasse(
                ProviderScope.containerOf(context, listen: false),
                classeId!,
                reste,
                _motif.text.trim(),
                coursConfie: true,
              ),
            ),
          ),
        ],
      );
    }
    final bool peutClasse =
        ref
            .watch(capacitesDirectionProvider)
            .value
            ?.a(CapaciteDirection.classesGerer) ??
        false;
    final AsyncValue<List<RemplacantPossible>>? classe =
        _toucheClasse && classeId != null
        ? ref.watch(enseignantsReaffectationProvider(classeId))
        : null;
    final AsyncValue<List<PersonneProposee>> personnes = _personnes(
      cours,
      classe,
    );
    final List<PersonneProposee> liste =
        personnes.value ?? const <PersonneProposee>[];
    final bool personneLibre =
        personnes.hasValue &&
        !liste.any((PersonneProposee p) => p.raisonIndisponible == null);
    final String? consequence = _consequence(choix);
    return Column(
      key: const ValueKey<String>('feuille-remplacer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.seanceId != null && peutClasse) ...<Widget>[
          Text(f.portee, style: textes.titleSmall),
          Ecart.vSm,
          SelecteurSection<PorteeRemplacement>(
            key: const ValueKey<String>('remplacer-portee'),
            libelle: f.portee,
            valeur: _portee,
            sections: <Segment<PorteeRemplacement>>[
              Segment<PorteeRemplacement>(
                valeur: PorteeRemplacement.ceCours,
                libelle: f.ceCours,
              ),
              Segment<PorteeRemplacement>(
                valeur: PorteeRemplacement.prochains,
                libelle: f.prochains,
              ),
              Segment<PorteeRemplacement>(
                valeur: PorteeRemplacement.lesDeux,
                libelle: f.lesDeux,
              ),
            ],
            onChange: (PorteeRemplacement p) {
              if (_envoi) return;
              setState(() {
                _portee = p;
                _choisie = null;
                _message = null;
              });
            },
          ),
          Ecart.vMd,
        ],
        TexteSansCoupure(_explication(choix), style: textes.bodyMedium),
        if (consequence != null) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(
            consequence,
            key: const ValueKey<String>('remplacer-consequence'),
            style: textes.bodyMedium,
          ),
        ],
        Ecart.vLg,
        if (personneLibre && liste.isEmpty)
          TexteSansCoupure(
            _toucheCours ? f.aucun : f.aucunClasse,
            key: const ValueKey<String>('remplacer-aucun'),
            style: textes.bodyMedium,
          )
        else
          SelecteurPersonne(
            sorte: SortePersonne.enseignant,
            personnes: personnes,
            choisie: _choisie,
            obligatoire: true,
            onChoix: (PersonneProposee p) => setState(() {
              _choisie = p.id;
              _message = null;
            }),
            onReessayer: () {
              if (widget.seanceId case final String s) {
                ref.invalidate(choixPourCoursProvider(s));
              }
              if (classeId != null) {
                ref.invalidate(enseignantsReaffectationProvider(classeId));
              }
            },
          ),
        if (_horsGenre(choix)) ...<Widget>[
          Ecart.vMd,
          TexteSansCoupure(
            f.horsGenre,
            key: const ValueKey<String>('remplacer-hors-genre'),
            style: textes.bodyMedium,
          ),
        ],
        if (personneLibre && liste.isNotEmpty) ...<Widget>[
          Ecart.vMd,
          TexteSansCoupure(
            _toucheCours ? f.aucun : f.aucunClasse,
            key: const ValueKey<String>('remplacer-aucun'),
            style: textes.bodyMedium,
          ),
        ],
        if (personnes.hasValue && !personneLibre) ...<Widget>[
          Ecart.vLg,
          Text(f.motif, style: textes.titleSmall),
          Ecart.vSm,
          SelecteurMotif(
            motifs: _motifs(),
            controleur: _motif,
            erreur: _motifManquant,
            lectureSeule: _envoi,
          ),
        ],
        if (_message case final String message) ...<Widget>[
          Ecart.vMd,
          MessageAlerte(
            message,
            key: const ValueKey<String>('remplacer-message'),
          ),
        ],
        if (personnes.hasValue && !personneLibre) ...<Widget>[
          Ecart.vXxl,
          BasDeFeuille(
            key: const ValueKey<String>('remplacer-confirmer'),
            libelle: switch (_portee) {
              PorteeRemplacement.ceCours => f.envoyerCours,
              PorteeRemplacement.prochains => f.envoyerClasse,
              PorteeRemplacement.lesDeux => f.envoyerDeux,
            },
            enCours: _envoi,
            horsLigne: f.horsLigne,
            onPress: () => unawaited(_confirmer(liste)),
          ),
        ],
      ],
    );
  }
}
