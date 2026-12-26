import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/capacites/port_mes_donnees.dart';
import '../../core/finance/format_montant.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_telechargement/port_enregistrement_fichier.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import 'carte_rubriques.dart';

/// La demande de suppression en cours et ce qui reste du, lus au serveur
/// (`ma_situation_suppression`). Relu a chaque ouverture de l'ecran.
///
/// Un refus ou une capacite absente ne se relance pas : le Compte de la
/// direction et de l'eleve mineur pose la question pour masquer la rubrique, le
/// serveur repond 403, et la relance par defaut de Riverpod 3 refaisait l'appel
/// dix fois en quarante secondes. Les autres echecs (reseau) gardent la relance
/// par defaut.
final FutureProvider<SituationSuppression> situationSuppressionProvider =
    FutureProvider.autoDispose<SituationSuppression>(
      (Ref ref) => ref.watch(portMesDonneesProvider).situation(),
      retry: relanceSituationSuppression,
    );

/// La relance de [situationSuppressionProvider] : aucune sur un refus ou une
/// capacite absente, celle de Riverpod sinon. Pure, testee.
Duration? relanceSituationSuppression(int essai, Object erreur) =>
    erreur is PermissionInsuffisante || erreur is CapaciteIndisponible
    ? null
    : ProviderContainer.defaultRetry(essai, erreur);

/// Vrai quand « Mes donnees » existe pour cette personne : la source repond,
/// ou echoue pour une autre raison qu'une capacite absente ou un refus. C'est
/// la capacite rendue par le port qui decide, jamais le role.
final Provider<bool> mesDonneesDisponiblesProvider = Provider.autoDispose<bool>(
  (Ref ref) {
    final AsyncValue<SituationSuppression> lecture = ref.watch(
      situationSuppressionProvider,
    );
    if (lecture.hasValue) return true;
    final Object? erreur = lecture.hasError ? lecture.error : null;
    return lecture.hasError &&
        erreur is! CapaciteIndisponible &&
        erreur is! PermissionInsuffisante;
  },
);

/// La longueur maximale du motif (le serveur refuse au-dela).
const int motifLongueurMax = 500;

/// Ce qu'est devenue la demande de suppression, dit en haut de l'ecran.
enum RetourDemande {
  /// La demande est enregistree.
  envoyee,

  /// La demande est annulee.
  annulee,

  /// L'action n'a pas abouti : la situation relue le confirme.
  echec,

  /// Pas de reseau : rien n'est parti.
  horsLigne,

  /// Le serveur refuse ce compte.
  refuse,
}

/// La rubrique « Mes donnees » du Compte.
///
/// Elle n'apparait que si le port repond : c'est la capacite rendue par la
/// source qui decide, jamais le role (un widget ne lit pas un role). Un serveur
/// sans la fonction, ou qui refuse ce compte, ne montre rien : aucun lien mort.
class RubriqueMesDonnees extends ConsumerWidget {
  /// Cree la rubrique. [onOuvrir] ouvre l'ecran.
  const RubriqueMesDonnees({required this.onOuvrir, super.key});

  /// La cle de la ligne.
  static const Key ligneKey = ValueKey<String>('rubrique-mes-donnees');

  /// Ouvre « Mes donnees ».
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(mesDonneesDisponiblesProvider)) {
      return const SizedBox.shrink();
    }
    final d = t.compte.donnees;
    return Column(
      key: ligneKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Ecart.vSection,
        GroupeReglages(
          titre: d.titre,
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.dossiers,
              libelle: d.ligne,
              legende: d.ligneDetail,
              onPress: onOuvrir,
            ),
          ],
        ),
      ],
    );
  }
}

/// « Mes donnees » : telecharger une copie de ses donnees, demander la
/// suppression de son compte. Ouvert depuis le Compte (tuteur, eleve adulte,
/// enseignant) ; le serveur borne la copie a la personne et, pour un tuteur,
/// a son foyer.
class MesDonneesPage extends ConsumerStatefulWidget {
  /// Cree la page. [onRetour] : le retour de l'en-tete ; par defaut, la page
  /// precedente, sinon le Compte.
  const MesDonneesPage({super.key, this.onRetour});

  /// Le bouton plein : telecharger la copie.
  static const Key actionKey = ValueKey<String>('mes-donnees-telecharger');

  /// Le lien qui demande la suppression.
  static const Key demanderKey = ValueKey<String>('mes-donnees-demander');

