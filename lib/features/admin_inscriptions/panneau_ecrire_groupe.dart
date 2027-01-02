// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : ecrire un e-mail a plusieurs familles
// (un envoi par famille, le resultat dit ligne par ligne ; le serveur n'a pas
// d'envoi groupe).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admission/port_admissions_direction.dart';
import '../../core/gestion_eleves/port_arrivees.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/local_feedback.dart' show NatureAvis, RetourAvis;
import '../selection_personnes/feuille_ecrire_familles.dart'
    show ClesEnvois, clesEnvoisProvider;
import 'libelles_inscriptions.dart';

/// Ecrire un e-mail a plusieurs familles : le meme message, un envoi par
/// famille, le resultat dit ligne par ligne.
class PanneauEcrireGroupe extends ConsumerStatefulWidget {
  /// Cree le panneau pour les [demandes] retenues.
  const PanneauEcrireGroupe({
    required this.demandes,
    required this.onFait,
    this.onServie,
    this.onEnvoi,
    super.key,
  });

  /// Les demandes retenues.
  final List<LigneArrivee> demandes;

  /// Appele une fois l'envoi fini : la phrase a dire sur la liste et sa
  /// nature (un envoi non fait, meme un seul, n'est jamais une reussite).
  final ValueChanged<RetourAvis> onFait;

  /// Une demande a recu son e-mail : elle ne reste pas cochee.
  final ValueChanged<String>? onServie;

  /// Vrai pendant l'envoi : la page ne se quitte pas au milieu.
  final ValueChanged<bool>? onEnvoi;

  /// La cle du bouton d'envoi (tests).
  static const ValueKey<String> cleEnvoyer = ValueKey<String>('groupe-ecrire');

  @override
  ConsumerState<PanneauEcrireGroupe> createState() => _EtatEcrireGroupe();
}

class _EtatEcrireGroupe extends ConsumerState<PanneauEcrireGroupe> {
  final TextEditingController _sujet = TextEditingController();
  final TextEditingController _message = TextEditingController();
  bool _envoi = false;
  String? _erreur;
  List<({String nom, String? echec})>? _bilan;

  @override
  void dispose() {
    _sujet.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final String sujet = _sujet.text.trim();
    final String message = _message.text.trim();
    if (sujet.isEmpty || message.isEmpty) {
      setState(() => _erreur = t.admissions.manqueContact);
      return;
    }
    if (ref.read(horsLigneProvider).value ?? false) {
      setState(() => _erreur = t.admissions.horsLigne);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    widget.onEnvoi?.call(true);
    final PortAdmissionsDirection port = ref.read(
      portAdmissionsDirectionProvider,
    );
    final ClesEnvois cles = ref.read(clesEnvoisProvider);
    final List<({String nom, String? echec})> bilan =
        <({String nom, String? echec})>[];
    for (final LigneArrivee l in List<LigneArrivee>.of(widget.demandes)) {
      if (!mounted) return;
      try {
        await port.contacter(
          l.aDemande(),
          sujet: sujet,
          message: message,
          cle: cles.cle(l.id, sujet: sujet, message: message),
        );
        cles.confirmer(l.id, sujet: sujet, message: message);
        widget.onServie?.call(l.id);
        bilan.add((nom: l.nom, echec: null));
      } on Object catch (e) {
        bilan.add((nom: l.nom, echec: phraseEchec(e)));
      }
    }
    if (!mounted) return;
    widget.onEnvoi?.call(false);
    setState(() {
      _envoi = false;
      _bilan = bilan;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final e = t.ge.inscriptions.ecrire;
    final List<({String nom, String? echec})>? bilan = _bilan;
    if (bilan != null) {
      final int ko = bilan.where((b) => b.echec != null).length;
      final String phrase = e.groupeResultat(
        ok: '${bilan.length - ko}',
        ko: '$ko',
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            phrase,
            key: const ValueKey<String>('groupe-resultat'),
            style: textes.titleMedium,
          ),
          Ecart.vLg,
          for (final b in bilan) ...<Widget>[
            Text(
              b.echec == null ? b.nom : '${b.nom}\u00a0: ${b.echec}',
              style: b.echec == null
                  ? textes.bodyMedium
                  : palette.inkAlert.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
            ),
            Ecart.vSm,
          ],
          Ecart.vLg,
          ActionPrincipale(
            key: const ValueKey<String>('groupe-terminer'),
            libelle: t.commun.fermer,
            niveau: NiveauAction.secondaire,
            pleineLargeur: false,
            onPress: () => widget.onFait((
              message: phrase,
              nature: ko == 0 ? NatureAvis.reussite : NatureAvis.echec,
            )),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(e.groupeContexte, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          libelle: e.sujet,
          controller: _sujet,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vMd,
        ChampEtiquete(
          libelle: e.message,
          controller: _message,
          maxLines: 6,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vXl,
        if (_erreur != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _erreur!,
              key: const ValueKey<String>('groupe-erreur'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vMd,
        ],
        ActionPrincipale(
          key: PanneauEcrireGroupe.cleEnvoyer,
          libelle: e.envoyer,
          enCours: _envoi,
          pleineLargeur: false,
          onPress: _envoyer,
        ),
      ],
    );
  }
}
