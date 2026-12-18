import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_identite_titulaire.dart';
import '../../core/capacites/port_securite_compte.dart';
import '../../core/fluidite/action_anticipee.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/icons/app_icons.dart';
import '../../core/profil/service_profil_enseignant.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/avatar_compte.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pays_enseignant.dart';
import '../../core/widgets/skeleton.dart';
import 'carte_rubriques.dart';
import 'donnees_compte.dart';

/// Les informations personnelles du titulaire du compte, tous roles : le
/// tuteur (`/tuteur/compte/informations`) et l'enseignant
/// (`/enseignant/profil/informations`, COMPTE-ENSEIGNANT-IDENTITE, 12/11/2026),
/// et tout autre compte adulte depuis le Compte commun (`/compte/informations`,
/// H12, 18/12/2026).
///
/// Le prenom et le nom se modifient quand le serveur le permet
/// (EDIT-INFOS-PERSO, capacite `peutModifierMonIdentiteProvider`) ; sinon une
/// phrase le dit, sans bouton qui ne pourrait pas aboutir.
///
/// H12 (directeur, 18/12/2026 : « permettre aux gens de modifier leurs infos
/// en toute securite ») : l'adresse de connexion d'un compte qui entre par
/// lien recu par courriel se change par confirmation du service
/// d'authentification ([FeuilleCourriel]) ; rien ne change sur le compte avant
/// l'ouverture du lien, et la demande en attente s'ecrit sous l'adresse, sur
/// l'objet. La langue n'est plus repetee ici en lecture seule : elle se
/// choisit dans les Preferences du Compte, seul endroit (doublon retire).
/// Pas de telephone ni de ville : aucune colonne ne les porte pour le tuteur.
/// Le fuseau est celui du profil, lu par `mon_horloge()` (garde-cap,
/// 12/11/2026) : sans fuseau de profil, la ligne dit « Heure de cet
/// appareil », jamais une ville supposee (`mon_fuseau()` se repliait sur
/// Paris).
///
/// Le pays est celui de ce fuseau, lu dans la table standard embarquee
/// (DRAPEAUX-ENSEIGNANTS, directeur, 03/12/2026 : un seul pays, celui du
/// fuseau ; le drapeau dans le detail du profil, a cote du nom du pays) : un
/// fuseau absent, generique ou partage n'ecrit aucune ligne de pays.
class InformationsComptePage extends ConsumerStatefulWidget {
  /// Cree la page.
  const InformationsComptePage({super.key, this.onRetour});

  /// Le retour de l'en-tete ; par defaut, le Compte du tuteur. « Mon
  /// espace » de l'eleve adulte (EA-4) y passe son propre retour.
  final VoidCallback? onRetour;

  /// « Modifier mes informations » (EDIT-INFOS-PERSO).
  static const Key modifierKey = Key('informations.modifier');

  /// Le champ du prenom, dans la feuille.
  static const Key champPrenomKey = Key('informations.champPrenom');

  /// Le champ du nom, dans la feuille.
  static const Key champNomKey = Key('informations.champNom');

  /// « Enregistrer », dans la feuille.
  static const Key enregistrerKey = Key('informations.enregistrer');

  /// La phrase d'echec, apres un retour en arriere.
  static const Key echecKey = Key('informations.echec');

  /// « Reessayer », apres un echec.
  static const Key reessayerKey = Key('informations.reessayer');

  /// La phrase hors ligne, a la place de « Modifier ».
  static const Key horsLigneKey = Key('informations.horsLigne');

  /// La ligne du pays du fuseau (DRAPEAUX-ENSEIGNANTS).
  static const Key paysKey = Key('informations.pays');

  /// H12 : « Changer d'adresse de connexion ».
  static const Key changerCourrielKey = Key('informations.changerCourriel');

  /// H12 : « Renvoyer le lien », quand une demande attend sa confirmation.
  static const Key renvoyerKey = Key('informations.renvoyer');

  /// H12 : la phrase de la demande en attente, sous l'adresse.
  static const Key attenteKey = Key('informations.attente');

  /// H12 : le champ de la nouvelle adresse, dans la feuille.
  static const Key champCourrielKey = Key('informations.champCourriel');

