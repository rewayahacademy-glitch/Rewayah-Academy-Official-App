// GESTION-ELEVES, V1-EQUIPE-INVITER-EXISTANT : la ligne que voit une personne
// deja inscrite (enseignant, comptable) quand la direction l'invite dans
// l'equipe : « Vous etes invite a rejoindre l'equipe de la direction », avec
// « Accepter » et « Refuser ».
//
// Le consentement est obligatoire : le serveur ne pose aucune capacite avant
// l'acceptation, faite ici par la personne elle-meme. Accepter donne des
// droits : c'est une action SENSIBLE (DECISION-FLUIDITE), le bouton dit
// l'attente et rien n'est montre avant la reponse du serveur. Sans invitation
// en attente, ou si la lecture echoue, rien n'est rendu : la page d'accueil
// n'attend jamais cette ligne. Une cle d'idempotence est gardee tant que rien
// n'a change, pour rejouer un essai non confirme.
//
// EQUIPE-UNE-ENTREE : la personne lit aussi, avant d'accepter, la mission sur
// les candidatures des enseignants que l'invitation propose (nom, gestes,
// limites) ; une invitation peut ne porter que cette mission.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/capacites_direction.dart'
    show capacitesDirectionProvider;
import '../../core/gestion_eleves/modeles_equipe_direction.dart';
import '../../core/gestion_eleves/port_equipe_direction.dart';
import '../../core/gestion_eleves/reponse_geste.dart' show ReponseGeste;
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../admin_equipe/bloc_mission.dart' show phraseMission;
import '../admin_equipe/feuilles_equipe.dart' show nouvelleCleEquipe;
import 'libelles_equipe_direction.dart';

/// La ligne d'invitation de la personne connectee.
class BandeauInvitationEquipe extends ConsumerStatefulWidget {
  /// Cree la ligne.
  const BandeauInvitationEquipe({super.key});

  /// La cle de la ligne.
  static const Key cleLigne = ValueKey<String>('invitation-equipe');

  /// La cle de « Accepter ».
  static const Key cleAccepter = ValueKey<String>('invitation-equipe-accepter');

  /// La cle de « Refuser ».
  static const Key cleRefuser = ValueKey<String>('invitation-equipe-refuser');

  /// La cle de la reponse affichee apres un geste.
  static const Key cleRetour = ValueKey<String>('invitation-equipe-retour');

  @override
  ConsumerState<BandeauInvitationEquipe> createState() =>
      _EtatBandeauInvitationEquipe();
}

