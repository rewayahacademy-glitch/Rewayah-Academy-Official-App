import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_identite_titulaire.dart';
import '../../core/capacites/port_securite_compte.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart' show sessionProvider;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_famille/feuille_autre_appareil.dart';
import 'carte_rubriques.dart';
import 'donnees_compte.dart';

/// Connexion et securite du titulaire du compte, tous roles : le tuteur
/// (`/tuteur/compte/securite`) et l'enseignant (`/enseignant/profil/securite`,
/// COMPTE-ENSEIGNANT-IDENTITE, 12/11/2026).
///
/// Ce qui est vrai en production : on entre par un lien a usage unique ou par
/// Google (`service_auth.dart`). **Aucun mot de passe** n'est donc rendu, et
/// aucune liste d'appareils connectes (aucune API de sessions, DB-CPT-02) : une
/// phrase le dit. La deconnexion de cet appareil a une seule place, au pied de
/// Mon compte.
///
/// H12 (directeur, 18/12/2026) : « Deconnecter mes autres appareils », geste
/// que le service d'authentification fait deja (toutes les sessions du compte
/// sauf celle-ci), apres confirmation, avec l'attente visible ; le resultat
/// s'ecrit sur la page, une phrase vraie.
class SecuriteComptePage extends ConsumerStatefulWidget {
  /// Cree la page.
  const SecuriteComptePage({super.key, this.onRetour});

  /// Le retour de l'en-tete ; par defaut, le Compte du tuteur. « Mon
  /// espace » de l'eleve adulte (EA-4) y passe son propre retour.
  final VoidCallback? onRetour;

  /// H12 : « Deconnecter mes autres appareils ».
  static const Key fermerAutresKey = Key('securite.fermerAutres');

  /// « Utiliser un autre appareil », pour l'adulte qui suit les cours.
  static const Key autreAppareilKey = Key('securite.autreAppareil');

  /// H12 : la phrase du resultat (fait ou echec).
  static const Key resultatKey = Key('securite.resultat');

  @override
  ConsumerState<SecuriteComptePage> createState() => _SecuriteComptePageState();
}

class _SecuriteComptePageState extends ConsumerState<SecuriteComptePage> {
  bool _envoi = false;

  /// `true` : fait ; `false` : echec ; `null` : rien tente.
  bool? _fait;

  /// Le serveur dit que cette personne suit elle-meme les cours. Une page
  /// montee sans session (demonstration, test) n'en sait rien.
  bool get _eleveAutonome {
    try {
      return ref.watch(sessionProvider.select((s) => s.eleveAutonome));
    } on Object {
      return false;
    }
  }

  Future<void> _fermerAutres() async {
    if (_envoi) return;
    final PortSecuriteCompte port = ref.read(portSecuriteCompteProvider);
    final bool oui = await ConfirmDestructive.demander(
      context,
      question: t.compte.tuteur.pageSecurite.fermerQuestion,
      consequence: t.compte.tuteur.pageSecurite.fermerConsequence,
      libelleConfirmer: t.compte.tuteur.pageSecurite.fermerConfirmer,
    );
    if (!oui || !mounted) return;
    setState(() {
      _envoi = true;
      _fait = null;
    });
    bool fait;
    try {
      await port.fermerAutresSessions();
      fait = true;
    } on Object {
      fait = false;
    }
    if (!mounted) return;
    setState(() {
      _envoi = false;
      _fait = fait;
    });
  }

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onRetour = widget.onRetour;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool securiteBranchee =
        ref.watch(portSecuriteCompteProvider) is! SecuriteCompteIndisponible;
    final bool? fait = _fait;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle phrase = palette.inkMuted.applyTo(
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    );

    return PageShell(
      titre: t.compte.tuteur.pageSecurite.titre,
      sousTitre: t.compte.tuteur.pageSecurite.sousTitre,
      onRetour:
          onRetour ?? () => retourBureau(context, repli: Routes.tuteurCompte),
      child: ColonneSousPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            BlocAsynchrone<IdentiteTitulaire>(
              valeur: ref.watch(identiteTitulaireProvider),
              squelette: const Skeleton.liste(lignes: 2),
              onReessayer: () => ref.invalidate(identiteTitulaireProvider),
              construire: (IdentiteTitulaire identite) => GroupeReglages(
                lignes: <LigneRubrique>[
                  LigneRubrique(
                    icone: AppIcons.verrou,
                    libelle: t.compte.tuteur.pageSecurite.methode,
                    legende: phraseConnexion(identite.methodeConnexion),
                  ),
                  LigneRubrique(
                    icone: AppIcons.dossiers,
                    libelle: t.compte.tuteur.pageSecurite.adresse,
                    valeur:
                        identite.courriel ??
                        t.compte.tuteur.identite.courrielAbsent,
                  ),
                ],
              ),
            ),
            Ecart.vLg,
            Text(t.compte.tuteur.pageSecurite.appareils, style: phrase),
            Ecart.vSm,
            Text(t.compte.tuteur.pageSecurite.deconnexion, style: phrase),
            // L'adulte inscrit pour lui-meme n'a pas d'accueil de la famille :
            // son Compte est le seul endroit ou il trouve ce geste.
            if (_eleveAutonome) ...<Widget>[
              Ecart.vLg,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  key: SecuriteComptePage.autreAppareilKey,
                  libelle: t.tuteur.accueil.autreAppareil,
                  icone: AppIcons.appareil,
                  onPress: () => unawaited(ouvrirFeuilleAutreAppareil(context)),
                  alignerEnDebut: true,
                ),
              ),
            ],
            // H12 : hors ligne, le geste n'est pas propose (le bandeau de la
            // page le dit) ; sans adaptateur, non plus.
            if (securiteBranchee && !horsLigne) ...<Widget>[
              Ecart.vLg,
              ActionPrincipale(
                key: SecuriteComptePage.fermerAutresKey,
                libelle: t.compte.tuteur.pageSecurite.fermerAutres,
                niveau: NiveauAction.secondaire,
                enCours: _envoi,
                onPress: () => unawaited(_fermerAutres()),
              ),
            ],
            if (fait != null) ...<Widget>[
              Ecart.vMd,
              Semantics(
                liveRegion: true,
                child: Text(
                  key: SecuriteComptePage.resultatKey,
                  fait
                      ? t.compte.tuteur.pageSecurite.fermerFait
                      : t.compte.tuteur.pageSecurite.fermerEchec,
                  style: (fait ? palette.inkMuted : palette.inkAlert).applyTo(
                    Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
