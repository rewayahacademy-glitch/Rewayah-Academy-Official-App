// « Ecrire » aux familles des personnes cochees : le meme e-mail, un envoi par
// famille (le serveur n'a pas d'envoi groupe), et le bilan de chaque famille.
// Une cle par famille et par texte, gardee hors de la feuille : ni « Reessayer »
// ni une feuille rouverte ne fait partir deux fois le meme e-mail.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/gestion_eleves/port_contact_famille.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../admin_familles/feuille_ecrire_famille.dart'
    show FeuilleEcrireFamille;
import 'actions_groupees.dart';

/// Une famille a qui l'on ecrit.
typedef FamilleAEcrire = ({String foyer, String nom});

/// Les cles des envois pas encore confirmes : la meme personne, le meme texte,
/// la meme cle, meme si l'ecran a ete ferme entre-temps. Le serveur rend alors
/// le premier envoi au lieu d'en faire un second. Un envoi confirme oublie sa
/// cle : le meme texte, renvoye expres un autre jour, part vraiment.
class ClesEnvois {
  final Map<String, String> _cles = <String, String>{};

  static String _envoi(String destinataire, String sujet, String message) =>
      <String>[destinataire, sujet, message].join('\n');

  /// La cle de l'envoi de ce texte a [destinataire].
  String cle(
    String destinataire, {
    required String sujet,
    required String message,
  }) => _cles.putIfAbsent(
    _envoi(destinataire, sujet, message),
    () => const Uuid().v4(),
  );

  /// Le serveur a pris cet envoi.
  void confirmer(
    String destinataire, {
    required String sujet,
    required String message,
  }) => _cles.remove(_envoi(destinataire, sujet, message));
}

/// Les cles, gardees tant que l'application est ouverte.
final Provider<ClesEnvois> clesEnvoisProvider = Provider<ClesEnvois>(
  (Ref _) => ClesEnvois(),
);

/// Ce qui est parti, garde hors de la feuille : elle peut disparaitre, jamais
/// ce qu'elle a envoye.
class SuiviEnvoi {
  /// Les foyers dont l'e-mail est en file.
  final Set<String> servis = <String>{};

  /// L'envoi en cours ; il finit meme si la feuille n'est plus la.
  Future<void> enVol = Future<void>.value();
}

/// Ouvre la feuille ; rend les foyers dont l'e-mail a ete mis en file, et eux
/// seulement : les autres restent coches.
Future<Set<String>> ecrireAuxFamilles(
  BuildContext context, {
  required List<FamilleAEcrire> familles,
  List<Exclue> exclues = const <Exclue>[],
}) async {
  // Deux enfants de la meme famille : un seul e-mail.
  final Map<String, FamilleAEcrire> uniques = <String, FamilleAEcrire>{
    for (final FamilleAEcrire f in familles) f.foyer: f,
  };
  if (uniques.isEmpty) {
    await annoncerExclues(
      context,
      titre: t.choisir.actions.ecrire,
      faisables: 0,
      exclues: exclues,
    );
    return const <String>{};
  }
  final SuiviEnvoi suivi = SuiviEnvoi();
  await AppBottomSheet.ouvrir<void>(
    context,
    titre: t.choisir.ecrire.titre(n: uniques.length),
    constructeur: (BuildContext _) => FeuilleEcrireFamilles(
      familles: uniques.values.toList(growable: false),
      exclues: exclues,
      suivi: suivi,
    ),
  );
  try {
    await suivi.enVol;
  } on Object {
    // Cet envoi n'est pas confirme : sa famille reste cochee.
  }
  return suivi.servis;
}

/// Le corps de la feuille.
class FeuilleEcrireFamilles extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleEcrireFamilles({
    required this.familles,
    required this.exclues,
    required this.suivi,
    super.key,
  });

  /// Les familles, une seule fois chacune.
  final List<FamilleAEcrire> familles;

  /// Les personnes a qui l'on ne peut pas ecrire.
  final List<Exclue> exclues;

  /// Ce qui est parti.
  final SuiviEnvoi suivi;

  /// La cle du bilan.
  static const Key cleBilan = ValueKey<String>('ecrire-familles-bilan');

  /// La cle de « Fermer », apres l'envoi.
  static const Key cleFermer = ValueKey<String>('ecrire-familles-fermer');

  /// La cle de « Reessayer ».
  static const Key cleReessayer = ValueKey<String>('ecrire-familles-reessayer');

  @override
  ConsumerState<FeuilleEcrireFamilles> createState() => _EtatEcrireFamilles();
}

class _EtatEcrireFamilles extends ConsumerState<FeuilleEcrireFamilles> {
  final TextEditingController _sujet = TextEditingController();
  final TextEditingController _message = TextEditingController();

  /// Le rang de l'envoi en cours, 0 hors envoi.
  int _rang = 0;
  int _sur = 0;
  String? _erreur;

  Set<String> get _partis => widget.suivi.servis;

  /// Celles dont l'e-mail n'est pas confirme, et pourquoi ; `null` avant le
  /// premier envoi.
  List<Exclue>? _refus;

