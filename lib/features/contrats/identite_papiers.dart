// Ce que l'enseignant donne pour ses papiers : son nom comme sur le passeport,
// et des informations facultatives qu'il peut effacer quand il veut. Le numero de
// passeport ne se demande jamais en entier.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contrats/contrats.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/pays_iso.dart' show nomDuPays;
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/zone_saisie.dart';
import '../attente_classe/presentation_familles_page.dart' show choisirUnPays;

/// Les cles de la feuille, pour les tests.
abstract final class ClesIdentite {
  /// Le nom en lettres latines.
  static const Key nom = ValueKey<String>('identite-nom');

  /// La nationalite.
  static const Key nationalite = ValueKey<String>('identite-nationalite');

  /// L'adresse.
  static const Key adresse = ValueKey<String>('identite-adresse');

  /// La fin du numero de passeport.
  static const Key pieceFin = ValueKey<String>('identite-piece-fin');

  /// « Enregistrer ».
  static const Key enregistrer = ValueKey<String>('identite-enregistrer');
}

/// L'age minimal d'un enseignant : le calendrier s'ouvre sur une date possible.
const int _ageMinimal = 18;
const int _premiereAnnee = 1920;

/// Ouvre « Mes informations pour les papiers ».
Future<void> ouvrirIdentitePapiers(BuildContext context) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.contrats.identite.ligne,
      constructeur: (BuildContext _) => const _FeuilleIdentite(),
    );

class _FeuilleIdentite extends ConsumerWidget {
  const _FeuilleIdentite();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      BlocAsynchrone<IdentitePapiers>(
        valeur: ref.watch(identitePapiersProvider),
        squelette: const Skeleton.liste(),
        titreEchec: t.contrats.identite.erreurLecture,
        onReessayer: () => ref.invalidate(identitePapiersProvider),
        construire: (IdentitePapiers i) => _Formulaire(depart: i),
      );
}

enum _Champ { nom, adresse, pieceFin }

class _Formulaire extends ConsumerStatefulWidget {
  const _Formulaire({required this.depart});

  final IdentitePapiers depart;

  @override
  ConsumerState<_Formulaire> createState() => _EtatFormulaire();
}

class _EtatFormulaire extends ConsumerState<_Formulaire> {
  late final TextEditingController _nom = TextEditingController(
    text: widget.depart.nom,
  );
  late final TextEditingController _adresse = TextEditingController(
    text: widget.depart.adresse,
  );
  late final TextEditingController _pieceFin = TextEditingController(
    text: widget.depart.pieceFin,
  );
  late DateTime? _naissance = widget.depart.naissance;
  late String? _nationalite = widget.depart.nationalite;
  (_Champ, String)? _manque;
  bool _envoi = false;

  @override
  void dispose() {
    _nom.dispose();
    _adresse.dispose();
    _pieceFin.dispose();
    super.dispose();
  }

  String? _phrase(_Champ c) => _manque?.$1 == c ? _manque?.$2 : null;

  (_Champ, String)? _cherche() {
    final i = t.contrats.identite;
    final String nom = _nom.text.trim();
    // Au moins une lettre latine et aucune lettre d'une autre ecriture : la
    // regle fine est au serveur.
    if (nom.length < 3 || !RegExp(r'^[ -~À-ɏḀ-ỿ’ʼʿʾ]+$').hasMatch(nom)) {
      return (_Champ.nom, i.erreurNom);
    }
    final String adresse = _adresse.text.trim();
    if (adresse.isNotEmpty && (adresse.length < 5 || adresse.length > 200)) {
      return (_Champ.adresse, i.erreurAdresse);
    }
    final String fin = _pieceFin.text.trim();
    if (fin.isNotEmpty && !RegExp(r'^[A-Za-z0-9]{2,4}$').hasMatch(fin)) {
      return (_Champ.pieceFin, i.erreurPiece);
    }
    return null;
  }

