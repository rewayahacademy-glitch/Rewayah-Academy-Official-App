// H16-TER (19/12/2026), decision du pilote : « qui doit etre rembourse l'est »,
// et la direction le sait quand l'argent a manque. Carte des consequences :
// docs/current/HARMONISATION-2026-12-17/H16TER-MANQUE-REMBOURSEMENT.md.
//
// Un remboursement part toujours (H16-BIS) ; quand ni les fonds clients
// engages ni la tresorerie libre ne le couvraient, la somme qui manquait est
// une ligne de la meme liste que les seances a decider (Finance, Paie des
// enseignants, « Seances a decider ») : une phrase vraie, ecrite par le
// serveur (qui, quoi, depuis quand), et un seul geste, « J'ai remis la
// somme ». Le geste ouvre sa decision : ce qu'il fait (decision du pilote du
// 19/12 : il ECRIT l'apport du montant exact de la ligne dans la tresorerie
// libre, une seule fois, et la paie qui attendait cet argent repart), puis un
// seul bouton plein qui attend le serveur avec son animation
// (DECISION-FLUIDITE §2 : c'est de l'argent), passe par la double
// verification, et ne montre sa reussite qu'apres la reponse du serveur. La
// ligne dit alors « Somme de ... remise par ... le ... : apport ecrit dans la
// tresorerie libre ». La cle du geste est tiree a l'ouverture et reprise a
// chaque nouvel essai : le serveur ne l'ecrit jamais deux fois. Quand la
// somme etait deja remise (le meme geste rejoue, ou une autre personne de la
// direction arrivee la premiere), le serveur le dit (« deja ») : aucune
// reussite n'est montree, la phrase « deja remise » et la verite (qui, quand)
// restent lues, sans bouton.
//
// La comptabilite lit les lignes sans geste (`peutDecider`, rendu par le
// serveur). Regarder la liste n'ecrit rien.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/capacites/port_reglages_paie.dart';
import '../../core/finance/format_montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/lien_fleche.dart';
import '../mfa_controleur/double_verification.dart';
import 'seances_paie_a_decider.dart' show quandSeancePaie;

/// La phrase d'une somme : le remboursement, la famille, le jour, ce qui
/// manquait ; « Somme a remettre. » tant qu'elle l'est.
String phraseSommeARemettre(SommeARemettre m) {
  final String origine = origineSommeARemettre(m);
  return m.remise
      ? origine
      : '$origine ${t.admin.finance.seancesPaie.manque.aRemettre}';
}

/// Le titre d'une somme : a remettre, ou remise.
String titreSommeARemettre(SommeARemettre m) {
  final r = t.admin.finance.seancesPaie.manque;
  final String manque = formaterMontant(m.manque);
  return m.remise ? r.titreRemise(manque: manque) : r.titre(manque: manque);
}

/// D'ou vient la somme : le remboursement, la famille, le jour, ce qui
/// manquait.
String origineSommeARemettre(SommeARemettre m) {
  final r = t.admin.finance.seancesPaie.manque;
  final String date = quandSeancePaie(m.le);
  final String remboursement = formaterMontant(m.remboursement);
  final String manque = formaterMontant(m.manque);
  return switch (m.famille) {
    final String famille => r.phrase(
      remboursement: remboursement,
      famille: famille,
      date: date,
      manque: manque,
    ),
    null => r.phraseSansFamille(
      remboursement: remboursement,
      date: date,
      manque: manque,
    ),
  };
}

/// La verite d'une somme remise, telle que le serveur l'a ecrite (qui,
/// quand) ; `null` tant qu'elle est a remettre.
String? veriteSommeARemettre(SommeARemettre m) {
  final DateTime? le = m.remiseLe;
  if (!m.remise || le == null) return null;
  final r = t.admin.finance.seancesPaie;
  return r.manque.remise(
    manque: formaterMontant(m.manque),
    par: m.remisePar ?? r.laDirection,
    date: quandSeancePaie(le),
  );
}

/// Une somme a remettre, dans la liste des seances a decider.
class LigneSommeARemettre extends StatelessWidget {
  /// Cree la ligne.
  const LigneSommeARemettre({
    required this.somme,
    required this.peutDecider,
    required this.onRemettre,
    super.key,
  });

  /// La cle d'une ligne.
  static Key cle(int id) => ValueKey<String>('somme-a-remettre-$id');

  /// La cle du lien « J'ai remis la somme » d'une ligne.
  static Key cleGeste(int id) => ValueKey<String>('somme-a-remettre-geste-$id');

  /// La cle de la verite ecrite sur une ligne.
  static Key cleVerite(int id) =>
      ValueKey<String>('somme-a-remettre-verite-$id');

  /// La somme.
  final SommeARemettre somme;

  /// Vrai pour la direction ; la comptabilite lit seulement.
  final bool peutDecider;