  @override
  void dispose() {
    _sujet.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    if (_rang > 0) return;
    final e = t.ge.familles.ecrire;
    final String sujet = _sujet.text.trim();
    final String message = _message.text.trim();
    if (sujet.isEmpty || message.isEmpty) {
      setState(() => _erreur = e.champsRequis);
      return;
    }
    if (ref.read(horsLigneProvider).value ?? false) {
      setState(() => _erreur = t.admissions.horsLigne);
      return;
    }
    final List<FamilleAEcrire> reste = <FamilleAEcrire>[
      for (final FamilleAEcrire f in widget.familles)
        if (!_partis.contains(f.foyer)) f,
    ];
    final List<Exclue> refus = <Exclue>[];
    final PortContactFamille port = ref.read(portContactFamilleProvider);
    final ClesEnvois cles = ref.read(clesEnvoisProvider);
    for (int i = 0; i < reste.length; i++) {
      if (!mounted) return;
      setState(() {
        _erreur = null;
        _rang = i + 1;
        _sur = reste.length;
      });
      final FamilleAEcrire f = reste[i];
      try {
        final SuiviEnvoi suivi = widget.suivi;
        suivi.enVol = port
            .ecrire(
              f.foyer,
              sujet: sujet,
              message: message,
              cle: cles.cle(f.foyer, sujet: sujet, message: message),
            )
            .then((_) {
              suivi.servis.add(f.foyer);
              cles.confirmer(f.foyer, sujet: sujet, message: message);
            });
        await suivi.enVol;
      } on GesteRefuse catch (x) {
        refus.add((nom: f.nom, raison: phraseDuCode(t, x.code, x.params)));
      } on CapaciteManquante {
        // Le droit manque pour toutes : inutile d'insister.
        refus.addAll(<Exclue>[
          for (final FamilleAEcrire r in reste.skip(i))
            (nom: r.nom, raison: e.sansDroit),
        ]);
        break;
      } on Object {
        // Ni parti ni refuse : « non confirme » (D5).
        refus.add((nom: f.nom, raison: e.nonConfirme));
      }
    }
    if (!mounted) return;
    setState(() {
      _rang = 0;
      _refus = refus;
    });
  }

  /// Pendant l'envoi, rien ne ferme la feuille (Echap, retour, toucher a cote,
  /// glissement) : on ne quitte pas au milieu sans savoir qui a recu quoi.
  @override
  Widget build(BuildContext context) => _rang > 0
      ? PopScope<Object?>(canPop: false, child: _corps(context))
      : _corps(context);

  Widget _corps(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final e = t.ge.familles.ecrire;
    final k = t.choisir.ecrire;
    final List<Exclue>? refus = _refus;
    final String envoi = _rang > 0 ? k.envoi(i: '$_rang', n: '$_sur') : '';
    if (refus != null) {
      return Column(
        key: FeuilleEcrireFamilles.cleBilan,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(k.partis(n: _partis.length), style: textes.titleMedium),
          ),
          for (final FamilleAEcrire f in widget.familles)
            if (_partis.contains(f.foyer)) ...<Widget>[
              Ecart.vXs,
              Text(f.nom, style: textes.bodyMedium),
            ],
          if (refus.isNotEmpty) ...<Widget>[
            Ecart.vMd,
            Text(k.nonPartis(n: refus.length), style: textes.titleSmall),
            for (final Exclue r in refus) ...<Widget>[
              Ecart.vXs,
              Text(
                t.choisir.pourQui.ligne(noms: r.nom, raison: r.raison),
                style: AppPalette.of(context).inkAlert
                    .applyTo(textes.bodyMedium ?? const TextStyle()),
              ),
            ],
            Ecart.vLg,
            ActionPrincipale(
              key: FeuilleEcrireFamilles.cleReessayer,
              libelle: _rang > 0 ? envoi : k.reessayer,
              niveau: NiveauAction.secondaire,
              enCours: _rang > 0,
              onPress: () => unawaited(_envoyer()),
            ),
          ],
          Ecart.vMd,
          ActionPrincipale(
            key: FeuilleEcrireFamilles.cleFermer,
            libelle: t.commun.fermer,
            niveau: NiveauAction.secondaire,
            onPress: () => unawaited(Navigator.of(context).maybePop()),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(k.contexte, style: textes.bodyMedium),
        if (widget.exclues.isNotEmpty) ...<Widget>[
          Ecart.vMd,
          ListeExclues(exclues: widget.exclues),
        ],
        Ecart.vMd,
        ChampEtiquete(
          cleChamp: FeuilleEcrireFamille.cleSujet,
          libelle: e.sujet,
          controller: _sujet,
          obligatoire: true,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vMd,
        ChampEtiquete(
          cleChamp: FeuilleEcrireFamille.cleMessage,
          libelle: e.message,
          controller: _message,
          maxLines: 6,
          obligatoire: true,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        if (_erreur != null) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              _erreur!,
              style: AppPalette.of(context).inkAlert
                  .applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ),
        ],
        Ecart.vLg,
        ActionPrincipale(
          key: FeuilleEcrireFamille.cleEnvoyer,
          libelle: _rang > 0 ? envoi : e.envoyer,
          enCours: _rang > 0,
          onPress: () => unawaited(_envoyer()),
        ),
      ],
    );
  }
}
