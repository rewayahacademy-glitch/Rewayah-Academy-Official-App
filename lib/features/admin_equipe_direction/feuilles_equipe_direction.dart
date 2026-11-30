// GESTION-ELEVES, V1-E-EQUIPE : les feuilles de la page « Equipe de la
// direction » : inviter un collaborateur, enregistrer des changements de
// capacites, liberer un dossier, regler une alerte.
//
// Ce sont des actions SENSIBLES (DECISION-FLUIDITE : droits, compte) : on les
// attend, le bouton dit l'attente (`enCours`), rien n'est montre avant la
// reponse du serveur. Le serveur exige la double verification pour inviter et
// pour donner ou retirer une capacite : en aal1, le code est demande puis le
// geste rejoue (`avecDoubleVerification`). Une cle d'idempotence est gardee
// tant que rien n'a change, pour rejouer un essai non confirme sans rien
// ecrire deux fois ; un motif d'au moins 3 signes est exige (contrat §1.4).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/equipe/port_equipe.dart' show portEquipeProvider;
import '../../core/gestion_eleves/capacites_direction.dart'
    show CapacitesDirection, capacitesDirectionProvider;
import '../../core/gestion_eleves/modeles_equipe_direction.dart';
import '../../core/gestion_eleves/port_equipe_direction.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/zone_saisie.dart';
import '../admin_equipe/bloc_mission.dart';
import '../admin_equipe/feuilles_equipe.dart' show nouvelleCleEquipe;
import '../mfa_controleur/double_verification.dart';
import 'libelles_equipe_direction.dart';
import 'liste_capacites.dart';

/// Un motif est valable de 3 a 500 signes (contrat §1.4).
bool motifValable(String motif) {
  final int n = motif.trim().length;
  return n >= 3 && n <= 500;
}

/// L'envoi commun des feuilles : un seul a la fois, la double verification
/// demandee au besoin, le refus garde dans la feuille, la cle gardee pour
/// rejouer un essai non confirme.
mixin EnvoiEquipeDirection<W extends ConsumerStatefulWidget>
    on ConsumerState<W> {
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
    Future<String> Function(PortEquipeDirection port, String cle) geste,
    ValueChanged<String> fini,
  ) {
    final PortEquipeDirection? port = ref.read(portEquipeDirectionProvider);
    return envoyerSans((String c) {
      if (port == null) {
        throw const CapaciteIndisponible(dependanceEquipeDirection);
      }
      return geste(port, c);
    }, fini);
  }

  /// Comme [envoyer], pour un geste qui ne passe pas par le port de l'equipe
  /// (les contacts masques).
  Future<void> envoyerSans(
    Future<String> Function(String cle) geste,
    ValueChanged<String> fini,
  ) async {
    if (enCours) return;
    setState(() {
      enCours = true;
      refus = null;
    });
    try {
      final String c = cle ??= nouvelleCleEquipe();
      final String m = await avecDoubleVerification<String>(
        context,
        ref,
        () => geste(c),
        refus: (Object e) => e is CapaciteManquante || estRefusDeDroit(e),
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
        if (refusNomme(e)) cle = null;
      });
    }
  }

  /// Le bandeau du refus, ou rien.
  List<Widget> bandeauRefus() {
    final Object? r = refus;
    if (r == null) return const <Widget>[];
    final bool nonConfirme = !refusNomme(r);
    return <Widget>[
      Ecart.vLg,
      BandeauAttention(
        key: const ValueKey<String>('equipe-direction-refus'),
        titre: nonConfirme
            ? t.ge.equipe.refus.nonConfirmeTitre
            : t.ge.equipe.refus.echecTitre,
        message: messageErreurEquipeDirection(r),
        ton: nonConfirme ? TonEtat.avertissement : TonEtat.alerte,
      ),
    ];
  }

  /// Le bouton qui envoie, puis un lien qui renonce.
  List<Widget> boutons({
    required String libelle,
    required VoidCallback onEnvoyer,
    required VoidCallback onAnnuler,
  }) => <Widget>[
    Ecart.vXxl,
    ActionPrincipale(
      key: const ValueKey<String>('equipe-direction-valider'),
      libelle: libelle,
      onPress: onEnvoyer,
      enCours: enCours,
      pleineLargeur: false,
    ),
    Ecart.vMd,
    ActionPrincipale(
      key: const ValueKey<String>('equipe-direction-annuler'),
      libelle: t.commun.annuler,
      niveau: NiveauAction.tertiaire,
      pleineLargeur: false,
      onPress: enCours ? null : onAnnuler,
    ),
  ];
}

