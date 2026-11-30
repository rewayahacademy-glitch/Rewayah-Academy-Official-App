// V1-BRANCHER-NOMS (directeur, 29/11/2026) : la ligne « Nom a verifier » du
// dossier de l'eleve et de la page Famille, et le geste « Corriger le nom »
// (`corriger_nom`, capacite `comptes.corriger`).
//
// N2 : aucune correction automatique. Les champs sont prerempli par la
// proposition du constat (`LigneNomAVerifier.constat`) et restent modifiables ;
// le motif est obligatoire ; les memes valeurs que le nom actuel font « Confirmer
// le nom » (rien ne change, la direction a verifie). Le serveur repond au format
// uniforme `{ok, code, message, params}` : chaque refus a sa phrase, qui dit
// quoi faire (`ge.codes.nom_*`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/port_noms.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/identite/nom_a_verifier.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/lien_fleche.dart';
import '../admin_personnes/dossier/feuille_confirmation.dart';
import 'libelles_eleves.dart' show nomComplet;
import 'noms_a_verifier_ui.dart';

/// Les refus du geste qui ont leur propre phrase (`ge.codes.nom_<code>`) : les
/// autres retombent sur la phrase generale du code.
const Set<String> _refusNom = <String>{
  'parametre_invalide',
  'introuvable',
  'etat_incompatible',
  'rien_a_changer',
  'motif_requis',
  'cle_deja_utilisee',
  'doublon_probable',
};

/// La ligne « Nom a verifier » : le motif dit en mots et, pour qui a la
/// capacite `comptes.corriger`, le lien « Corriger le nom ».
class BlocNomAVerifier extends ConsumerWidget {
  /// Cree le bloc de [ligne]. [surFait] relit ce que la page montre du nom
  /// (le dossier, la famille) apres une correction ou une confirmation.
  const BlocNomAVerifier({
    required this.ligne,
    required this.surFait,
    super.key,
  });

  /// Ce que le serveur dit de la personne.
  final LigneNomAVerifier ligne;

  /// Relit la page apres le geste.
  final VoidCallback surFait;

  /// La cle du bloc.
  static const Key cle = ValueKey<String>('bloc-nom-a-verifier');

  /// Le lien « Corriger le nom ».
  static const Key cleCorriger = ValueKey<String>('nom-corriger');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.nomsDoubles.verif.dossier;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    // Une identite masquee ne se corrige pas : les champs n'auraient rien a
    // montrer. Le droit de corriger, lui, vient du serveur.
    final bool peutCorriger =
        caps.a(CapaciteDirection.comptesCorriger) && ligne.prenom != null;
    return Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          k.titre,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(
          phraseMotifsNom(ligne),
          style: palette.inkStrong.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        if (peutCorriger) ...<Widget>[
          Ecart.vSm,
          LienFleche(
            key: cleCorriger,
            libelle: k.corriger,
            onPress: () => FeuilleCorrigerNom.ouvrir(
              context,
              ligne: ligne,
              surFait: surFait,
            ),
          ),
        ],
      ],
    );
  }
}

/// La feuille « Corriger le nom ».
class FeuilleCorrigerNom extends ConsumerStatefulWidget {
  /// Cree la feuille de [ligne].
  const FeuilleCorrigerNom({
    required this.ligne,
    required this.surFait,
    super.key,
  });

  /// La personne dont le nom est a verifier.
  final LigneNomAVerifier ligne;

  /// Relit la page apres le geste.
  final VoidCallback surFait;

  /// Le champ du prenom.
  static const Key clePrenom = ValueKey<String>('nom-prenom');

  /// Le champ du nom.
  static const Key cleNom = ValueKey<String>('nom-nom');

  /// Ouvre la feuille ; rend vrai si le geste a abouti.
  static Future<bool?> ouvrir(
    BuildContext context, {
    required LigneNomAVerifier ligne,
    required VoidCallback surFait,
  }) => AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.nomsDoubles.verif.dossier.titreFeuille,
    libelleFermer: t.ge.eleves.dossier.placement.fermer,
    constructeur: (BuildContext _) =>
        FeuilleCorrigerNom(ligne: ligne, surFait: surFait),
  );

  @override
  ConsumerState<FeuilleCorrigerNom> createState() => _EtatFeuilleNom();
}

class _EtatFeuilleNom extends ConsumerState<FeuilleCorrigerNom> {
  late final TextEditingController _prenom;
  late final TextEditingController _nom;

  @override
  void initState() {
    super.initState();
    // La proposition du constat, modifiable ; sans constat (nom suppose, sans
    // mot en double), le nom tel qu'il est : le confirmer ne change rien.
    final ConstatNom? c = widget.ligne.constat;
    _prenom = TextEditingController(
      text: c?.prenomPropose ?? widget.ligne.prenom ?? '',
    );
    _nom = TextEditingController(text: c?.nomPropose ?? widget.ligne.nom ?? '');
  }

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    super.dispose();
  }

  String get _p => _prenom.text.trim();
  String get _n => _nom.text.trim();

  /// Vrai quand les valeurs sont celles du nom actuel : le geste confirme.
  bool get _identique =>
      _p == (widget.ligne.prenom ?? '').trim() &&
      _n == (widget.ligne.nom ?? '').trim();

  Future<void> _envoyer(String motif, String cle) async {
    if (_p.isEmpty || _n.isEmpty) {
      throw const GesteRefuse('nom_parametre_invalide');
    }
    try {
      await ref
          .read(portNomsAVerifierProvider)
          .corriger(
            profil: widget.ligne.id,
            prenom: _p,
            nom: _n,
            motif: motif,
            cle: cle,
          );
    } on GesteRefuse catch (e) {
      if (_refusNom.contains(e.code)) {
        throw GesteRefuse('nom_${e.code}', e.params);
      }
      rethrow;
    }
    ref.invalidate(nomsAVerifierParIdProvider);
    widget.surFait();
  }

  @override
  Widget build(BuildContext context) {
    final k = t.nomsDoubles.verif.dossier;
    final String complet = nomComplet(_p, _n);
    return FeuilleConfirmation(
      phrase: k.phrase,
      libelleAction: _identique ? k.confirmer : k.corriger,
      fait: _identique ? k.confirme(nom: complet) : k.corrige(nom: complet),
      onConfirmer: _envoyer,
      details: <Widget>[
        ChampEtiquete(
          cleChamp: FeuilleCorrigerNom.clePrenom,
          libelle: k.prenom,
          controller: _prenom,
          onChanged: (String _) => setState(() {}),
        ),
        ChampEtiquete(
          cleChamp: FeuilleCorrigerNom.cleNom,
          libelle: k.nom,
          controller: _nom,
          onChanged: (String _) => setState(() {}),
        ),
      ],
    );
  }
}