  /// Le lien qui annule la demande.
  static const Key annulerKey = ValueKey<String>('mes-donnees-annuler');

  /// Le lien qui verifie une demande restee sans reponse.
  static const Key verifierKey = ValueKey<String>('mes-donnees-verifier');

  /// Le champ du motif.
  static const Key motifKey = ValueKey<String>('mes-donnees-motif');

  /// La ligne « aucune demande en cours ».
  static const Key aucuneDemandeKey = ValueKey<String>(
    'mes-donnees-aucune-demande',
  );

  /// Le retour de l'en-tete.
  final VoidCallback? onRetour;

  @override
  ConsumerState<MesDonneesPage> createState() => _MesDonneesPageState();
}

class _MesDonneesPageState extends ConsumerState<MesDonneesPage> {
  final TextEditingController _motif = TextEditingController();
  bool _copieEnCours = false;
  bool _demandeEnCours = false;

  /// La demande telle que l'academie vient de la confirmer (`null` : annulee),
  /// tant que la situation n'est pas relue.
  ({DemandeSuppression? demande})? _confirmee;

  /// Ce que la personne a demande, quand la reponse s'est perdue : c'est
  /// peut-etre fait. La page relit la situation avant de le dire, et ne montre
  /// plus l'ancienne d'ici la.
  RetourDemande? _sansReponse;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  /// Pris avant une attente : le geste va au bout, et son resultat se dit, meme si
  /// la page est quittee.
  ProviderContainer get _portee =>
      ProviderScope.containerOf(context, listen: false);

  static bool _horsLigne(ProviderContainer portee) =>
      portee.read(horsLigneProvider).value ?? false;

  Future<void> _telecharger() async {
    if (_copieEnCours) return;
    final c = t.compte.donnees.copie;
    final ProviderContainer portee = _portee;
    final AvisEphemereControleur avis = portee.read(
      avisEphemereProvider.notifier,
    )..nouvelEssai();
    setState(() => _copieEnCours = true);
    try {
      final CopieDonnees copie = await portee
          .read(portMesDonneesProvider)
          .exporter();
      final String? destination = await portee
          .read(portEnregistrementFichierProvider)
          .enregistrerCopie(
            octets: copie.octets,
            nomFichierPropose: copie.nomFichier,
            typeMime: 'application/json',
          );
      // Une annulation n'est pas une erreur : aucun message.
      if (destination != null) avis.reussite(c.reussi);
    } on PermissionInsuffisante {
      avis.echec(c.refuse);
    } on Object {
      avis.echec(_horsLigne(portee) ? c.horsLigne : c.echec);
    }
    if (mounted) setState(() => _copieEnCours = false);
  }

  Future<void> _demander(SituationSuppression situation) async {
    if (_demandeEnCours) return;
    final d = t.compte.donnees.suppression;
    final bool confirme = await ConfirmDestructive.demander(
      context,
      question: d.confirmerQuestion,
      consequence: d.confirmerConsequence(n: situation.delaiJours),
      libelleConfirmer: d.confirmerAction,
      libelleAnnuler: d.confirmerRester,
    );
    if (!confirme || !mounted) return;
    final String brut = _motif.text.trim();
    final String? motif = brut.isEmpty
        ? null
        : (brut.length > motifLongueurMax
              ? brut.substring(0, motifLongueurMax)
              : brut);
    await _agir(
      (PortMesDonnees port) => port.demander(motif: motif),
      RetourDemande.envoyee,
    );
  }

  Future<void> _annuler() => _agir((PortMesDonnees port) async {
    await port.annuler();
    return null;
  }, RetourDemande.annulee);

  /// [action] rend la demande telle que l'academie la confirme, `null` une fois
  /// annulee.
  Future<void> _agir(
    Future<DemandeSuppression?> Function(PortMesDonnees port) action,
    RetourDemande voulu,
  ) async {
    if (_demandeEnCours) return;
    final ProviderContainer portee = _portee;
    final AvisEphemereControleur avis = portee.read(
      avisEphemereProvider.notifier,
    )..nouvelEssai();
    if (_horsLigne(portee)) {
      _rendre(avis, RetourDemande.horsLigne);
      return;
    }
    setState(() => _demandeEnCours = true);
    ({DemandeSuppression? demande})? confirmee;
    RetourDemande? retour;
    try {
      confirmee = (demande: await action(portee.read(portMesDonneesProvider)));
      retour = voulu;
    } on PermissionInsuffisante {
      retour = RetourDemande.refuse;
    } on Object {
      // La reponse s'est perdue : c'est peut-etre fait.
    }
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final RetourDemande? rendu = retour;
    if (mounted) {
      setState(() {
        _demandeEnCours = false;
        _sansReponse = rendu == null ? voulu : null;
        _confirmee = confirmee ?? _confirmee;
      });
    }
    if (rendu != null) {
      _rendre(avis, rendu);
    } else if (!mounted) {
      avis.echec(t.compte.donnees.suppression.sansReponse);
    }
    if (rendu != RetourDemande.refuse) {
      portee.invalidate(situationSuppressionProvider);
    }
  }