/// Le champ « Pourquoi » commun, avec sa phrase d'aide et son manque.
Widget champMotif({
  required TextEditingController controleur,
  required String libelle,
  required String aide,
  required bool tente,
  required ValueChanged<String> onChanged,
}) => ZoneSaisie(
  cleChamp: const ValueKey<String>('equipe-direction-motif'),
  controleur: controleur,
  libelle: libelle,
  aide: aide,
  erreur: tente && !motifValable(controleur.text)
      ? t.ge.equipe.motifManquant
      : null,
  onChanged: onChanged,
);

// ---------------------------------------------------------------------------
// Inviter une personne
// ---------------------------------------------------------------------------

/// La feuille « Inviter une personne » : deux chemins. « Une personne déjà
/// inscrite » (enseignant, comptable) : on la cherche, elle reçoit l'invitation
/// dans son application et ne reçoit les capacités que si elle accepte.
/// « Une nouvelle personne » : par son adresse e-mail, comme avant ; si
/// l'adresse est celle d'un compte existant, le serveur bascule vers
/// l'invitation du compte.
///
/// EQUIPE-UNE-ENTREE : c'est la seule porte pour donner des droits a quelqu'un.
/// Le super administrateur peut y joindre une mission sur les candidatures des
/// enseignants (`BlocMission`, facultatif) ; elle n'est accordee qu'a
/// l'acceptation, ou a la creation du compte. Avec une mission, « Aucune
/// capacite » devient possible.
class FeuilleInviterCollaborateur extends ConsumerStatefulWidget {
  /// Cree la feuille. [personne] : la personne est deja choisie (depuis la
  /// ligne ou le dossier d'un enseignant) ; la feuille ne propose alors ni
  /// chemin ni recherche.
  const FeuilleInviterCollaborateur({
    required this.onFini,
    required this.onAnnuler,
    this.personne,
    this.rechercheInitiale,
    super.key,
  });

  /// Le geste est fait : le message du retour local.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  /// La personne deja choisie, ou `null`.
  final PersonneInvitable? personne;

  /// Le nom deja cherche (« Ajouter a l'equipe » depuis la liste des
  /// enseignants) : la recherche part toute seule.
  final String? rechercheInitiale;

  @override
  ConsumerState<FeuilleInviterCollaborateur> createState() =>
      _EtatInviterCollaborateur();
}

