// BE-2b : les feuilles des missions : nouvelle mission, donner ou changer la
// mission d'une personne de l'equipe (EQUIPE-UNE-ENTREE, depuis sa page ; la
// liste de tous les comptes de « Accorder une mission » n'existe plus), retirer
// une mission, archiver une mission, revoquer une invitation.
//
// Donner, changer, retirer, creer et archiver sont des actions SENSIBLES
// (DECISION-FLUIDITE) : on les attend, avec l'animation du bouton (`enCours`),
// jamais d'effet avant la reponse du serveur. Le serveur exige la direction en
// double verification : en aal1, le code est demande puis le geste rejoue
// (`avecDoubleVerification`). Une cle d'idempotence est gardee tant que rien n'a
// change, pour rejouer un essai non confirme sans rien ecrire deux fois.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/candidature/modeles_candidature.dart' show EtapeCandidature;
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/equipe/modeles_equipe.dart';
import '../../core/equipe/port_equipe.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/zone_saisie.dart';
import '../mfa_controleur/double_verification.dart';
import 'bloc_mission.dart';
import 'libelles_equipe.dart';

/// Une cle de geste neuve : un uuid (les portes de l'equipe l'exigent).
String nouvelleCleEquipe() => const Uuid().v4();

/// La phrase d'un refus ou d'un echec, en mots (jamais le texte du serveur, et
/// jamais « connexion » pour un refus).
String messageErreurEquipe(Object e) {
  final r = t.admin.equipe.refus;
  return switch (e) {
    RefusEquipe(:final CauseRefusEquipe cause) => switch (cause) {
      CauseRefusEquipe.personneIndisponible => r.personneIndisponible,
      CauseRefusEquipe.genreInconnu => r.genreInconnu,
      CauseRefusEquipe.attributionActive => r.attributionActive,
      CauseRefusEquipe.missionIndisponible => r.missionIndisponible,
      CauseRefusEquipe.parametresInvalides => r.parametresInvalides,
      CauseRefusEquipe.cleDejaUtilisee => r.cleDejaUtilisee,
      CauseRefusEquipe.gestesNonAdmis => r.gestesNonAdmis,
      CauseRefusEquipe.autre => r.autre,
    },
    PermissionInsuffisante() => r.permission,
    CapaciteIndisponible() => t.admin.equipe.indisponiblePhrase,
    _ => r.nonConfirme,
  };
}

/// L'envoi commun des feuilles : un seul a la fois, la double verification
/// demandee au besoin, le refus garde dans la feuille, la cle gardee pour
/// rejouer un essai non confirme.
mixin EnvoiEquipe<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// Vrai pendant l'attente du serveur.
  bool enCours = false;

  /// Vrai apres un essai : les manques se disent.
  bool tente = false;

  /// Le refus ou l'echec du dernier essai.
  Object? refus;

  /// La cle de l'essai en cours.
  String? cle;

  /// Un champ change : c'est une autre demande, avec une autre cle.
  void modifie(VoidCallback changement) => setState(() {
    changement();
    cle = null;
    refus = null;
  });

  /// Envoie [geste] et rend le message de retour par [fini], ou garde le refus.
  Future<void> envoyer(
    Future<String> Function(PortEquipe port, String cle) geste,
    ValueChanged<String> fini,
  ) async {
    if (enCours) return;
    final PortEquipe? port = ref.read(portEquipeProvider);
    setState(() {
      enCours = true;
      refus = null;
    });
    try {
      if (port == null) {
        throw const CapaciteIndisponible(dependanceEquipe);
      }
      final String c = cle ??= nouvelleCleEquipe();
      final String m = await avecDoubleVerification<String>(
        context,
        ref,
        () => geste(port, c),
      );
      if (!mounted) return;
      fini(m);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        enCours = false;
        refus = e;
        // Un refus nomme n'a rien ecrit : un nouvel essai est une autre
        // demande. Une panne inconnue garde la cle, pour rejouer.
        if (e is RefusEquipe || e is PermissionInsuffisante) cle = null;
      });
    }
  }

  /// Le bandeau du refus, ou rien.
  List<Widget> bandeauRefus() {
    final Object? r = refus;
    if (r == null) return const <Widget>[];
    final bool nonConfirme = r is! RefusEquipe && r is! PermissionInsuffisante;
    return <Widget>[
      Ecart.vLg,
      BandeauAttention(
        key: const ValueKey<String>('equipe-refus'),
        titre: nonConfirme
            ? t.admin.candidatures.erreurs.nonConfirmeTitre
            : t.admin.equipe.refus.echecTitre,
        message: messageErreurEquipe(r),
        ton: nonConfirme ? TonEtat.avertissement : TonEtat.alerte,
      ),
    ];
  }

  /// Le bouton qui envoie, et celui qui renonce.
  List<Widget> boutons({
    required String libelle,
    required VoidCallback onEnvoyer,
    required VoidCallback onAnnuler,
    bool destructif = false,
  }) => <Widget>[
    Ecart.vXxl,
    ActionPrincipale(
      key: const ValueKey<String>('equipe-valider'),
      libelle: libelle,
      onPress: onEnvoyer,
      enCours: enCours,
      niveau: destructif ? NiveauAction.destructive : NiveauAction.principale,
    ),
    Ecart.vMd,
    ActionPrincipale(
      key: const ValueKey<String>('equipe-annuler'),
      libelle: t.admin.equipe.feuille.annuler,
      onPress: onAnnuler,
      niveau: NiveauAction.secondaire,
    ),
  ];
}

