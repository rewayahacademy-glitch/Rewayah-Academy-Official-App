// ONBOARDING-BOUCLE (directeur, 14/11/2026, demande repetee plus de dix fois) :
// « ou saisissez le code recu ».
//
// Le lien du courriel de connexion s'ouvre souvent dans un autre navigateur
// (l'appli de messagerie) que celui ou il a ete demande : l'echange PKCE y
// echoue et les reponses du questionnaire, gardees dans l'appareil, n'y sont
// pas ; la personne repartait du debut. Le courriel porte aussi un code a 6
// chiffres : saisi ici, dans le MEME navigateur, il ouvre la session sans
// passer par un autre. La session ouverte, l'ecran la relit lui-meme et
// demande au routeur la suite (L1-SESSION : sans attendre le flux).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/agent/recharger_adresse.dart';
import '../../core/auth/service_auth.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/mesure/entonnoir.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/observabilite/supervision.dart';
import '../../core/session/session_controleur.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/lien_fleche.dart';
import '../inscription/questionnaire/envoi_garde.dart';
import 'coquille_entree.dart';

/// Le nombre de chiffres du code du courriel de connexion.
const int longueurCodeCourriel = 6;

/// Ne garde que les chiffres, au plus [longueurCodeCourriel] : un code colle
/// avec des espaces ou un tiret (« 123 456 ») reste utilisable. Pure.
String chiffresDuCode(String saisie) {
  final String chiffres = saisie.replaceAll(RegExp(r'[^0-9]'), '');
  return chiffres.length <= longueurCodeCourriel
      ? chiffres
      : chiffres.substring(0, longueurCodeCourriel);
}

/// Le champ « code recu » et son bouton, sous l'ecran « lien envoye ».
class SaisieCodeCourriel extends ConsumerStatefulWidget {
  /// Cree le bloc pour l'adresse a laquelle le lien est parti.
  const SaisieCodeCourriel({
    required this.courriel,
    this.surCarte = false,
    this.codeSeul = false,
    super.key,
  });

  /// INSCRIPTION-FACEBOOK (revue du pilote, 04/12/2026) : vrai dans le
  /// navigateur d'une application (Facebook, Instagram), ou le code est le
  /// seul chemin : le titre ne dit plus « Ou », l'aide ne parle plus du lien,
  /// et l'echec demande un nouveau code.
  final bool codeSeul;

  /// L'adresse a laquelle le courriel est parti.
  final String courriel;

  /// ENTREE-PRAXIS : pose sur la carte de la page d'entree (le champ creux de
  /// la maquette, le bouton violet plein).
  final bool surCarte;

  /// La cle du champ du code (tests).
  static const Key cleChamp = ValueKey<String>('connexion-code-champ');

  /// La cle du bouton de validation (tests).
  static const Key cleBouton = ValueKey<String>('connexion-code-valider');

  /// La cle du lien « Recharger la page », apres un code accepte resté sans
  /// suite (tests).
  static const Key cleRecharger = ValueKey<String>('connexion-code-recharger');

  @override
  ConsumerState<SaisieCodeCourriel> createState() => _SaisieCodeState();
}

class _SaisieCodeState extends ConsumerState<SaisieCodeCourriel> {
  final TextEditingController _code = TextEditingController();
  bool _enCours = false;
  bool _accepte = false;
  String? _erreur;

  /// Vrai quand le code a ete accepte mais que l'ecran est encore la
  /// [AppDelais.chargementProlonge] plus tard (relecture en echec et aucun
  /// evenement de connexion) : la phrase et « Recharger la page » s'affichent.
  bool _sansSuite = false;
  Timer? _attenteSortie;

