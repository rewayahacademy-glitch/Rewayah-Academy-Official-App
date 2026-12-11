// QUESTIONNAIRE-FIN (directeur, 04/11/2026) : le dernier ecran du
// questionnaire, DANS le questionnaire (meme habillage, barre au bout).
//
// Le directeur a cru plusieurs fois que son inscription avait echoue : a la
// fin des questions, la page passait a la connexion (`/connexion?mode=creer`),
// avec ses onglets, son bouton eleve et un autre habillage. Ici, une phrase
// dit que les reponses sont gardees, puis l'ecran ne demande que l'acces :
// l'adresse electronique et « Recevoir le lien », ou Google. Pas d'onglets,
// pas de bouton eleve ; seulement les liens legaux en pied. L'ecran « lien
// envoye » reste dans le meme habillage.
//
// L'envoi est celui de la connexion (meme service, meme controle anti-robot,
// memes phrases d'echec) : les reponses du questionnaire restent dans le
// brouillon de l'appareil, et l'inscription les reprend au retour du lien,
// comme avant.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../../core/auth/anti_robot.dart';
import '../../../core/auth/navigateur_integre.dart';
import '../../../core/auth/service_auth.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/marque/logo_google.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/vivant/entree/gestes_praxis.dart' show Geste;
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/controle_anti_robot.dart';
import '../../../core/widgets/proposition_courriel.dart';
import '../../connexion/coquille_entree.dart';
import '../../connexion/recuperation_page.dart'
    show estInscriptionFermee, issueEchecEnvoi, phraseEchecEnvoi;
import '../../connexion/saisie_code_courriel.dart';
import '../../juridique/textes_juridiques.dart';
import '../brouillon_persistant.dart' show persistanceBrouillonProvider;
import 'coquille_onboarding.dart';
import 'envoi_garde.dart';
import 'questionnaire_inscription.dart' show Chapitre;

/// Le dernier ecran du questionnaire : l'acces (lien par courriel, ou Google).
class EcranAccesQuestionnaire extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  const EcranAccesQuestionnaire({required this.onRetour, super.key});

  /// Revient a la derniere question.
  final VoidCallback? onRetour;

  /// La cle de l'ecran.
  static const Key cle = ValueKey<String>('questionnaire-acces');

  /// La cle du bandeau « Restez sur cette page » (navigateur integre).
  static const Key cleIntegreAvant = ValueKey<String>(
    'questionnaire-acces-integre-avant',
  );

  /// La cle du bandeau « Saisissez le code ici » (navigateur integre).
  static const Key cleIntegreApres = ValueKey<String>(
    'questionnaire-acces-integre-apres',
  );

  @override
  ConsumerState<EcranAccesQuestionnaire> createState() =>
      _EcranAccesQuestionnaireState();
}

