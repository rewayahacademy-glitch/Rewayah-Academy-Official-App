/// Les gestes de la direction sur un eleve a placer, et leur attente : les
/// memes depuis la liste et depuis la page de l'eleve.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/gestion_eleves/port_placement.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/placer/modele_reunir.dart';
import '../../core/placer/port_placer.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/skeleton.dart';
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// Un geste a la fois ; la meme cle tant que le serveur n'a pas repondu.
mixin GestesPlacer<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// Le geste qui attend le serveur, ou `null`.
  String? enCours;

  /// Le dernier retour, en haut de l'ecran.
  RetourAvis? retour;

  /// Annule le dernier placement ; `null` si rien ne s'annule.
  VoidCallback? annuler;

  final Map<String, String> _cles = <String, String>{};

  /// Relit ce que l'ecran montre.
  void relire();

  /// Execute [geste] une fois. [fait] dit la phrase de la reussite.
  Future<void> faire(
    String nom,
    Future<ReponseGeste> Function(String cle) geste, {
    required String Function(ReponseGeste r) fait,
    VoidCallback? Function(ReponseGeste r)? defaire,
  }) async {
    if (enCours != null) return;
    setState(() {
      enCours = nom;
      retour = null;
      annuler = null;
    });
    final String cle = _cles.putIfAbsent(nom, () => const Uuid().v4());
    try {
      final ReponseGeste r = await geste(cle);
      _cles.remove(nom);
      if (!mounted) return;
      setState(() {
        retour = (message: fait(r), nature: NatureAvis.reussite);
        annuler = defaire?.call(r);
      });
      relire();
    } on Object catch (e) {
      if (e is GesteRefuse) _cles.remove(nom);
      if (!mounted) return;
      setState(
        () => retour = (message: echecPlacer(e), nature: NatureAvis.echec),
      );
      if (e is GesteRefuse) relire();
    } finally {
      if (mounted) setState(() => enCours = null);
    }
  }

  PortPlacer get _port => ref.read(portPlacerProvider);

  /// Propose [eleve] a [enseignant].
  Future<void> proposer(
    PersonnePlacer eleve,
    PersonnePlacer enseignant, {
    List<HeureCours>? creneaux,
    String? fuseau,
  }) => faire(
    'proposer-${eleve.id}-${enseignant.id}',
    (String cle) => _port.proposer(
      eleve.id,
      enseignant.id,
      cle: cle,
      creneaux: creneaux,
      fuseau: fuseau,
    ),
    fait: (_) => t.placer.fait.propose(nom: enseignant.prenom),
  );

  /// Place [eleve] tout de suite, avec de quoi l'annuler.
  Future<void> placer(
    PersonnePlacer eleve,
    PersonnePlacer enseignant, {
    bool classeEnAttente = false,
    List<HeureCours>? creneaux,
    String? fuseau,
  }) => faire(
    'placer-${eleve.id}-${enseignant.id}',
    (String cle) => _port.placerChez(
      eleve.id,
      enseignant.id,
      cle: cle,
      motif: t.placer.fait.motifPlacer,
      creneaux: creneaux,
      fuseau: fuseau,
    ),
    fait: (_) => t.placer.fait.place(
      prenom: eleve.prenom,
      deNom: deDevant(enseignant.prenom),
    ),
    // L'enseignant d'une classe qui attendait : defaire sortirait l'eleve.
    defaire: classeEnAttente ? null : (ReponseGeste r) => _defaire(eleve, r),
  );

  /// Met [eleve] dans une classe qui existe.
  Future<void> mettre(PersonnePlacer eleve, ClassePlacer classe) => faire(
    'classe-${eleve.id}-${classe.id}',
    (String cle) => ref
        .read(portPlacementProvider)
        .placer(
          eleve.id,
          classe.id,
          motif: t.placer.fait.motifPlacer,
          cle: cle,
        ),
    fait: (_) => classe.eleves.length == 1
        ? t.placer.fait.misAvec(
            prenom: eleve.prenom,
            avec: classe.eleves.single.prenom,
          )
        : t.placer.fait.misEnClasse(
            prenom: eleve.prenom,
            classe: classe.libelle,
          ),
    defaire: (_) =>
        () => unawaited(defaire(eleve, classe.id)),
  );

  VoidCallback? _defaire(PersonnePlacer eleve, ReponseGeste r) {
    final Object? classe = r.donnees['classe'];
    final Object? id = classe is Map ? classe['id'] : null;
    return id is String ? () => unawaited(defaire(eleve, id)) : null;
  }

  /// Place [eleve] sans enseignant pour l'instant.
  Future<void> placerSansEnseignant(
    PersonnePlacer eleve, {
    List<HeureCours>? creneaux,
    String? fuseau,
  }) => faire(
    'sans-${eleve.id}',
    (String cle) => _port.placerSansEnseignant(
      eleve.id,
      cle: cle,
      creneaux: creneaux,
      fuseau: fuseau,
    ),
    fait: (_) => t.placer.fait.sansEnseignant(prenom: eleve.prenom),
    defaire: (ReponseGeste r) => _defaire(eleve, r),
  );

  /// Annule un placement.
  Future<void> defaire(PersonnePlacer eleve, String classe) => faire(
    'defaire-${eleve.id}-$classe',
    (String cle) => _port.annulerPlacement(
      eleve.id,
      classe,
      motif: t.placer.fait.motifAnnuler,
      cle: cle,
    ),
    fait: (_) => t.placer.fait.annule(prenom: eleve.prenom),
  );

  /// Retire une proposition sans reponse.
  Future<void> retirer(PropositionPlacer p) => faire(
    'retirer-${p.id}',
    (String cle) => _port.retirerProposition(p.id, cle: cle),
    fait: (_) => t.placer.fait.retire,
  );

  /// Reunit ceux de [r] ; les familles dont l'heure change repondent d'abord.
  Future<void> reunir(ReunionPossible r) => faire(
    'reunir-${r.cible.id}',
    (String cle) => _port.reunir(
      r.cible.id,
      classes: <String>[for (final VenantReunir v in r.venants) ?v.classe],
      eleves: <String>[
        for (final VenantReunir v in r.venants)
          if (v.classe == null) v.personnes.single.id,
      ],
      motif: t.placer.fait.motifReunir,
      cle: cle,
    ),
    fait: (_) => r.venants.every((VenantReunir v) => v.memesHeures)
        ? t.placer.fait.reunis
        : r.venants.any((VenantReunir v) => v.memesHeures)
        ? t.placer.fait.reunisEtFamilles
        : t.placer.fait.familles,
  );

  /// Retire une demande posee aux familles.
  Future<void> retirerReunion(ReunionDemandee r) => faire(
    'retirer-reunion-${r.id}',
    (String cle) => _port.retirerReunion(r.id, cle: cle),
    fait: (_) => t.placer.fait.demandeRetiree,
  );

  /// Ouvre la journee de [enseignant], l'eleve dedans.
  Future<void> voirJournee(
    PersonnePlacer enseignant,
    PersonnePlacer eleve, {
    required VoeuPlacer voeu,
    List<HeureCours>? creneaux,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: t.placer.journee.titre(deNom: deDevant(enseignant.prenom)),
    panneauLateral: true,
    constructeur: (BuildContext _) => _JourneeLue(
      enseignant: enseignant,
      eleve: eleve,
      voeu: voeu,
      creneaux: creneaux,
    ),
  );

  /// Le retour du dernier geste.
  Widget get avis => LocalFeedback.de(
    retour,
    libelleAnnuler: annuler == null ? null : t.commun.annuler,
    onAnnuler: annuler,
  );
}