  @override
  void dispose() {
    _attenteSortie?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _surSaisie() {
    final String propre = chiffresDuCode(_code.text);
    if (propre != _code.text) {
      _code.value = TextEditingValue(
        text: propre,
        selection: TextSelection.collapsed(offset: propre.length),
      );
    }
    if (_erreur != null) {
      setState(() => _erreur = null);
    }
  }

  Future<void> _valider() async {
    // L1-SESSION : apres un code accepte, plus aucun envoi. Le code a servi ;
    // le renvoyer, c'est se le faire refuser (U08, 01/12/2026).
    if (_enCours || _accepte) {
      return;
    }
    final String code = chiffresDuCode(_code.text);
    if (code.length != longueurCodeCourriel) {
      setState(() => _erreur = t.connexion.code.erreurLongueur);
      return;
    }
    // INSCRIPTION-MESURE : un code complet part au serveur (le code lui-meme
    // n'est jamais envoye a la mesure).
    ref.read(portEntonnoirProvider).noter(EtapesEntonnoir.codeSaisi);
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await ref
          .read(serviceAuthProvider)
          .verifierCodeCourriel(widget.courriel, code);
      _accepte = true;
      // R-03 : le code a servi ; l'envoi retenu ne rouvre plus rien.
      oublierTousLesEnvois();
      // L1-SESSION : si l'ecran est encore la dans 8 s, la personne n'attend
      // pas un bouton qui tourne sans fin ; on lui dit quoi faire.
      _attenteSortie = Timer(AppDelais.chargementProlonge, () {
        if (mounted) {
          setState(() => _sansSuite = true);
        }
      });
      await _sortirApresCodeAccepte();
    } on AuthException {
      ref.read(portEntonnoirProvider).noter(EtapesEntonnoir.codeRefuse);
      if (mounted) {
        setState(
          () => _erreur = widget.codeSeul
              ? t.connexion.code.erreurCodeSeul
              : t.connexion.code.erreurCode,
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _erreur = t.connexion.code.erreurReseau);
      }
    } finally {
      // Un code accepte garde le bouton en cours : il ne redevient jamais
      // actif, l'ecran s'en va.
      if (mounted && !_accepte) {
        setState(() => _enCours = false);
      }
    }
  }

  /// L1-SESSION (audit A1, P0-A, 03/12/2026) : le code est accepte, la
  /// session existe dans ce navigateur. On ne compte plus sur un evenement du
  /// flux d'authentification pour quitter l'ecran (il pouvait ne jamais
  /// venir) : la session est relue et publiee tout de suite, puis le routeur
  /// redecide de la page (il emmene la personne la ou elle allait).
  Future<void> _sortirApresCodeAccepte() async {
    try {
      await ref.read(sessionProvider.notifier).relireSession();
    } on Object catch (e) {
      // Le type seul : ni adresse, ni code, ni jeton.
      final String type = e.runtimeType.toString();
      journalDev('Code accepte, relecture de session en echec ($type).');
      Supervision.miette(
        categorie: 'session',
        message: 'code_accepte_relecture_echec',
        donnees: <String, Object?>{'type': type},
      );
    }
    if (mounted) {
      GoRouter.maybeOf(context)?.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            widget.codeSeul
                ? t.connexion.code.titreSeul
                : t.connexion.code.titre,
            style: textes.titleMedium,
          ),
        ),
        Ecart.vSm,
        Text(
          widget.codeSeul ? t.connexion.code.aideSeul : t.connexion.code.aide,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vLg,
        ChampEntree(
          cle: 'connexion-code-champ',
          surCarte: widget.surCarte,
          etiquette: t.connexion.code.etiquette,
          indice: t.connexion.code.indice,
          controleur: _code,
          erreur: _erreur,
          onChanged: _surSaisie,
          onSoumettre: () => unawaited(_valider()),
          clavier: TextInputType.number,
          autofill: const <String>[AutofillHints.oneTimeCode],
        ),
        Ecart.vLg,
        ActionPrincipale(
          key: SaisieCodeCourriel.cleBouton,
          libelle: t.connexion.code.valider,
          onPress: () => unawaited(_valider()),
          enCours: _enCours,
          affirmee: widget.surCarte,
          pleineLargeur: true,
        ),
        if (_sansSuite) ...<Widget>[
          Ecart.vLg,
          Semantics(
            liveRegion: true,
            child: Text(t.connexion.code.sansSuite, style: textes.bodyMedium),
          ),
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: SaisieCodeCourriel.cleRecharger,
              libelle: t.connexion.controle.rechargerPage,
              onPress: rechargerAdresse,
            ),
          ),
        ],
      ],
    );
  }
}