class _EcranAccesQuestionnaireState
    extends ConsumerState<EcranAccesQuestionnaire> {
  final TextEditingController _courriel = TextEditingController();
  late final ControleurAntiRobot _controle;
  bool _envoi = false;

  /// Vrai pendant la connexion avec Google (DECISION-FLUIDITE : une
  /// connexion est sensible, son attente est animee dans le bouton).
  bool _googleEnCours = false;
  bool _envoye = false;
  String? _erreur;
  bool _renvoi = false;
  bool _renvoye = false;
  String? _erreurRenvoi;

  @override
  void initState() {
    super.initState();
    // Revue du pilote (04/12, point 2) : un envoi de moins d'une heure, garde
    // sur l'appareil, rouvre l'etat « envoye » et son champ du code apres un
    // rechargement de l'onglet.
    if (ref.read(persistanceBrouillonProvider)) {
      final String? retenu = envoiQuestionnaireRetenu();
      if (retenu != null) {
        _courriel.text = retenu;
        _envoye = true;
      }
    }
    // Lu ici, pas paresseusement : `dispose` ne doit pas toucher `ref`.
    _controle = ref.read(fabriqueControleurAntiRobotProvider)();
  }

  @override
  void dispose() {
    _courriel.dispose();
    _controle.dispose();
    super.dispose();
  }

  String? get _cleControle => ref.read(cleTurnstileProvider).value;

  /// Le jeton du controle. Nul et vrai : aucun controle pose.
  Future<({String? jeton, bool ok})> _jetonControle() async {
    if (_cleControle == null) return (jeton: null, ok: true);
    final String? jeton = await _controle.jetonPourEnvoi();
    return (jeton: jeton, ok: jeton != null);
  }

  void _apresEnvoi() {
    if (_cleControle != null) _controle.apresEnvoi();
  }

  Future<void> _envoyerLien() async {
    if (!courrielPlausible(_courriel.text)) {
      setState(() => _erreur = t.connexion.erreurCourriel);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final ({String? jeton, bool ok}) controle = await _jetonControle();
      if (!controle.ok) {
        if (mounted) setState(() => _erreur = t.connexion.controle.erreur);
        return;
      }
      await ref
          .read(serviceAuthProvider)
          .envoyerLienCourriel(_courriel.text, jetonControle: controle.jeton);
      if (ref.read(persistanceBrouillonProvider)) {
        retenirEnvoiQuestionnaire(_courriel.text);
      }
      if (mounted) {
        setState(() {
          _envoye = true;
          _renvoye = false;
          _erreurRenvoi = null;
        });
      }
    } on Object catch (erreur) {
      if (mounted) {
        setState(() => _erreur = phraseEchecEnvoi(issueEchecEnvoi(erreur)));
      }
    } finally {
      _apresEnvoi();
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _renvoyerLien() async {
    if (_renvoi) return;
    setState(() {
      _renvoi = true;
      _erreurRenvoi = null;
    });
    try {
      final ({String? jeton, bool ok}) controle = await _jetonControle();
      if (!controle.ok) {
        if (mounted) {
          setState(() => _erreurRenvoi = t.connexion.controle.erreur);
        }
        return;
      }
      await ref
          .read(serviceAuthProvider)
          .envoyerLienCourriel(_courriel.text, jetonControle: controle.jeton);
      if (ref.read(persistanceBrouillonProvider)) {
        retenirEnvoiQuestionnaire(_courriel.text);
      }
      if (mounted) setState(() => _renvoye = true);
    } on Object catch (erreur) {
      if (mounted) {
        setState(
          () => _erreurRenvoi = phraseEchecEnvoi(issueEchecEnvoi(erreur)),
        );
      }
    } finally {
      _apresEnvoi();
      if (mounted) setState(() => _renvoi = false);
    }
  }

  Future<void> _google() async {
    if (_googleEnCours) return;
    setState(() {
      _erreur = null;
      _googleEnCours = true;
    });
    try {
      await ref.read(serviceAuthProvider).connexionGoogle();
    } on AuthException catch (erreur) {
      // Le message du fournisseur se montre, il ne se resume pas.
      if (mounted) {
        setState(
          () => _erreur =
              estInscriptionFermee(code: erreur.code, message: erreur.message)
              ? t.connexion.inscriptionFermee
              : erreur.message,
        );
      }
    } on Object {
      if (mounted) setState(() => _erreur = t.connexion.erreurEnvoi);
    } finally {
      // Sur le web, la page part vers Google et ne revient pas ici ; ailleurs,
      // ou en echec, le bouton redevient pressable.
      if (mounted) setState(() => _googleEnCours = false);
    }
  }

  void _versRecuperation() {
    final String courriel = _courriel.text.trim();
    GoRouter.of(context).go(
      Routes.connexionRecuperation,
      extra: courriel.isEmpty ? null : courriel,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? cle = ref.watch(cleTurnstileProvider).value;
    Widget? controle(bool enCours) => cle == null
        ? null
        : ControleAntiRobot(
            cle: cle,
            controleur: _controle,
            envoiEnCours: enCours,
          );
    final a = t.onboarding.acces;
    final e = t.onboarding.envoye;
    // INSCRIPTION-FACEBOOK (directeur, 04/12/2026 ; R49 b) : dans le
    // navigateur de Facebook ou d'Instagram, le lien du message s'ouvre dans
    // un autre navigateur, sans les reponses ; le code se saisit ici.
    final bool integre = ref.watch(navigateurIntegreProvider);
    final bool bureau =
        MediaQuery.sizeOf(context).width /
            MediaQuery.textScalerOf(context).scale(1) >=
        seuilDeuxColonnesOnboarding;
    // ONBOARDING-PRAXIS : l'habillage de l'onboarding, chapitre « Votre
    // demande » (l'acces est son deuxieme ecran, le lien envoye le troisieme).
    return KeyedSubtree(
      key: EcranAccesQuestionnaire.cle,
      child: CoquilleOnboarding(
        chapitre: Chapitre.demande,
        remplissage: <double>[1, 1, 1, if (_envoye) 2 / 5 else 1 / 5],
        onRetour: _envoye ? null : widget.onRetour,
        grand: _envoye,
        expression: _envoye
            ? ExpressionPraxis.sourire
            : ExpressionPraxis.attente,
        // Le lien parti : il l'envoie (directeur, 22/11 : les gestes).
        geste: _envoye ? Geste.envoie : Geste.aucun,
        phrase: _envoye
            ? (integre ? t.connexion.integre.envoyeDit : e.dit)
            : (integre ? t.connexion.integre.accesDit : a.dit),
        titre: _envoye ? e.titre : a.titre,
        sousTitre: _envoye ? null : a.sous,
        corps: <Widget>[
          if (_envoye)
            _envoyeContenu(context, bureau, controle(_renvoi), integre: integre)
          else
            _saisie(context, bureau, controle(_envoi), integre: integre),
          Ecart.vXxl,
          LiensPied(
            liens: <Widget>[
              LienPied(
                libelle: t.juridique.titre,
                onPress: () => GoRouter.of(context).push(Routes.juridique),
              ),
              LienPied(
                cle: const ValueKey<String>('questionnaire-confidentialite'),
                libelle: t.juridique.confidentialite.titre,
                onPress: () =>
                    GoRouter.of(context)
                        .push(TexteJuridique.confidentialite.chemin),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _saisie(
    BuildContext context,
    bool bureau,
    Widget? controle, {
    required bool integre,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      if (integre) ...<Widget>[
        BandeauAttention(
          key: EcranAccesQuestionnaire.cleIntegreAvant,
          titre: t.connexion.integre.avantTitre,
          message: t.connexion.integre.avantPhrase,
        ),
        Ecart.vLg,
      ],
      ChampEntree(
        cle: 'questionnaire-acces-courriel',
        // Directeur, 08/11/2026 : la marque des champs obligatoires.
        obligatoire: true,
        etiquette: t.connexion.courriel,
        indice: t.connexion.courrielIndice,
        controleur: _courriel,
        erreur: _erreur,
        onChanged: () => setState(() {}),
        onSoumettre: () => unawaited(_envoyerLien()),
        clavier: TextInputType.emailAddress,
        autofill: const <String>[AutofillHints.email],
      ),
      // PE-A8 (retours terrain R25) : « Vouliez-vous dire gmail.com ? ».
      PropositionCourriel(
        controleur: _courriel,
        onAccepte: () => setState(() {}),
      ),
      Ecart.vSm,
      // Dans Facebook ou Instagram, le bandeau du haut dit deja la regle.
      if (!integre) ...<Widget>[
        Text(
          t.onboarding.acces.indice,
          key: const ValueKey<String>('questionnaire-acces-indice'),
          style: AppPalette.of(context).inkMuted.applyTo(
            Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
          ),
        ),
      ],
      Ecart.vLg,
      ActionsEntree(
        bureau: bureau,
        // CAPTCHA-PLACE : la case se pose juste sous le bouton principal.
        sousPrincipale: controle,
        principale: ActionPrincipale(
          key: const ValueKey<String>('questionnaire-acces-envoyer'),
          libelle: integre
              ? t.connexion.integre.recevoirCode
              : t.connexion.envoyerLien,
          onPress: () => unawaited(_envoyerLien()),
          enCours: _envoi,
          affirmee: true,
          pleineLargeur: !bureau,
        ),
        // Google refuse la connexion depuis un navigateur integre : le bouton
        // n'est pas rendu la ou il ne peut pas aboutir.
        secondaire: integre
            ? null
            : ActionPrincipale(
                key: const ValueKey<String>('questionnaire-acces-google'),
                libelle: t.connexion.avecGoogle,
                onPress: () => unawaited(_google()),
                enCours: _googleEnCours,
                niveau: NiveauAction.secondaire,
                pleineLargeur: !bureau,
                // ONBOARDING-PRAXIS : la page est claire (ou sombre) partout, le
                // logo se pose seul.
                prefixe: const LogoGoogle(),
              ),
      ),
    ],
  );

  Widget _envoyeContenu(
    BuildContext context,
    bool bureau,
    Widget? controle, {
    required bool integre,
  }) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String courriel = _courriel.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Dans Facebook ou Instagram : la regle d'abord, puis le code juste
        // dessous, avant tout le reste.
        if (integre) ...<Widget>[
          BandeauAttention(
            key: EcranAccesQuestionnaire.cleIntegreApres,
            titre: t.connexion.integre.apresTitre,
            message: t.connexion.integre.apresPhrase,
          ),
          Ecart.vLg,
          SaisieCodeCourriel(courriel: courriel, codeSeul: true),
          Ecart.vXl,
        ],
        AppCard(
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  _renvoye
                      ? (integre
                            ? t.connexion.integre.renvoyeCode(
                                courriel: courriel,
                              )
                            : t.connexion.renvoye(courriel: courriel))
                      : t.onboarding.envoye.ecrit(courriel: courriel),
                  key: const ValueKey<String>('questionnaire-acces-envoye'),
                  style: textes.bodyLarge,
                ),
                if (!integre) ...<Widget>[
                  Ecart.vSm,
                  Text(t.onboarding.envoye.ailleurs, style: textes.bodyMedium),
                ],
              ],
            ),
          ),
        ),
        if (_erreurRenvoi case final String e) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        // ONBOARDING-BOUCLE (14/11/2026) : le code du message, saisi dans ce
        // navigateur, ouvre la session meme si le lien s'ouvre ailleurs ; les
        // reponses du questionnaire sont ici.
        if (!integre) ...<Widget>[
          Ecart.vXl,
          SaisieCodeCourriel(courriel: courriel),
        ],
        Ecart.vXxl,
        // ALIGN-RENVOI (garde-cap, 04/11) : « Renvoyer le lien » prend la
        // largeur du champ, a l'ordinateur comme au telephone.
        ActionPrincipale(
          key: const ValueKey<String>('questionnaire-acces-renvoyer'),
          libelle: integre
              ? t.connexion.integre.renvoyerCode
              : t.connexion.renvoyer,
          onPress: () => unawaited(_renvoyerLien()),
          enCours: _renvoi,
          niveau: NiveauAction.secondaire,
          pleineLargeur: true,
        ),
        // CAPTCHA-PLACE : la case se pose juste sous le bouton.
        ?controle,
        Ecart.vLg,
        LienEntree(
          libelle: t.connexion.changerAdresse,
          onPress: () => setState(() {
            oublierEnvoiQuestionnaire();
            _envoye = false;
            _renvoye = false;
            _erreurRenvoi = null;
          }),
        ),
        LienEntree(libelle: t.connexion.probleme, onPress: _versRecuperation),
      ],
    );
  }
}
