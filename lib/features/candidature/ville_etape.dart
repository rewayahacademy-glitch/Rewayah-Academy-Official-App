// HORLOGE-ET-LIEU, partie B (Q5, architecte, 12/11/2026) : la ville du
// candidat remplace l'etape du fuseau, et devient le lieu de l'enseignant (la
// direction la verifie). Le serveur recopie le nom, le pays, le fuseau et les
// coordonnees ; le questionnaire ne garde que le fuseau de la ville, qui
// commande l'heure de l'entretien comme avant (`fuseauIana`).
//
// Repli : tant que les fonctions du lieu ne sont pas installees sur le serveur
// (ou sans serveur), l'ancienne etape du fuseau reste celle de la personne.
//
// H20 (directeur, 18/12/2026) : le pays ou la personne vit est demande juste
// avant (`planifierParcours`) ; ses villes viennent en tete, et une ville d'un
// autre pays ne part qu'apres « Oui, c'est ma ville », reponse ecrite avec la
// ville (`confirmer_ma_ville`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/lieu/choix_ville.dart';
import '../../core/lieu/lieu.dart';
import '../../core/lieu/ville_pays.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart' show AttenteVivante;
import 'fuseau_etape.dart';

/// L'etape de la ville du candidat.
class VilleEtape extends ConsumerStatefulWidget {
  /// Cree l'etape.
  const VilleEtape({
    required this.options,
    required this.choisi,
    required this.onChange,
    this.paysDeclare,
    super.key,
  });

  /// H20 : le pays ou la personne a dit vivre (reponse `paysResidence`), ou
  /// `null` quand elle ne l'a pas encore donne.
  final String? paysDeclare;

  /// Les fuseaux que le serveur accepte pour le questionnaire.
  final List<String> options;

  /// Le fuseau retenu, s'il y en a un.
  final String? choisi;

  /// Appele avec le fuseau de la ville retenue.
  final ValueChanged<String> onChange;

  /// L'attente de l'enregistrement de la ville (tests).
  static const Key cleAttente = ValueKey<String>('ville-attente');

  @override
  ConsumerState<VilleEtape> createState() => _EtatVilleEtape();
}

class _EtatVilleEtape extends ConsumerState<VilleEtape> {
  bool _repli = false;
  bool _echec = false;

  /// H11-TER (directeur, 18/12/2026 : « tout bouton qui attend le serveur
  /// montre son attente ») : l'enregistrement de la ville attend le serveur ;
  /// l'attente se voit sous la liste, un second choix ne part pas.
  bool _enCours = false;

  Future<void> _choisir(Ville v) async {
    if (_enCours) return;
    // Une ville dont le fuseau n'est pas accepte par le questionnaire ne
    // peut pas partir : on le dit, sans rien enregistrer.
    if (!widget.options.contains(v.fuseau)) {
      setState(() => _echec = true);
      return;
    }
    setState(() {
      _echec = false;
      _enCours = true;
    });
    try {
      final String? pays = widget.paysDeclare;
      // H20 : une ville hors du pays declare a ete confirmee dans la liste ;
      // la reponse s'ecrit avec elle, sur le lieu.
      await (horsDuPaysDeclare(v, pays)
          ? ref.read(portVillePaysProvider).confirmer(v.id, paysDeclare: pays)
          : ref.read(portLieuProvider).enregistrer(v.id));
      if (!mounted) return;
      setState(() => _enCours = false);
      widget.onChange(v.fuseau);
    } on Object {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _echec = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_repli || ref.watch(portLieuProvider) is LieuAbsent) {
      return FuseauEtape(
        options: widget.options,
        choisi: widget.choisi,
        onChange: widget.onChange,
      );
    }
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(t.lieu.consigneEnseignant, style: textes.bodyMedium),
        Ecart.vXl,
        ChoixVille(
          paysDeclare: widget.paysDeclare,
          onChoisie: (Ville v) => unawaited(_choisir(v)),
          onIndisponible: () => setState(() => _repli = true),
        ),
        if (_enCours) ...<Widget>[
          Ecart.vMd,
          Row(
            key: VilleEtape.cleAttente,
            children: <Widget>[
              SizedBox.square(
                dimension: AppSpacing.xl,
                child: AttenteVivante(
                  encre: AppPalette.of(context).inkAccent
                      .applyTo(const TextStyle())
                      .color,
                ),
              ),
              Ecart.hSm,
              Expanded(
                child: Text(t.lieu.enregistrement, style: textes.bodyMedium),
              ),
            ],
          ),
        ],
        if (_echec) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              t.lieu.echec,
              style: AppPalette.of(context).inkAlert
                  .applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ),
        ],
      ],
    );
  }
}