class _EtatBandeauInvitationEquipe
    extends ConsumerState<BandeauInvitationEquipe> {
  bool _enCours = false;

  /// Le retour apres un geste : la ligne disparait avec l'invitation, la phrase
  /// reste.
  String? _retour;

  /// Vrai si le retour dit un geste incomplet (la mission n'a pas ete donnee) :
  /// le bandeau prend le ton « a surveiller », jamais celui d'un succes.
  bool _retourIncomplet = false;

  /// Le refus ou l'echec du dernier essai.
  Object? _refus;

  /// La cle de l'essai en cours, gardee pour rejouer un essai non confirme.
  String? _cle;

  Future<void> _repondre(
    MonInvitationEquipe i, {
    required bool accepter,
  }) async {
    if (_enCours) return;
    final PortEquipeDirection? port = ref.read(portEquipeDirectionProvider);
    if (port == null) return;
    setState(() {
      _enCours = true;
      _refus = null;
    });
    try {
      final String cle = _cle ??= nouvelleCleEquipe();
      final ReponseGeste reponse = await port.repondreInvitation(
        i.id,
        accepter: accepter,
        cle: cle,
      );
      if (!mounted) return;
      ref
        ..invalidate(monInvitationEquipeProvider)
        ..invalidate(capacitesDirectionProvider);
      // Relecture du 30/11 (R4) : les droits sont poses, la mission ne l'est
      // pas ; la phrase nomme la mission et dit pourquoi.
      final Object? mission = reponse.donnees['mission'];
      final bool missionNonDonnee =
          accepter &&
          i.mission != null &&
          mission is Map &&
          mission['accordee'] == false &&
          mission['raison'] != 'deja_accordee';
      setState(() {
        _enCours = false;
        _cle = null;
        _retourIncomplet = missionNonDonnee;
        _retour = !accepter
            ? t.ge.equipe.monInvitation.refuse
            : missionNonDonnee
            ? t.ge.equipe.uneEntree.nonDonnee.accepte(
                nom: i.mission!.nom,
                raison: raisonMissionNonDonnee(
                  mission['raison'] as String?,
                  pourLaPersonne: true,
                ),
              )
            : i.mission != null
            ? t.ge.equipe.uneEntree.monInvitation.accepteMission
            : t.ge.equipe.monInvitation.accepte;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _refus = e;
        // Un refus nomme n'a rien ecrit : un nouvel essai est une autre demande.
        if (refusNomme(e)) _cle = null;
      });
    }
  }

  String _capacites(List<String> codes) {
    final r = t.ge.equipe.monInvitation;
    final List<String> titres = <String>[
      for (final String c in codes.take(_maxTitres)) titreCapacite(c),
    ];
    final int reste = codes.length - titres.length;
    return <String>[...titres, if (reste > 0) r.etAutres(n: reste)].join(' · ');
  }

  static const int _maxTitres = 6;

  @override
  Widget build(BuildContext context) {
    final r = t.ge.equipe.monInvitation;
    final String? retour = _retour;
    if (retour != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: BandeauAttention(
          key: BandeauInvitationEquipe.cleRetour,
          titre: retour,
          message: '',
          ton: _retourIncomplet ? TonEtat.avertissement : TonEtat.succes,
        ),
      );
    }
    final MonInvitationEquipe? invitation = ref
        .watch(monInvitationEquipeProvider)
        .value;
    if (invitation == null) return const SizedBox.shrink();
    final Object? refus = _refus;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        key: BandeauInvitationEquipe.cleLigne,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                r.titre,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Ecart.vSm,
            Text(
              invitation.invitePar.isEmpty
                  ? r.phraseSansNom
                  : r.phrase(par: invitation.invitePar),
            ),
            if (invitation.capacites.isNotEmpty) ...<Widget>[
              Ecart.vSm,
              Text(
                r.capacites(liste: _capacites(invitation.capacites)),
                key: const ValueKey<String>('invitation-equipe-capacites'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (invitation.mission case final MissionProposee m) ...<Widget>[
              Ecart.vSm,
              Text(
                (invitation.capacites.isEmpty
                    ? t.ge.equipe.uneEntree.monInvitation.missionSeule
                    : t.ge.equipe.uneEntree.monInvitation.mission)(
                  mission: phraseMission(
                    nom: m.nom,
                    gestes: m.gestes,
                    langues: m.langues,
                    etapes: m.etapes,
                  ),
                ),
                key: const ValueKey<String>('invitation-equipe-mission'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            Ecart.vSm,
            Text(r.consequence, style: Theme.of(context).textTheme.bodySmall),
            if (refus != null) ...<Widget>[
              Ecart.vMd,
              BandeauAttention(
                titre: refusNomme(refus)
                    ? t.ge.equipe.refus.echecTitre
                    : t.ge.equipe.refus.nonConfirmeTitre,
                message: messageErreurEquipeDirection(refus),
                ton: refusNomme(refus) ? TonEtat.alerte : TonEtat.avertissement,
              ),
            ],
            Ecart.vLg,
            // Deux actions du meme poids : la reponse est un choix, aucune n'est
            // le « bouton plein » de la page (K-56).
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: <Widget>[
                ActionPrincipale(
                  key: BandeauInvitationEquipe.cleAccepter,
                  libelle: r.accepter,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  enCours: _enCours,
                  onPress: () => _repondre(invitation, accepter: true),
                ),
                ActionPrincipale(
                  key: BandeauInvitationEquipe.cleRefuser,
                  libelle: r.refuser,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  onPress: _enCours
                      ? null
                      : () => _repondre(invitation, accepter: false),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