  /// Dit en haut de l'ecran ce qu'est devenue la demande.
  void _rendre(AvisEphemereControleur avis, RetourDemande retour) {
    if (mounted && retour == RetourDemande.envoyee) _motif.clear();
    final s = t.compte.donnees.suppression;
    switch (retour) {
      case RetourDemande.envoyee:
        avis.reussite(s.demandeEnvoyee);
      case RetourDemande.annulee:
        avis.reussite(s.demandeAnnulee);
      case RetourDemande.echec:
        avis.echec(s.echec);
      case RetourDemande.horsLigne:
        avis.echec(s.horsLigne);
      case RetourDemande.refuse:
        avis.echec(s.refuse);
    }
  }

  /// Relit la situation d'une demande restee sans reponse.
  void _verifier() {
    if (_sansReponse != null) ref.invalidate(situationSuppressionProvider);
  }

  /// La situation relue fait foi : elle remplace celle que la page gardait, et dit
  /// si la demande restee sans reponse a abouti.
  void _conclure(AsyncValue<SituationSuppression> lue) {
    if (lue.isLoading || lue.hasError) return;
    final RetourDemande? voulu = _sansReponse;
    if (voulu == null && _confirmee == null) return;
    setState(() {
      _sansReponse = null;
      _confirmee = null;
    });
    if (voulu == null) return;
    final bool enCours = lue.requireValue.demande != null;
    _rendre(
      ref.read(avisEphemereProvider.notifier),
      enCours == (voulu == RetourDemande.envoyee) ? voulu : RetourDemande.echec,
    );
  }

  void _retour() {
    final VoidCallback? surMesure = widget.onRetour;
    if (surMesure != null) {
      surMesure();
      return;
    }
    // H19-G (famille S2-03) : le retour commun.
    retourBureau(context, repli: Routes.compte);
  }