  /// H12 : « Envoyer le lien de confirmation », dans la feuille.
  static const Key envoyerLienKey = Key('informations.envoyerLien');

  /// H12 : la phrase du refus, dans la feuille.
  static const Key refusCourrielKey = Key('informations.refusCourriel');

  @override
  ConsumerState<InformationsComptePage> createState() =>
      _InformationsComptePageState();
}

/// Un prenom et un nom affiches.
typedef NomsAffiches = ({String prenom, String nom});

class _InformationsComptePageState
    extends ConsumerState<InformationsComptePage> {
  /// Les noms affiches d'avance (DECISION-FLUIDITE §1), ou `null` : ceux que
  /// le serveur a rendus.
  NomsAffiches? _affiche;

  /// Les derniers noms envoyes, pour « Reessayer ».
  NomsAffiches? _essai;
  ActionAnticipee? _action;
  bool _echec = false;

  /// H12 : la demande d'adresse acceptee par le service, tant que la lecture
  /// de l'identite ne la rend pas encore.
  DemandeCourriel? _demande;

  @override
  void dispose() {
    _action?.dispose();
    super.dispose();
  }

  /// Envoie [noms] : affiches tout de suite, remis comme avant si le serveur
  /// refuse ou ne repond pas, avec la phrase d'echec ; aucun message de
  /// succes.
  void _envoyer(NomsAffiches noms) {
    if (_action?.etat == EtatAnticipe.enCours) return;
    final NomsAffiches? avant = _affiche;
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    _action?.dispose();
    final ActionAnticipee action = ActionAnticipee(
      nature: NatureAction.instantanee,
      cle: 'identite:${noms.prenom}:${noms.nom}',
      envoi: (String _) => conteneur
          .read(portIdentiteTitulaireProvider)
          .modifier(prenom: noms.prenom, nom: noms.nom),
      annuler: () {
        if (!mounted) return;
        setState(() {
          _affiche = avant;
          _echec = true;
        });
      },
    );
    _action = action;
    setState(() {
      _affiche = noms;
      _essai = noms;
      _echec = false;
    });
    unawaited(
      action.tenter(
        // Les noms affiches restent : le serveur les a confirmes. Le Compte
        // (en-tete du tuteur, de l'enseignant et du Compte commun, cercle de
        // la barre) relit les siens.
        siConfirme: () {
          conteneur
            ..invalidate(identiteTitulaireProvider)
            ..invalidate(prenomDuCompteProvider)
            ..invalidate(profilEnseignantProvider);
        },
      ),
    );
  }

  Future<void> _ouvrirFeuille(NomsAffiches actuels) =>
      AppBottomSheet.ouvrir<void>(
        context,
        titre: t.compte.tuteur.pageInformations.modifier,
        constructeur: (BuildContext contexte) => FeuilleNoms(
          actuels: actuels,
          onEnregistrer: (NomsAffiches noms) {
            Navigator.of(contexte).pop();
            _envoyer(noms);
          },
        ),
      );

  /// H12 : la feuille de la nouvelle adresse ; [preremplie], l'adresse deja
  /// en attente (« Renvoyer le lien »). La demande acceptee s'ecrit sous
  /// l'adresse ; l'identite est relue (`new_email` de la session).
  Future<void> _ouvrirFeuilleCourriel({
    required String? actuelle,
    String? preremplie,
  }) async {
    final DemandeCourriel? demande =
        await AppBottomSheet.ouvrir<DemandeCourriel>(
          context,
          titre: t.compte.tuteur.pageInformations.changerCourriel,
          constructeur: (BuildContext _) =>
              FeuilleCourriel(actuelle: actuelle, preremplie: preremplie),
        );
    if (demande == null || !mounted) return;
    setState(() => _demande = demande);
    ref.invalidate(identiteTitulaireProvider);
  }

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onRetour = widget.onRetour;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    // EDIT-INFOS-PERSO : « Modifier » se lit sur la capacite servie, jamais
    // sur le role ; absente tant qu'elle n'est pas lue.
    final bool peutModifier =
        ref.watch(peutModifierMonIdentiteProvider).value ?? false;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // H12 : le changement d'adresse n'est propose que si son adaptateur est
    // branche (jamais dans une demonstration ni un test qui ne le fournit pas).
    final bool securiteBranchee =
        ref.watch(portSecuriteCompteProvider) is! SecuriteCompteIndisponible;
    final AsyncValue<MonHorloge?> horloge = ref.watch(monHorlogeProvider);
    final String valeurFuseau = switch (horloge) {
      AsyncValue<MonHorloge?>(hasError: true) =>
        t.compte.tuteur.pageInformations.fuseauAppareil,
      AsyncValue<MonHorloge?>(hasValue: true, :final MonHorloge? value) =>
        switch (value?.moi?.fuseau) {
          final String fuseau when fuseau.trim().isNotEmpty =>
            villeDuFuseauLibelle(fuseau),
          _ => t.compte.tuteur.pageInformations.fuseauAppareil,
        },
      _ => t.compte.tuteur.pageInformations.fuseauIndisponible,
    };
    // Le pays du fuseau du profil, sans appel de plus : la meme lecture.
    final String? fuseauProfil = horloge.value?.moi?.fuseau;
    final bool paysConnu = paysDuFuseau(fuseauProfil) != null;

    return PageShell(
      titre: t.compte.tuteur.pageInformations.titre,
      onRetour:
          onRetour ?? () => retourBureau(context, repli: Routes.tuteurCompte),
      child: ColonneSousPage(
        child: BlocAsynchrone<IdentiteTitulaire>(
          valeur: ref.watch(identiteTitulaireProvider),
          squelette: const Skeleton.liste(lignes: 4),
          onReessayer: () => ref.invalidate(identiteTitulaireProvider),
          construire: (IdentiteTitulaire identite) {
            final NomsAffiches noms =
                _affiche ?? (prenom: identite.prenom, nom: identite.nom);
            // H12 : un compte adulte qui entre par lien recu par courriel
            // change son adresse lui-meme ; Google et une methode inconnue
            // gardent la phrase « avec l'academie ».
            final bool courrielModifiable =
                peutModifier &&
                securiteBranchee &&
                identite.methodeConnexion == MethodeConnexion.lienCourriel;
            final String? enAttente =
                identite.courrielEnAttente ??
                _demandeEncoreAttendue(identite)?.nouvelle;
            final DateTime? demandeLe =
                identite.courrielDemandeLe ??
                (identite.courrielEnAttente == null
                    ? _demandeEncoreAttendue(identite)?.envoyeeLe
                    : null);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GroupeReglages(
                  lignes: <LigneRubrique>[
                    LigneRubrique(
                      icone: AppIcons.profil,
                      libelle: t.compte.tuteur.pageInformations.prenom,
                      valeur: _ou(noms.prenom),
                    ),
                    LigneRubrique(
                      icone: AppIcons.profil,
                      libelle: t.compte.tuteur.pageInformations.nom,
                      valeur: _ou(noms.nom),
                    ),
                    LigneRubrique(
                      icone: AppIcons.dossiers,
                      libelle: t.compte.tuteur.pageInformations.courriel,
                      valeur:
                          identite.courriel ??
                          t.compte.tuteur.identite.courrielAbsent,
                    ),
                    LigneRubrique(
                      icone: AppIcons.historique,
                      libelle: t.compte.tuteur.pageInformations.fuseau,
                      valeur: valeurFuseau,
                    ),
                    if (paysConnu)
                      LigneRubrique(
                        cle: InformationsComptePage.paysKey,
                        icone: AppIcons.langue,
                        libelle: t.compte.tuteur.pageInformations.pays,
                        marque: PaysEnseignant.duFuseau(
                          fuseau: fuseauProfil,
                          style: palette.inkMuted.applyTo(
                            textes.bodyMedium ?? const TextStyle(),
                          ),
                        ),
                      ),
                  ],
                ),
                // H12 : la demande en attente, sur l'objet (sous l'adresse),
                // en une phrase vraie quelle que soit la regle du projet
                // (double confirmation ou non) ; hors ligne, elle reste lue.
                if (enAttente != null) ...<Widget>[
                  Ecart.vMd,
                  Text(
                    key: InformationsComptePage.attenteKey,
                    phraseAttenteCourriel(
                      nouvelle: enAttente,
                      actuelle: identite.courriel,
                      demandeLe: demandeLe,
                    ),
                    style: palette.inkMuted.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
                  ),
                ],
                if (courrielModifiable && !horsLigne) ...<Widget>[
                  Ecart.vSm,
                  if (enAttente != null)
                    LienFleche(
                      key: InformationsComptePage.renvoyerKey,
                      libelle: t.compte.tuteur.pageInformations.renvoyer,
                      onPress: () => unawaited(
                        _ouvrirFeuilleCourriel(
                          actuelle: identite.courriel,
                          preremplie: enAttente,
                        ),
                      ),
                    )
                  else
                    LienFleche(
                      key: InformationsComptePage.changerCourrielKey,
                      libelle: t.compte.tuteur.pageInformations.changerCourriel,
                      onPress: () => unawaited(
                        _ouvrirFeuilleCourriel(actuelle: identite.courriel),
                      ),
                    ),
                ],
                if (peutModifier) ...<Widget>[
                  Ecart.vLg,
                  if (horsLigne)
                    Text(
                      key: InformationsComptePage.horsLigneKey,
                      t.compte.tuteur.pageInformations.horsLigne,
                      style: palette.inkMuted.applyTo(
                        textes.bodyMedium ?? const TextStyle(),
                      ),
                    )
                  else
                    ActionPrincipale(
                      key: InformationsComptePage.modifierKey,
                      libelle: t.compte.tuteur.pageInformations.modifier,
                      niveau: NiveauAction.secondaire,
                      onPress: () => unawaited(_ouvrirFeuille(noms)),
                    ),
                  if (_echec) ...<Widget>[
                    Ecart.vMd,
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        key: InformationsComptePage.echecKey,
                        t.compte.tuteur.pageInformations.echec,
                        style: palette.inkAlert.applyTo(
                          textes.bodyMedium ?? const TextStyle(),
                        ),
                      ),
                    ),
                    if (!horsLigne && _essai != null)
                      LienFleche(
                        key: InformationsComptePage.reessayerKey,
                        libelle: t.commun.reessayer,
                        onPress: () => _envoyer(_essai!),
                      ),
                  ],
                ],
                // H12 : « se change avec l'academie » n'est plus dit a qui
                // change son adresse lui-meme.
                if (!courrielModifiable) ...<Widget>[
                  Ecart.vLg,
                  Text(
                    peutModifier
                        ? t.compte.tuteur.pageInformations.noteModifiable
                        : t.compte.tuteur.pageInformations.note,
                    style: palette.inkMuted.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// La demande acceptee ici, tant que l'adresse du compte n'est pas deja
  /// devenue la nouvelle (confirmee entre-temps).
  DemandeCourriel? _demandeEncoreAttendue(IdentiteTitulaire identite) {
    final DemandeCourriel? demande = _demande;
    if (demande == null) return null;
    final String actuelle = identite.courriel?.trim().toLowerCase() ?? '';
    return demande.nouvelle.trim().toLowerCase() == actuelle ? null : demande;
  }

  static String _ou(String valeur) =>
      valeur.trim().isEmpty ? t.compte.nonDisponible : valeur.trim();
}

/// H12 : la phrase de la demande d'adresse en attente, vraie que le projet
/// exige la double confirmation ou non : le lien part a [nouvelle] (et peut
/// partir aussi a [actuelle]) ; jusqu'a la confirmation, [actuelle] reste
/// l'adresse du compte. Chaque adresse est isolee dans son sens de lecture
/// (une adresse latine dans une phrase arabe). Pure.
String phraseAttenteCourriel({
  required String nouvelle,
  required String? actuelle,
  DateTime? demandeLe,
}) {
  final String n = isolerSens(nouvelle.trim());
  final String envoi = demandeLe == null
      ? t.compte.tuteur.pageInformations.attente(nouvelle: n)
      : t.compte.tuteur.pageInformations.attenteLe(
          nouvelle: n,
          date: dateLongue(demandeLe),
        );
  final String a = actuelle?.trim() ?? '';
  if (a.isEmpty) return envoi;
  final String ancienne = isolerSens(a);
  return '$envoi '
      '${t.compte.tuteur.pageInformations.attenteDouble(actuelle: ancienne)} '
      '${t.compte.tuteur.pageInformations.attenteActuelle(actuelle: ancienne)}';
}

/// La feuille « Modifier mes informations » : le prenom et le nom, rien
/// d'autre (l'adresse de connexion a sa feuille, [FeuilleCourriel]).
class FeuilleNoms extends StatefulWidget {
  /// Cree la feuille.
  const FeuilleNoms({
    required this.actuels,
    required this.onEnregistrer,
    super.key,
  });

  /// Les noms affiches a l'ouverture.
  final NomsAffiches actuels;

  /// Rend les noms rognes, seulement s'ils peuvent partir et ont change.
  final ValueChanged<NomsAffiches> onEnregistrer;

  @override
  State<FeuilleNoms> createState() => _FeuilleNomsState();
}

class _FeuilleNomsState extends State<FeuilleNoms> {
  late final TextEditingController _prenom = TextEditingController(
    text: widget.actuels.prenom,
  );
  late final TextEditingController _nom = TextEditingController(
    text: widget.actuels.nom,
  );
  bool _tente = false;

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    super.dispose();
  }

  String? _message(DefautNom? defaut, String vide) => switch (defaut) {
    null => null,
    DefautNom.vide => vide,
    DefautNom.tropLong => t.compte.tuteur.pageInformations.tropLong,
  };

  void _enregistrer() {
    if (defautNom(_prenom.text) != null || defautNom(_nom.text) != null) {
      setState(() => _tente = true);
      return;
    }
    final NomsAffiches noms = (
      prenom: _prenom.text.trim(),
      nom: _nom.text.trim(),
    );
    // Rien n'a change : la feuille se ferme, rien ne part (garde-cap,
    // 12/11/2026).
    if (noms.prenom == widget.actuels.prenom.trim() &&
        noms.nom == widget.actuels.nom.trim()) {
      Navigator.of(context).pop();
      return;
    }
    widget.onEnregistrer(noms);
  }

  @override
  Widget build(BuildContext context) {
    final String? erreurPrenom = _tente
        ? _message(
            defautNom(_prenom.text),
            t.compte.tuteur.pageInformations.prenomVide,
          )
        : null;
    final String? erreurNom = _tente
        ? _message(
            defautNom(_nom.text),
            t.compte.tuteur.pageInformations.nomVide,
          )
        : null;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ChampEtiquete(
            libelle: t.compte.tuteur.pageInformations.prenom,
            controller: _prenom,
            cleChamp: InformationsComptePage.champPrenomKey,
            erreur: erreurPrenom,
            obligatoire: true,
            textCapitalization: TextCapitalization.words,
            remplissage: const <String>[AutofillHints.givenName],
            actionClavier: TextInputAction.next,
            onChanged: (String _) {
              if (_tente) setState(() {});
            },
          ),
          Ecart.vMd,
          ChampEtiquete(
            libelle: t.compte.tuteur.pageInformations.nom,
            controller: _nom,
            cleChamp: InformationsComptePage.champNomKey,
            erreur: erreurNom,
            obligatoire: true,
            textCapitalization: TextCapitalization.words,
            remplissage: const <String>[AutofillHints.familyName],
            actionClavier: TextInputAction.done,
            onSubmitted: (String _) => _enregistrer(),
            onChanged: (String _) {
              if (_tente) setState(() {});
            },
          ),
          Ecart.vLg,
          ActionPrincipale(
            key: InformationsComptePage.enregistrerKey,
            libelle: t.compte.tuteur.pageInformations.enregistrer,
            onPress: _enregistrer,
          ),
        ],
      ),
    );
  }
}