Widget _consequence(BuildContext context, String texte) => Text(
  texte,
  style: AppPalette.of(context).surfaceRaised
      .applyTo(Theme.of(context).textTheme.bodyLarge ?? const TextStyle()),
);

Widget _titreChamp(BuildContext context, String texte) => Semantics(
  header: true,
  child: TexteSansCoupure(
    texte,
    style: Theme.of(context).textTheme.titleMedium,
  ),
);

Widget _aide(BuildContext context, String texte) => Text(
  texte,
  style: AppPalette.of(context).inkMuted
      .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
);

Widget _manque(BuildContext context, String texte) => Padding(
  padding: const EdgeInsets.only(top: AppSpacing.sm),
  child: TexteSansCoupure(
    texte,
    style: AppPalette.of(context).inkAlert
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
  ),
);

/// Ce que montre une lecture en attente ou en echec dans une feuille.
Widget _etatLecture(AsyncValue<Object?> v, String echec) {
  if (v.hasError) {
    return BandeauAttention(
      titre: t.admin.candidatures.erreurs.nonConfirmeTitre,
      message: v.error is CapaciteIndisponible
          ? t.admin.equipe.indisponiblePhrase
          : echec,
      ton: TonEtat.avertissement,
    );
  }
  return const Skeleton.texte(lignes: 3);
}

// ---------------------------------------------------------------------------
// Nouvelle mission
// ---------------------------------------------------------------------------

/// La feuille « Nouvelle mission » : un nom et les gestes que le serveur admet.
class FeuilleNouvelleMission extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleNouvelleMission({
    required this.onFini,
    required this.onAnnuler,
    super.key,
  });

  /// Le geste est fait : le message du retour local.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  @override
  ConsumerState<FeuilleNouvelleMission> createState() => _EtatNouvelleMission();
}