  /// Ouvre la decision.
  final VoidCallback onRemettre;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.admin.finance.seancesPaie.manque;
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final String? verite = veriteSommeARemettre(somme);
    return Column(
      key: cle(somme.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          titreSommeARemettre(somme),
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        if (verite != null) ...<Widget>[
          Text(verite, key: cleVerite(somme.id), style: corps),
          Ecart.vXs,
          Text(phraseSommeARemettre(somme), style: attenue),
        ] else ...<Widget>[
          Text(phraseSommeARemettre(somme), style: corps),
          if (peutDecider) ...<Widget>[
            Ecart.vXs,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: cleGeste(somme.id),
                libelle: r.geste,
                alignerEnDebut: true,
                onPress: onRemettre,
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// La decision « J'ai remis la somme » : ce que fait le geste, puis un seul
/// bouton plein.
class DecisionSommeARemettre extends ConsumerStatefulWidget {
  /// Cree la decision.
  const DecisionSommeARemettre({
    required this.somme,
    required this.onRevenir,
    required this.onEcrite,
    super.key,
  });

  /// La cle du bouton qui confirme.
  static const Key cleConfirmer = ValueKey<String>(
    'somme-a-remettre-confirmer',
  );

  /// La cle du lien qui revient a la liste.
  static const Key cleRetour = ValueKey<String>('somme-a-remettre-retour');

  /// La cle de la phrase d'echec.
  static const Key cleErreur = ValueKey<String>('somme-a-remettre-erreur');

  /// La cle de la phrase « deja remise ».
  static const Key cleDeja = ValueKey<String>('somme-a-remettre-deja');

  /// La somme, telle que la liste (ou le geste) l'a rendue.
  final SommeARemettre somme;

  /// Revient a la liste.
  final VoidCallback onRevenir;

  /// La ligne telle que le serveur l'a ecrite apres le geste.
  final ValueChanged<SommeARemettre> onEcrite;

  @override
  ConsumerState<DecisionSommeARemettre> createState() =>
      _DecisionSommeARemettreEtat();
}

class _DecisionSommeARemettreEtat
    extends ConsumerState<DecisionSommeARemettre> {
  /// La cle du geste, tiree a l'ouverture et reprise a chaque nouvel essai.
  final String _cle = const Uuid().v4();

  bool _envoi = false;
  Object? _reussite;
  String? _erreur;

  /// Vrai quand le serveur a repondu que la somme etait deja remise.
  bool _deja = false;

  Future<void> _confirmer() async {
    if (_envoi) return;
    final r = t.admin.finance.seancesPaie.manque;
    final PortReglagesPaie port = ref.read(portReglagesPaieProvider);
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final SommeARemettre ecrite =
          await avecDoubleVerification<SommeARemettre>(
            context,
            ref,
            () => port.remettreSomme(ligne: widget.somme.id, cle: _cle),
          );
      if (!mounted) return;
      if (ecrite.deja) {
        // Rien n'a ete ecrit de plus : aucune reussite, la phrase « deja
        // remise » et la verite du serveur (qui, quand) restent lues.
        setState(() {
          _envoi = false;
          _deja = true;
        });
        widget.onEcrite(ecrite);
        ref.invalidate(seancesPaieADeciderProvider);
        return;
      }
      // La reussite se voit apres la confirmation du serveur (FLUIDITE §2) ;
      // la ligne garde ce que le serveur a ecrit (qui, quand).
      setState(() {
        _envoi = false;
        _reussite = Object();
      });
      widget.onEcrite(ecrite);
      ref.invalidate(seancesPaieADeciderProvider);
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      if (mounted) widget.onRevenir();
    } on SeancePaieRefusee {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreur = r.erreurIntrouvable;
      });
      ref.invalidate(seancesPaieADeciderProvider);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreur = estRefusDeDroit(e) ? r.erreurDroit : r.erreurEnvoi;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.admin.finance.seancesPaie;
    final SommeARemettre m = widget.somme;
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final String manque = formaterMontant(m.manque);
    final String? verite = veriteSommeARemettre(m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: DecisionSommeARemettre.cleRetour,
            libelle: r.retour,
            icone: AppIcons.retour,
            fleche: false,
            alignerEnDebut: true,
            onPress: widget.onRevenir,
          ),
        ),
        Ecart.vMd,
        Text(
          titreSommeARemettre(m),
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(phraseSommeARemettre(m), style: corps),
        Ecart.vLg,
        if (_deja) ...<Widget>[
          Text(
            r.manque.deja,
            key: DecisionSommeARemettre.cleDeja,
            style: corps,
          ),
          Ecart.vSm,
        ],
        if (verite != null)
          Text(verite, key: LigneSommeARemettre.cleVerite(m.id), style: corps)
        else
          Text(r.manque.detail(manque: manque), style: textes.bodyMedium),
        if (_erreur case final String e) ...<Widget>[
          Ecart.vMd,
          Text(
            e,
            key: DecisionSommeARemettre.cleErreur,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        // Le bouton reste le temps de sa coche de reussite, puis la feuille
        // revient a la liste, ou la verite reste ecrite sur la ligne. Une
        // somme deja remise n'a plus de bouton.
        if (verite == null || _reussite != null) ...<Widget>[
          Ecart.vXl,
          ActionPrincipale(
            key: DecisionSommeARemettre.cleConfirmer,
            libelle: r.manque.confirmer(manque: manque),
            libelleAttente: r.attente,
            enCours: _envoi,
            reussite: _reussite,
            onPress: _confirmer,
          ),
        ],
      ],
    );
  }
}