/// H12 : la feuille « Changer d'adresse de connexion ».
///
/// Une phrase dit ce qui va se passer avant le geste (K-58) ; la nouvelle
/// adresse est saisie (rien a deduire ni a choisir) ; « Envoyer le lien de
/// confirmation » attend la reponse du service (action sensible : le compte,
/// DECISION-FLUIDITE §2), ne part qu'une fois, et se ferme sur la demande
/// acceptee. Un refus se lit dans la feuille, en une phrase par cause (K-59) ;
/// rien n'est ecrit sur le compte.
class FeuilleCourriel extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCourriel({required this.actuelle, super.key, this.preremplie});

  /// L'adresse actuelle du compte, ou `null` si elle n'est pas lue.
  final String? actuelle;

  /// L'adresse deja en attente (« Renvoyer le lien »), ou `null`.
  final String? preremplie;

  @override
  ConsumerState<FeuilleCourriel> createState() => _FeuilleCourrielState();
}

class _FeuilleCourrielState extends ConsumerState<FeuilleCourriel> {
  late final TextEditingController _courriel = TextEditingController(
    text: widget.preremplie ?? '',
  );
  bool _tente = false;
  bool _envoi = false;
  RefusCourriel? _refus;

  @override
  void dispose() {
    _courriel.dispose();
    super.dispose();
  }