class _EtatNouvelleMission extends ConsumerState<FeuilleNouvelleMission>
    with EnvoiEquipe<FeuilleNouvelleMission> {
  final TextEditingController _nom = TextEditingController();
  final Set<String> _gestes = <String>{};

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  String get _nomPropre => _nom.text.trim();

  bool get _complet =>
      _nomPropre.isNotEmpty && _nomPropre.length <= 80 && _gestes.isNotEmpty;

  Future<void> _valider() async {
    if (!_complet) {
      setState(() => tente = true);
      return;
    }
    final List<String> gestes = <String>[..._gestes]..sort();
    await envoyer((PortEquipe port, String c) async {
      await port.creerMission(nom: _nomPropre, gestes: gestes, cle: c);
      return t.admin.equipe.feuille.mission.creee;
    }, widget.onFini);
  }

  @override
  Widget build(BuildContext context) {
    final f = t.admin.equipe.feuille.mission;
    final AsyncValue<List<String>> ouverts = ref.watch(gestesOuvertsProvider);
    return Column(
      key: const ValueKey<String>('feuille-nouvelle-mission'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ZoneSaisie(
          cleChamp: const ValueKey<String>('equipe-nom-mission'),
          controleur: _nom,
          libelle: f.nom,
          explication: f.nomAide,
          erreur: tente && _nomPropre.isEmpty
              ? f.nomManquant
              : _nomPropre.length > 80
              ? f.nomTropLong
              : null,
          onChanged: (String _) => modifie(() {}),
        ),
        Ecart.vLg,
        _titreChamp(context, f.gestes),
        Ecart.vSm,
        _aide(context, f.gestesAide),
        Ecart.vMd,
        if (ouverts.hasValue)
          ChoiceCardGroup(
            key: const ValueKey<String>('equipe-gestes'),
            selectionMultiple: true,
            autoriserSaisieLibre: false,
            options: <OptionChoix>[
              for (final String g in ouverts.requireValue)
                OptionChoix(
                  cle: ValueKey<String>('geste-$g'),
                  valeur: g,
                  libelle: libelleGesteMission(g),
                ),
            ],
            valeurInitiale: ReponseChoix(valeurs: Set<String>.of(_gestes)),
            onChange: (ReponseChoix r) => modifie(() {
              _gestes
                ..clear()
                ..addAll(r.valeurs);
            }),
          )
        else
          _etatLecture(ouverts, f.gestesIndisponibles),
        if (tente && _gestes.isEmpty) _manque(context, f.gestesManquants),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.creer,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Donner ou changer la mission d'une personne de l'equipe
// ---------------------------------------------------------------------------

/// EQUIPE-UNE-ENTREE : la feuille « Donner une mission » ou « Changer la
/// mission » d'une personne deja dans l'equipe, depuis sa page. La personne est
/// fixee (jamais une liste de tous les comptes) ; on choisit la mission, les
/// langues et les etapes (le bloc commun `BlocMission`). Donner vaut tout de
/// suite (`accorder_mission`) ; changer retire l'ancienne et accorde la nouvelle
/// en un geste (`changer_mission`), avec un motif.
class FeuilleMissionPersonne extends ConsumerStatefulWidget {
  /// Cree la feuille. [attribution] : la mission a changer ; nulle, on en donne
  /// une nouvelle.
  const FeuilleMissionPersonne({
    required this.profil,
    required this.nom,
    required this.onFini,
    required this.onAnnuler,
    this.attribution,
    super.key,
  });

  /// Le profil de la personne.
  final String profil;

  /// Son nom, pour les phrases.
  final String nom;

  /// La mission a changer, ou `null`.
  final Attribution? attribution;

  /// Le geste est fait : le message du retour local.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  @override
  ConsumerState<FeuilleMissionPersonne> createState() => _EtatMissionPersonne();
}

class _EtatMissionPersonne extends ConsumerState<FeuilleMissionPersonne>
    with EnvoiEquipe<FeuilleMissionPersonne> {
  late ChoixMission? _choix = _initial(widget.attribution);
  final TextEditingController _motif = TextEditingController();

  static ChoixMission? _initial(Attribution? a) => a == null
      ? null
      : ChoixMission(
          mission: a.missionId,
          langues: Set<String>.of(a.perimetre.langues),
          etapes: <String>{
            for (final EtapeCandidature e in a.perimetre.etapes) e.valeurSql,
          },
        );

  bool get _changer => widget.attribution != null;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    final ChoixMission? c = _choix;
    final String motif = _motif.text.trim();
    if (c == null || (_changer && (motif.isEmpty || motif.length > 240))) {
      setState(() => tente = true);
      return;
    }
    final f = t.ge.equipe.uneEntree.feuille;
    await envoyer((PortEquipe port, String cle) async {
      final Attribution? a = widget.attribution;
      if (a == null) {
        await port.accorder(
          profil: widget.profil,
          mission: c.mission,
          langues: c.languesTriees,
          etapes: c.etapesTriees,
          debut: null,
          fin: null,
          cle: cle,
        );
        return f.donnee;
      }
      await port.changer(
        attribution: a.id,
        mission: c.mission,
        langues: c.languesTriees,
        etapes: c.etapesTriees,
        motif: motif,
        cle: cle,
      );
      return f.changee;
    }, widget.onFini);
  }

  @override
  Widget build(BuildContext context) {
    final f = t.ge.equipe.uneEntree.feuille;
    final String motif = _motif.text.trim();
    return Column(
      key: const ValueKey<String>('feuille-mission-personne'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(widget.nom, style: Theme.of(context).textTheme.titleMedium),
        Ecart.vSm,
        _consequence(
          context,
          _changer ? f.consequenceChanger : f.consequenceDonner,
        ),
        Ecart.vLg,
        BlocMission(
          choix: _choix,
          facultative: false,
          manque: tente,
          onChange: (ChoixMission? c) => modifie(() => _choix = c),
        ),
        if (_changer) ...<Widget>[
          Ecart.vLg,
          ZoneSaisie(
            cleChamp: const ValueKey<String>('equipe-mission-motif'),
            controleur: _motif,
            libelle: t.admin.equipe.feuille.motif,
            explication: t.admin.equipe.feuille.motifAide,
            erreur: tente && motif.isEmpty
                ? t.admin.equipe.feuille.motifManquant
                : motif.length > 240
                ? f.motifTropLong
                : null,
            minLignes: 2,
            onChanged: (String _) => modifie(() {}),
          ),
        ],
        ...bandeauRefus(),
        ...boutons(
          libelle: _changer ? f.changer : f.donner,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Retirer, archiver, revoquer : un motif ecrit
// ---------------------------------------------------------------------------

/// Ce que fait la feuille a motif.
enum GesteAMotif {
  /// Retirer une attribution.
  retirer,

  /// Archiver une mission.
  archiver,

  /// Revoquer une invitation.
  revoquer,
}

/// La feuille d'un geste qui exige un motif ecrit : retirer une mission,
/// archiver une mission, revoquer une invitation. La consequence se dit avant.
class FeuilleAMotif extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleAMotif({
    required this.geste,
    required this.cible,
    required this.nom,
    required this.onFini,
    required this.onAnnuler,
    super.key,
  });

  /// Ce que la feuille fait.
  final GesteAMotif geste;

  /// L'identifiant de ce qui est retire, archive ou revoque.
  final String cible;

  /// Le nom qui parle dans la phrase : la mission, la personne ou l'adresse ;
  /// pour retirer, `nom` est la personne et [mission] la mission.
  final String nom;

  /// Le geste est fait : le message du retour local.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  /// La mission retiree (pour la phrase de retrait).
  String? get mission => _mission;

  static String? _mission;

  @override
  ConsumerState<FeuilleAMotif> createState() => _EtatAMotif();
}

class _EtatAMotif extends ConsumerState<FeuilleAMotif>
    with EnvoiEquipe<FeuilleAMotif> {
  final TextEditingController _motif = TextEditingController();

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    final String motif = _motif.text.trim();
    if (motif.isEmpty) {
      setState(() => tente = true);
      return;
    }
    await envoyer((PortEquipe port, String c) async {
      switch (widget.geste) {
        case GesteAMotif.retirer:
          await port.retirer(attribution: widget.cible, motif: motif, cle: c);
          return t.admin.equipe.feuille.retirer.retiree(
            deNom: deDevant(
              widget.nom,
              cle: 'admin.equipe.feuille.retirer.retiree',
            ),
          );
        case GesteAMotif.archiver:
          await port.archiverMission(id: widget.cible, motif: motif, cle: c);
          return t.admin.equipe.feuille.archiver.archivee;
        case GesteAMotif.revoquer:
          await port.revoquer(id: widget.cible, motif: motif, cle: c);
          return t.admin.equipe.feuille.revoquer.revoquee;
      }
    }, widget.onFini);
  }

  @override
  Widget build(BuildContext context) {
    final f = t.admin.equipe.feuille;
    final (String consequence, String bouton) = switch (widget.geste) {
      GesteAMotif.retirer => (
        f.retirer.consequence(
          deNom: deDevant(
            widget.nom,
            cle: 'admin.equipe.feuille.retirer.consequence',
          ),
        ),
        f.retirer.retirer,
      ),
      GesteAMotif.archiver => (f.archiver.consequence, f.archiver.archiver),
      GesteAMotif.revoquer => (f.revoquer.consequence, f.revoquer.revoquer),
    };
    return Column(
      key: const ValueKey<String>('feuille-a-motif'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _consequence(context, consequence),
        Ecart.vLg,
        ZoneSaisie(
          cleChamp: const ValueKey<String>('equipe-motif'),
          controleur: _motif,
          libelle: f.motif,
          explication: f.motifAide,
          erreur: tente && _motif.text.trim().isEmpty ? f.motifManquant : null,
          minLignes: 3,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: bouton,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
          destructif: true,
        ),
      ],
    );
  }
}