class _JourneeLue extends ConsumerStatefulWidget {
  const _JourneeLue({
    required this.enseignant,
    required this.eleve,
    required this.voeu,
    this.creneaux,
  });

  final PersonnePlacer enseignant;
  final PersonnePlacer eleve;
  final VoeuPlacer voeu;
  final List<HeureCours>? creneaux;

  @override
  ConsumerState<_JourneeLue> createState() => _EtatJourneeLue();
}

class _EtatJourneeLue extends ConsumerState<_JourneeLue> {
  AsyncValue<List<JourJournee>> _jours =
      const AsyncValue<List<JourJournee>>.loading();

  @override
  void initState() {
    super.initState();
    unawaited(_lire());
  }

  Future<void> _lire() async {
    final AsyncValue<List<JourJournee>> lu =
        await AsyncValue.guard<List<JourJournee>>(
          () => ref
              .read(portPlacerProvider)
              .journee(
                widget.enseignant.id,
                widget.eleve.id,
                creneaux: widget.creneaux,
                fuseau: widget.voeu.fuseau,
              ),
        );
    if (mounted) setState(() => _jours = lu);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      TetePersonne(
        personne: widget.enseignant,
        titre: widget.enseignant.nomComplet,
        ligne: villeEnTete(widget.voeu.fuseauAcademie),
      ),
      const SizedBox(height: 16),
      BlocAsynchrone<List<JourJournee>>(
        valeur: _jours,
        squelette: const Skeleton.liste(lignes: 4),
        onReessayer: _lire,
        erreurVersEtat: (Object _, VoidCallback? reessayer) => EtatSysteme(
          nature: NatureEtat.echecServeur,
          phrase: t.placer.erreur,
          onAction: reessayer,
        ),
        construire: (List<JourJournee> jours) => JourneeAvecEleve(
          jours: jours,
          siAccepte: t.placer.journee.siAccepte(nom: widget.enseignant.prenom),
        ),
      ),
    ],
  );
}