  @override
  Widget build(BuildContext context) {
    final d = t.compte.donnees;
    final AsyncValue<SituationSuppression> lecture = ref.watch(
      situationSuppressionProvider,
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    ref
      ..listen(
        situationSuppressionProvider,
        (_, AsyncValue<SituationSuppression> lue) => _conclure(lue),
      )
      ..listen(horsLigneProvider, (_, AsyncValue<bool> reseau) {
        if (reseau.value == false) _verifier();
      });

    return PageShell(
      titre: d.titre,
      sousTitre: d.sousTitre,
      onRetour: _retour,
      actions: ActionPrincipale(
        key: MesDonneesPage.actionKey,
        libelle: d.copie.action,
        enCours: _copieEnCours,
        onPress: () => unawaited(_telecharger()),
      ),
      child: ColonneSousPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const _CarteCopie(),
            Ecart.vLg,
            AppCard(
              child: _sansReponse != null
                  ? _SansReponse(
                      enCours: lecture.isLoading,
                      onVerifier: _verifier,
                    )
                  : BlocAsynchrone<SituationSuppression>(
                      valeur: lecture,
                      squelette: const Skeleton.liste(lignes: 3),
                      onReessayer: () =>
                          ref.invalidate(situationSuppressionProvider),
                      erreurVersEtat: (Object erreur, VoidCallback? reessayer) {
                        if (erreur is PermissionInsuffisante) {
                          return _Alerte(d.suppression.refuse);
                        }
                        return horsLigne && erreur is! CapaciteIndisponible
                            ? EtatSysteme.sansDonnees(
                                quoi: t.sansDonnees.mesDonnees,
                                onAction: reessayer,
                              )
                            : null;
                      },
                      construire: (SituationSuppression s) {
                        final ({DemandeSuppression? demande})? confirmee =
                            _confirmee;
                        return _CarteSuppression(
                          situation: confirmee == null
                              ? s
                              : s.avecDemande(confirmee.demande),
                          motif: _motif,
                          enCours: _demandeEnCours,
                          onDemander: () => unawaited(_demander(s)),
                          onAnnuler: () => unawaited(_annuler()),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Le titre d'une carte de la page.
class _Titre extends StatelessWidget {
  const _Titre(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(texte, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// Ce que la carte dit a la place de son contenu, lu par le lecteur d'ecran des
/// qu'il apparait.
class _Alerte extends StatelessWidget {
  const _Alerte(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      texte,
      style: AppPalette.of(context).inkAlert
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  );
}

class _CarteCopie extends StatelessWidget {
  const _CarteCopie();

  @override
  Widget build(BuildContext context) {
    final c = t.compte.donnees.copie;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle attenue = palette.inkMuted.applyTo(
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Titre(c.titre),
          Ecart.vSm,
          Text(c.intro),
          Ecart.vSm,
          Text(c.exclus, style: attenue),
        ],
      ),
    );
  }
}

/// Une demande restee sans reponse : ni « en cours », ni « aucune », la page ne
/// le sait pas encore ; un seul geste, verifier.
class _SansReponse extends StatelessWidget {
  const _SansReponse({required this.enCours, required this.onVerifier});

  final bool enCours;
  final VoidCallback onVerifier;

  @override
  Widget build(BuildContext context) {
    final s = t.compte.donnees.suppression;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Titre(s.titre),
        Ecart.vSm,
        _Alerte(s.sansReponse),
        Ecart.vLg,
        LienFleche(
          key: MesDonneesPage.verifierKey,
          libelle: s.verifier,
          enCours: enCours,
          onPress: onVerifier,
        ),
      ],
    );
  }
}

class _CarteSuppression extends StatelessWidget {
  const _CarteSuppression({
    required this.situation,
    required this.motif,
    required this.enCours,
    required this.onDemander,
    required this.onAnnuler,
  });

  final SituationSuppression situation;
  final TextEditingController motif;
  final bool enCours;
  final VoidCallback onDemander;
  final VoidCallback onAnnuler;

  @override
  Widget build(BuildContext context) {
    final s = t.compte.donnees.suppression;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final DemandeSuppression? demande = situation.demande;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Titre(s.titre),
        Ecart.vSm,
        Text(s.intro(n: situation.delaiJours)),
        Ecart.vSm,
        Text(s.effacement, style: attenue),
        Ecart.vSm,
        Text(s.conservation, style: attenue),
        // Ce qui reste n'empeche pas la demande : l'ecran le dit avant.
        if (situation.soldeDu) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            // La version des magasins ne montre aucun montant.
            titre: VersionMagasin.active
                ? t.magasin.suppression.suiteTitre
                : s.soldeTitre,
            message: VersionMagasin.active
                ? t.magasin.suppression.suiteDetail
                : s.soldeDetail(
                    montant: enchainer(
                      situation.montantsDus.map<String>(formaterMontant),
                      ' · ',
                    ),
                  ),
          ),
        ],
        if (situation.seancesAVenir > 0) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            titre: s.seancesTitre,
            message: s.seancesDetail(n: situation.seancesAVenir),
          ),
        ],
        Ecart.vLg,
        if (demande != null) ...<Widget>[
          Text(s.enCoursTitre, style: textes.titleSmall),
          Ecart.vSm,
          Text(
            s.enCoursDetail(
              demandee: dateDeLAppareil(demande.demandeeLe),
              echeance: dateDeLAppareil(demande.echeanceLe),
            ),
          ),
          Ecart.vLg,
          LienFleche(
            key: MesDonneesPage.annulerKey,
            libelle: s.annuler,
            // La demande attend le serveur (compte, sensible) : l'anneau a la
            // place de la fleche, aucun second envoi.
            enCours: enCours,
            onPress: onAnnuler,
          ),
        ] else ...<Widget>[
          Text(s.aucuneDemande, key: MesDonneesPage.aucuneDemandeKey),
          Ecart.vLg,
          ChampEtiquete(
            key: MesDonneesPage.motifKey,
            libelle: s.motifLibelle,
            aide: s.motifAide,
            controller: motif,
            maxLines: 3,
          ),
          Ecart.vLg,
          LienFleche(
            key: MesDonneesPage.demanderKey,
            libelle: s.demander,
            // La demande attend le serveur (compte, sensible) : l'anneau a la
            // place de la fleche, aucun second envoi.
            enCours: enCours,
            onPress: onDemander,
          ),
        ],
      ],
    );
  }
}