  String? _texte(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _enregistrer() async {
    if (_envoi) return;
    final (_Champ, String)? manque = _cherche();
    setState(() => _manque = manque);
    if (manque != null) return;
    final PortContrats? port = ref.read(portContratsProvider);
    if (port == null) return;
    setState(() => _envoi = true);
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    final i = t.contrats.identite;
    try {
      await port.enregistrerIdentite(
        IdentitePapiers(
          nom: _texte(_nom),
          naissance: _naissance,
          nationalite: _nationalite,
          adresse: _texte(_adresse),
          pieceFin: _texte(_pieceFin),
        ),
      );
      avis.reussite(i.fait);
      if (!mounted) return;
      ref
        ..invalidate(identitePapiersProvider)
        ..invalidate(contratProvider)
        ..invalidate(contratsPersonneProvider);
      Navigator.of(context).pop();
    } on ContratRefuse catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        if (e.raison == RefusContrat.nom) _manque = (_Champ.nom, i.erreurNom);
      });
      if (e.raison != RefusContrat.nom) avis.echec(i.erreur);
    } on Object {
      if (mounted) setState(() => _envoi = false);
      avis.echec(i.erreur);
    }
  }

  Future<void> _choisirNationalite() async {
    final String? code = await choisirUnPays(
      context,
      titre: t.contrats.identite.choisirPays,
      libelleEffacer: t.contrats.identite.effacerNationalite,
    );
    if (code == null || !mounted) return;
    setState(() => _nationalite = code.isEmpty ? null : code);
  }

  @override
  Widget build(BuildContext context) {
    final i = t.contrats.identite;
    final DateTime jour = ref.watch(horlogeFormulairesProvider)();
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          i.intro,
          style: palette.inkMuted.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vXl,
        ZoneSaisie(
          controleur: _nom,
          cleChamp: ClesIdentite.nom,
          libelle: i.nom,
          explication: i.commePasseport,
          erreur: _phrase(_Champ.nom),
          maxLignes: 1,
          sens: TextDirection.ltr,
          majuscules: TextCapitalization.words,
          actionClavier: TextInputAction.next,
        ),
        Ecart.vXl,
        ChampDate(
          libelle: i.naissance,
          valeur: _naissance,
          aujourdhui: jour,
          premier: DateTime(_premiereAnnee),
          dernier: DateTime(jour.year - _ageMinimal, jour.month, jour.day),
          aide: i.commePasseport,
          onChoix: (DateTime d) => setState(() => _naissance = d),
        ),
        if (_naissance != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              libelle: i.effacerNaissance,
              fleche: false,
              alignerEnDebut: true,
              onPress: () => setState(() => _naissance = null),
            ),
          ),
        Ecart.vXl,
        CarteLignes(
          lignes: <Widget>[
            SettingRow(
              key: ClesIdentite.nationalite,
              title: i.nationalite,
              value: switch (_nationalite) {
                final String code => nomDuPays(code),
                null => i.choisirPays,
              },
              onPress: () => unawaited(_choisirNationalite()),
            ),
          ],
        ),
        Ecart.vXl,
        ZoneSaisie(
          controleur: _adresse,
          cleChamp: ClesIdentite.adresse,
          libelle: i.adresse,
          erreur: _phrase(_Champ.adresse),
          maxLignes: 3,
          sensDeLaFrappe: true,
        ),
        Ecart.vXl,
        ZoneSaisie(
          controleur: _pieceFin,
          cleChamp: ClesIdentite.pieceFin,
          libelle: i.pieceFin,
          explication: i.pieceFinAide,
          erreur: _phrase(_Champ.pieceFin),
          maxLignes: 1,
          sens: TextDirection.ltr,
          majuscules: TextCapitalization.characters,
          actionClavier: TextInputAction.done,
        ),
        Ecart.vXl,
        ActionPrincipale(
          key: ClesIdentite.enregistrer,
          libelle: i.enregistrer,
          enCours: _envoi,
          onPress: () => unawaited(_enregistrer()),
        ),
      ],
    );
  }
}