class _EtatInviterCollaborateur
    extends ConsumerState<FeuilleInviterCollaborateur>
    with EnvoiEquipeDirection<FeuilleInviterCollaborateur> {
  static const String _defauts = 'defauts';
  static const String _choisir = 'choisir';
  static const String _inscrite = 'inscrite';
  static const String _nouvelle = 'nouvelle';
  static const String _aucune = 'aucune';

  final TextEditingController _courriel = TextEditingController();
  final TextEditingController _nom = TextEditingController();
  final TextEditingController _recherche = TextEditingController();
  final TextEditingController _motif = TextEditingController(
    text: t.ge.equipe.invitation.motifDefaut,
  );
  String _chemin = _inscrite;
  String _mode = _defauts;
  Set<String>? _choisies;

  /// La personne choisie dans les resultats.
  PersonneInvitable? _choisie;

  /// La mission sur les candidatures, ou `null` (aucune).
  ChoixMission? _mission;

  /// Les resultats de la derniere recherche, ou `null` (rien cherche).
  List<PersonneInvitable>? _resultats;
  Object? _erreurRecherche;
  int _numeroRecherche = 0;

  @override
  void initState() {
    super.initState();
    _choisie = widget.personne;
    final String? depart = widget.rechercheInitiale?.trim();
    if (depart != null && depart.isNotEmpty) {
      _recherche.text = depart;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) unawaited(_chercher(depart));
      });
    }
  }

  @override
  void dispose() {
    _courriel.dispose();
    _nom.dispose();
    _recherche.dispose();
    _motif.dispose();
    super.dispose();
  }

  bool get _personneFixee => widget.personne != null;

  Set<String> _selectionnables(List<RubriqueCapacites> catalogue) => <String>{
    for (final RubriqueCapacites r in catalogue)
      for (final CapaciteCatalogue c in r.capacites)
        if (c.disponible && c.delegable && c.defaut) c.code,
  };

  /// Cherche tout de suite (action courante, jamais attendue derriere un
  /// ecran) ; une reponse plus ancienne que la derniere frappe est ignoree.
  Future<void> _chercher(String texte) async {
    final int numero = ++_numeroRecherche;
    final String q = texte.trim();
    final PortEquipeDirection? port = ref.read(portEquipeDirectionProvider);
    if (q.length < 2 || port == null) {
      modifie(() {
        _resultats = null;
        _erreurRecherche = null;
      });
      return;
    }
    try {
      final List<PersonneInvitable> r = await port.chercherInvitables(q);
      if (!mounted || numero != _numeroRecherche) return;
      modifie(() {
        _resultats = r;
        _erreurRecherche = null;
        if (_choisie != null &&
            !r.any((PersonneInvitable p) => p.id == _choisie!.id)) {
          _choisie = null;
        }
      });
    } on Object catch (e) {
      if (!mounted || numero != _numeroRecherche) return;
      modifie(() {
        _resultats = null;
        _erreurRecherche = e;
      });
    }
  }

  List<String>? _capacitesVoulues(List<RubriqueCapacites> catalogue) {
    // Aucune capacite : seulement la mission (le serveur recoit une liste
    // vide, jamais `null`, qui vaudrait les valeurs par defaut).
    if (_mode == _aucune) return const <String>[];
    final Set<String> defauts = _selectionnables(catalogue);
    final Set<String> voulues = _mode == _choisir
        ? (_choisies ?? defauts)
        : defauts;
    // Les valeurs par defaut : le serveur recoit `null`, pas une liste.
    return _mode == _defauts ||
            (voulues.length == defauts.length && voulues.containsAll(defauts))
        ? null
        : (voulues.toList()..sort());
  }

  Future<void> _valider(List<RubriqueCapacites> catalogue) async {
    final bool inscrite = _chemin == _inscrite;
    final String courriel = _courriel.text.trim();
    final String nom = _nom.text.trim();
    if (!motifValable(_motif.text) ||
        (inscrite && _choisie == null) ||
        (!inscrite && (courriel.isEmpty || nom.isEmpty))) {
      setState(() => tente = true);
      return;
    }
    final List<String>? capacites = _capacitesVoulues(catalogue);
    final PersonneInvitable? personne = _choisie;
    final MissionDemandee? mission = _mission?.versDemande();
    await envoyer((PortEquipeDirection port, String c) async {
      if (inscrite) {
        await port.inviterInscrit(
          personne!.id,
          capacites: capacites,
          mission: mission,
          motif: _motif.text.trim(),
          cle: c,
        );
        return t.ge.equipe.invitation.okInscrit(nom: personne.nomComplet);
      }
      final ReponseGeste r = await port.inviter(
        courriel,
        nom,
        capacites: capacites,
        mission: mission,
        motif: _motif.text.trim(),
        cle: c,
      );
      // L'adresse etait celle d'un compte existant : l'invitation est dans
      // l'application de la personne, aucun e-mail n'est parti.
      return r.donnees['basculee'] == true
          ? t.ge.equipe.invitation.okBascule(courriel: courriel)
          : t.ge.equipe.invitation.ok(courriel: courriel);
    }, widget.onFini);
  }

  String _phraseRaison(String raison) => switch (raison) {
    'candidat_pas_admis' => t.ge.equipe.invitation.raisons.candidat_pas_admis,
    'compte_pas_actif' => t.ge.equipe.invitation.raisons.compte_pas_actif,
    'deja_invite' => t.ge.equipe.invitation.raisons.deja_invite,
    'deja_equipe' => t.ge.equipe.invitation.raisons.deja_equipe,
    'soi_meme' => t.ge.equipe.invitation.raisons.soi_meme,
    _ => t.ge.equipe.invitation.raisons.autre,
  };

  String _descriptionPersonne(PersonneInvitable p) => <String>[
    libelleRoleCollaborateur(p.role),
    if (p.matricule.isNotEmpty) p.matricule,
  ].join(' · ');

  /// Le chemin « personne deja inscrite » : la recherche, puis les resultats.
  List<Widget> _blocRecherche() {
    final f = t.ge.equipe.invitation;
    final PersonneInvitable? fixee = widget.personne;
    if (fixee != null) {
      return <Widget>[
        Text(
          fixee.nomComplet,
          key: const ValueKey<String>('equipe-direction-personne-fixee'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Text(_descriptionPersonne(fixee)),
      ];
    }
    final List<PersonneInvitable> trouvees =
        _resultats ?? const <PersonneInvitable>[];
    final List<PersonneInvitable> invitables = <PersonneInvitable>[
      for (final PersonneInvitable p in trouvees)
        if (p.invitable) p,
    ];
    return <Widget>[
      // Une recherche, jamais la liste de tous les comptes : le champ est pret
      // a ecrire des l'ouverture (EQUIPE-UNE-ENTREE).
      ZoneSaisie(
        cleChamp: const ValueKey<String>('equipe-direction-recherche'),
        controleur: _recherche,
        libelle: f.rechercher,
        aide: t.ge.equipe.uneEntree.rechercheAide,
        autofocus: true,
        actionClavier: TextInputAction.search,
        onChanged: _chercher,
      ),
      if (_erreurRecherche != null) ...<Widget>[
        Ecart.vMd,
        Text(
          f.rechercheErreur,
          key: const ValueKey<String>('equipe-direction-recherche-erreur'),
        ),
      ] else if (_resultats != null && trouvees.isEmpty) ...<Widget>[
        Ecart.vMd,
        Text(
          f.rechercheVide,
          key: const ValueKey<String>('equipe-direction-recherche-vide'),
        ),
      ],
      if (invitables.isNotEmpty) ...<Widget>[
        Ecart.vMd,
        ChoiceCardGroup(
          key: ValueKey<String>(
            'equipe-direction-resultats-${invitables.map((PersonneInvitable p) => p.id).join(',')}',
          ),
          autoriserSaisieLibre: false,
          compacte: true,
          valeurInitiale: _choisie == null
              ? null
              : ReponseChoix(valeurs: <String>{_choisie!.id}),
          options: <OptionChoix>[
            for (final PersonneInvitable p in invitables)
              OptionChoix(
                cle: ValueKey<String>('equipe-direction-resultat-${p.id}'),
                valeur: p.id,
                libelle: p.nomComplet.isEmpty
                    ? libelleRoleCollaborateur(p.role)
                    : p.nomComplet,
                description: _descriptionPersonne(p),
              ),
          ],
          onChange: (ReponseChoix r) {
            final String? v = r.valeurs.isEmpty ? null : r.valeurs.first;
            if (v == null) return;
            modifie(() {
              for (final PersonneInvitable p in invitables) {
                if (p.id == v) _choisie = p;
              }
            });
          },
        ),
      ],
      for (final PersonneInvitable p in trouvees)
        if (!p.invitable) ...<Widget>[
          Ecart.vMd,
          Text(
            '${p.nomComplet} · ${_phraseRaison(p.raison ?? '')}',
            key: ValueKey<String>('equipe-direction-non-invitable-${p.id}'),
          ),
        ],
      if (tente && _choisie == null) ...<Widget>[
        Ecart.vMd,
        Text(
          f.personneManquante,
          key: const ValueKey<String>('equipe-direction-personne-manquante'),
        ),
      ],
    ];
  }

  List<Widget> _blocNouvelle() {
    final f = t.ge.equipe.invitation;
    return <Widget>[
      ZoneSaisie(
        cleChamp: const ValueKey<String>('equipe-direction-courriel'),
        controleur: _courriel,
        libelle: f.courriel,
        erreur: tente && _courriel.text.trim().isEmpty
            ? f.courrielManquant
            : null,
        actionClavier: TextInputAction.next,
        onChanged: (String _) => modifie(() {}),
      ),
      Ecart.vLg,
      ZoneSaisie(
        cleChamp: const ValueKey<String>('equipe-direction-nom'),
        controleur: _nom,
        libelle: f.nom,
        erreur: tente && _nom.text.trim().isEmpty ? f.nomManquant : null,
        actionClavier: TextInputAction.next,
        onChanged: (String _) => modifie(() {}),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final f = t.ge.equipe.invitation;
    final AsyncValue<List<RubriqueCapacites>> catalogue = ref.watch(
      catalogueCapacitesProvider,
    );
    final List<RubriqueCapacites> rubriques =
        catalogue.value ?? const <RubriqueCapacites>[];
    final Set<String> choisies = _choisies ?? _selectionnables(rubriques);
    final bool inscrite = _chemin == _inscrite;
    // La mission est le seul droit sur les candidatures, reservee au super
    // administrateur (le serveur le redit : `mission_reservee`).
    final CapacitesDirection? caps = ref
        .watch(capacitesDirectionProvider)
        .value;
    final bool peutMission =
        (caps?.superAdministrateur ?? false) &&
        ref.watch(portEquipeProvider) != null;
    final u = t.ge.equipe.uneEntree;
    return Column(
      key: const ValueKey<String>('feuille-inviter-collaborateur'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(inscrite ? f.consequenceInscrite : f.consequence),
        Ecart.vLg,
        if (!_personneFixee) ...<Widget>[
          Text(f.chemin, style: Theme.of(context).textTheme.titleSmall),
          Ecart.vSm,
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            valeurInitiale: ReponseChoix(valeurs: <String>{_chemin}),
            options: <OptionChoix>[
              OptionChoix(
                cle: const ValueKey<String>('equipe-direction-chemin-inscrite'),
                valeur: _inscrite,
                libelle: f.cheminInscrite,
                description: f.cheminInscriteAide,
              ),
              OptionChoix(
                cle: const ValueKey<String>('equipe-direction-chemin-nouvelle'),
                valeur: _nouvelle,
                libelle: f.cheminNouvelle,
                description: f.cheminNouvelleAide,
              ),
            ],
            onChange: (ReponseChoix r) {
              final String? v = r.valeurs.isEmpty ? null : r.valeurs.first;
              if (v == null || v == _chemin) return;
              modifie(() => _chemin = v);
            },
          ),
          Ecart.vLg,
        ],
        ...(inscrite ? _blocRecherche() : _blocNouvelle()),
        if (peutMission) ...<Widget>[
          Ecart.vXl,
          BlocMission(
            choix: _mission,
            onChange: (ChoixMission? m) => modifie(() {
              _mission = m;
              // Sans mission, « Aucune capacite » n'invite a rien.
              if (m == null && _mode == _aucune) _mode = _defauts;
            }),
          ),
        ],
        Ecart.vXl,
        Text(f.capacites, style: Theme.of(context).textTheme.titleSmall),
        Ecart.vSm,
        Text(inscrite ? f.capacitesAideInscrite : f.capacitesAide),
        Ecart.vMd,
        ChoiceCardGroup(
          key: ValueKey<String>('equipe-direction-modes-${_mission != null}'),
          autoriserSaisieLibre: false,
          valeurInitiale: ReponseChoix(valeurs: <String>{_mode}),
          options: <OptionChoix>[
            OptionChoix(
              cle: const ValueKey<String>('equipe-direction-mode-defauts'),
              valeur: _defauts,
              libelle: f.defauts,
              description: f.defautsAide,
            ),
            OptionChoix(
              cle: const ValueKey<String>('equipe-direction-mode-choisir'),
              valeur: _choisir,
              libelle: f.choisir,
              description: f.choisirAide,
            ),
            if (_mission != null)
              OptionChoix(
                cle: const ValueKey<String>('equipe-direction-mode-aucune'),
                valeur: _aucune,
                libelle: u.aucuneCapacite,
                description: u.aucuneCapaciteAide,
              ),
          ],
          onChange: (ReponseChoix r) {
            final String? v = r.valeurs.isEmpty ? null : r.valeurs.first;
            if (v == null || v == _mode) return;
            modifie(() => _mode = v);
          },
        ),
        if (_mode == _choisir) ...<Widget>[
          Ecart.vLg,
          if (catalogue.isLoading && rubriques.isEmpty)
            const Skeleton.texte(lignes: 4)
          else
            ListeCapacites(
              catalogue: rubriques,
              valeurs: <String, bool>{
                for (final RubriqueCapacites r in rubriques)
                  for (final CapaciteCatalogue c in r.capacites)
                    c.code: choisies.contains(c.code),
              },
              onChange: (String code, bool v) => modifie(() {
                final Set<String> s = <String>{...choisies};
                if (v) {
                  s.add(code);
                } else {
                  s.remove(code);
                }
                _choisies = s;
              }),
            ),
        ],
        Ecart.vLg,
        champMotif(
          controleur: _motif,
          libelle: f.motif,
          aide: t.ge.equipe.collaborateur.feuille.motifAide,
          tente: tente,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.envoyer,
          onEnvoyer: () => _valider(rubriques),
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}

/// La feuille « Retirer l'invitation » d'une personne deja inscrite : la
/// consequence se dit avant, un motif est ecrit, la personne ne pourra plus
/// accepter.
class FeuilleRevoquerInvitationCompte extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleRevoquerInvitationCompte({
    required this.invitation,
    required this.onFini,
    required this.onAnnuler,
    super.key,
  });

  /// L'invitation a revoquer.
  final InvitationCollaborateur invitation;

  /// Le geste est fait : le message du retour local.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  @override
  ConsumerState<FeuilleRevoquerInvitationCompte> createState() =>
      _EtatRevoquerInvitationCompte();
}

class _EtatRevoquerInvitationCompte
    extends ConsumerState<FeuilleRevoquerInvitationCompte>
    with EnvoiEquipeDirection<FeuilleRevoquerInvitationCompte> {
  final TextEditingController _motif = TextEditingController();

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!motifValable(_motif.text)) {
      setState(() => tente = true);
      return;
    }
    final String nom = widget.invitation.nom;
    await envoyer((PortEquipeDirection port, String c) async {
      await port.revoquerInvitationCompte(
        widget.invitation.id,
        motif: _motif.text.trim(),
        cle: c,
      );
      return t.ge.equipe.invitations.revoquee(nom: nom);
    }, widget.onFini);
  }

  @override
  Widget build(BuildContext context) {
    final f = t.ge.equipe.invitations;
    return Column(
      key: const ValueKey<String>('feuille-revoquer-invitation-compte'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(f.revoquerConsequence(nom: widget.invitation.nom)),
        Ecart.vLg,
        champMotif(
          controleur: _motif,
          libelle: t.ge.equipe.invitation.motif,
          aide: t.ge.equipe.collaborateur.feuille.motifAide,
          tente: tente,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.revoquer,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Enregistrer des changements de capacites
// ---------------------------------------------------------------------------

/// La feuille de confirmation des changements de capacites d'un collaborateur.
class FeuilleEnregistrerCapacites extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleEnregistrerCapacites({
    required this.profil,
    required this.nom,
    required this.accordees,
    required this.retirees,
    required this.onFini,
    required this.onAnnuler,
    super.key,
  });

  /// Le profil du collaborateur.
  final String profil;

  /// Son nom, pour les phrases.
  final String nom;

  /// Les codes a donner.
  final List<String> accordees;

  /// Les codes a retirer.
  final List<String> retirees;

  /// Le geste est fait.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  @override
  ConsumerState<FeuilleEnregistrerCapacites> createState() =>
      _EtatEnregistrerCapacites();
}

class _EtatEnregistrerCapacites
    extends ConsumerState<FeuilleEnregistrerCapacites>
    with EnvoiEquipeDirection<FeuilleEnregistrerCapacites> {
  final TextEditingController _motif = TextEditingController();

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!motifValable(_motif.text)) {
      setState(() => tente = true);
      return;
    }
    await envoyer((PortEquipeDirection port, String c) async {
      await port.regler(
        widget.profil,
        accordees: widget.accordees,
        retirees: widget.retirees,
        motif: _motif.text.trim(),
        cle: c,
      );
      return t.ge.equipe.collaborateur.feuille.ok;
    }, widget.onFini);
  }

  Widget _liste(String titre, List<String> codes) => codes.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(titre, style: Theme.of(context).textTheme.titleSmall),
              Ecart.vXs,
              for (final String c in codes) Text(titreCapacite(c)),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) {
    final f = t.ge.equipe.collaborateur.feuille;
    return Column(
      key: const ValueKey<String>('feuille-enregistrer-capacites'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(widget.nom, style: Theme.of(context).textTheme.titleMedium),
        Ecart.vMd,
        _liste(f.donner, widget.accordees),
        _liste(f.retirer, widget.retirees),
        Ecart.vSm,
        champMotif(
          controleur: _motif,
          libelle: f.motif,
          aide: f.motifAide,
          tente: tente,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.envoyer,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Liberer un dossier
// ---------------------------------------------------------------------------

/// La feuille « Liberer le dossier » d'une famille.
class FeuilleLibererDossier extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleLibererDossier({
    required this.foyer,
    required this.nom,
    required this.onFini,
    required this.onAnnuler,
    super.key,
  });

  /// Le foyer du dossier.
  final String foyer;

  /// Le nom de la famille.
  final String nom;

  /// Le geste est fait.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  @override
  ConsumerState<FeuilleLibererDossier> createState() => _EtatLiberer();
}

class _EtatLiberer extends ConsumerState<FeuilleLibererDossier>
    with EnvoiEquipeDirection<FeuilleLibererDossier> {
  final TextEditingController _motif = TextEditingController();

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!motifValable(_motif.text)) {
      setState(() => tente = true);
      return;
    }
    await envoyer((PortEquipeDirection port, String c) async {
      await port.attribuerDossier(
        widget.foyer,
        null,
        motif: _motif.text.trim(),
        cle: c,
      );
      return t.ge.equipe.collaborateur.liberer.ok;
    }, widget.onFini);
  }

  @override
  Widget build(BuildContext context) {
    final f = t.ge.equipe.collaborateur.liberer;
    return Column(
      key: const ValueKey<String>('feuille-liberer-dossier'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(f.consequence(nom: widget.nom)),
        Ecart.vLg,
        champMotif(
          controleur: _motif,
          libelle: f.motif,
          aide: t.ge.equipe.collaborateur.feuille.motifAide,
          tente: tente,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.envoyer,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Regler une alerte
// ---------------------------------------------------------------------------

/// La feuille « Regler l'alerte » d'un evenement.
class FeuilleRoutage extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleRoutage({
    required this.routage,
    required this.onFini,
    required this.onAnnuler,
    super.key,
  });

  /// Le reglage actuel.
  final RoutageNotification routage;

  /// Le geste est fait.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  @override
  ConsumerState<FeuilleRoutage> createState() => _EtatRoutage();
}

class _EtatRoutage extends ConsumerState<FeuilleRoutage>
    with EnvoiEquipeDirection<FeuilleRoutage> {
  final TextEditingController _motif = TextEditingController();
  late ModeRoutage _mode = widget.routage.mode;
  late bool _copie = widget.routage.copieSuperAdmin;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!motifValable(_motif.text)) {
      setState(() => tente = true);
      return;
    }
    await envoyer((PortEquipeDirection port, String c) async {
      await port.reglerRoutage(
        widget.routage.evenement,
        _mode,
        _copie,
        motif: _motif.text.trim(),
        cle: c,
      );
      return t.ge.equipe.alertes.feuille.ok;
    }, widget.onFini);
  }

  @override
  Widget build(BuildContext context) {
    final f = t.ge.equipe.alertes.feuille;
    return Column(
      key: const ValueKey<String>('feuille-routage'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          libelleEvenement(widget.routage.evenement),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Ecart.vLg,
        Text(f.mode, style: Theme.of(context).textTheme.titleSmall),
        Ecart.vMd,
        ChoiceCardGroup(
          autoriserSaisieLibre: false,
          valeurInitiale: ReponseChoix(valeurs: <String>{_mode.code}),
          options: <OptionChoix>[
            for (final ModeRoutage m in ModeRoutage.values)
              OptionChoix(
                cle: ValueKey<String>('equipe-direction-mode-${m.code}'),
                valeur: m.code,
                libelle: libelleModeRoutage(m),
                description: aideModeRoutage(m),
              ),
          ],
          onChange: (ReponseChoix r) {
            if (r.valeurs.isEmpty) return;
            final ModeRoutage m = ModeRoutage.depuisCode(r.valeurs.first);
            if (m == _mode) return;
            modifie(() => _mode = m);
          },
        ),
        Ecart.vLg,
        ChoiceCardGroup(
          autoriserSaisieLibre: false,
          valeurInitiale: ReponseChoix(
            valeurs: <String>{_copie ? 'oui' : 'non'},
          ),
          options: <OptionChoix>[
            OptionChoix(
              cle: const ValueKey<String>('equipe-direction-copie-oui'),
              valeur: 'oui',
              libelle: f.copie,
              description: f.copieAide,
            ),
            OptionChoix(
              cle: const ValueKey<String>('equipe-direction-copie-non'),
              valeur: 'non',
              libelle: t.ge.equipe.alertes.sansCopie,
            ),
          ],
          onChange: (ReponseChoix r) {
            if (r.valeurs.isEmpty) return;
            final bool v = r.valeurs.first == 'oui';
            if (v == _copie) return;
            modifie(() => _copie = v);
          },
        ),
        Ecart.vLg,
        champMotif(
          controleur: _motif,
          libelle: f.motif,
          aide: f.motifAide,
          tente: tente,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.enregistrer,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}