  String? _erreurSaisie() {
    if (!_tente) return null;
    return switch (defautCourriel(_courriel.text, actuelle: widget.actuelle)) {
      null => null,
      DefautCourriel.vide => t.compte.tuteur.pageInformations.courrielVide,
      DefautCourriel.forme => t.compte.tuteur.pageInformations.courrielForme,
      DefautCourriel.identique =>
        t.compte.tuteur.pageInformations.courrielIdentique,
    };
  }

  Future<void> _envoyer() async {
    if (_envoi) return;
    if (defautCourriel(_courriel.text, actuelle: widget.actuelle) != null) {
      setState(() => _tente = true);
      return;
    }
    final PortSecuriteCompte port = ref.read(portSecuriteCompteProvider);
    setState(() {
      _envoi = true;
      _refus = null;
    });
    try {
      final DemandeCourriel demande = await port.demanderChangementCourriel(
        _courriel.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(demande);
    } on ChangementCourrielRefuse catch (refus) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _refus = refus.raison;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _refus = RefusCourriel.autre;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final RefusCourriel? refus = _refus;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            t.compte.tuteur.pageInformations.courrielIntro,
            style: textes.bodyMedium,
          ),
          Ecart.vLg,
          ChampEtiquete(
            libelle: t.compte.tuteur.pageInformations.nouveauCourriel,
            controller: _courriel,
            cleChamp: InformationsComptePage.champCourrielKey,
            erreur: _erreurSaisie(),
            obligatoire: true,
            keyboardType: TextInputType.emailAddress,
            autocorrection: false,
            directionTexte: TextDirection.ltr,
            remplissage: const <String>[AutofillHints.email],
            actionClavier: TextInputAction.done,
            onSubmitted: (String _) => unawaited(_envoyer()),
            onChanged: (String _) {
              if (_tente || _refus != null) {
                setState(() => _refus = null);
              }
            },
          ),
          if (refus != null) ...<Widget>[
            Ecart.vMd,
            Semantics(
              liveRegion: true,
              child: Text(
                key: InformationsComptePage.refusCourrielKey,
                phraseRefusCourriel(refus),
                style: palette.inkAlert.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
          ],
          Ecart.vLg,
          ActionPrincipale(
            key: InformationsComptePage.envoyerLienKey,
            libelle: t.compte.tuteur.pageInformations.envoyerLien,
            enCours: _envoi,
            onPress: () => unawaited(_envoyer()),
          ),
        ],
      ),
    );
  }
}

/// H12 : la phrase d'un refus du changement d'adresse, une par cause. Pure.
String phraseRefusCourriel(RefusCourriel refus) => switch (refus) {
  RefusCourriel.dejaUtilisee =>
    t.compte.tuteur.pageInformations.refusDejaUtilisee,
  RefusCourriel.tropDeDemandes =>
    t.compte.tuteur.pageInformations.refusTropDeDemandes,
  RefusCourriel.invalide => t.compte.tuteur.pageInformations.refusInvalide,
  RefusCourriel.autre => t.compte.tuteur.pageInformations.refusAutre,
};
