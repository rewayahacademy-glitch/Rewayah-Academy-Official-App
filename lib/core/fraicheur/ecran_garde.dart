// Une relecture rate : l'ecran garde ce qu'il montre, ou il cede la place
// (pilote, 25/12/2026).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;

import '../i18n/strings.g.dart';
import '../tc_horloge/mon_horloge.dart' show heureChezMoi;
import '../theme/app_delais.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../widgets/action_principale.dart';
import '../widgets/bloc_asynchrone.dart' show refusSansRelance;

/// Vrai quand l'erreur de [lecture] remplace l'ecran : rien n'a encore ete lu, ou
/// le serveur refuse cette page ([refusSansRelance]). Une panne (reseau, serveur
/// occupe) garde l'ecran deja juste ; s'il dure, [LectureAncienne] le dit.
bool erreurARemplacer(AsyncValue<Object?> lecture) {
  final Object? erreur = lecture.error;
  return erreur != null && (!lecture.hasValue || _refus(erreur));
}

/// Un refus rapporte par une lecture qui en suit une autre reste un refus ; une
/// panne, une panne.
bool _refus(Object erreur) => erreur is ProviderException
    ? _refus(erreur.exception)
    : refusSansRelance(erreur);

/// [child], et au-dessus, quand sa relecture rate depuis plus de
/// [AppDelais.lectureAncienne], l'heure ou il a ete lu avec « Reessayer » : une
/// seance annulee depuis ne reste pas affichee sans qu'on le dise.
class LectureAncienne extends StatefulWidget {
  /// Cree l'ensemble.
  const LectureAncienne({
    required this.valeurs,
    required this.onReessayer,
    required this.child,
    super.key,
  });

  /// Ce que [child] montre.
  final List<AsyncValue<Object?>> valeurs;

  /// Relit ; `null` : la ligne dit seulement l'heure.
  final VoidCallback? onReessayer;

  /// Le contenu.
  final Widget child;

  /// La cle de la ligne.
  static const Key cle = ValueKey<String>('lecture-ancienne');

  @override
  State<LectureAncienne> createState() => _EtatLecture();
}

class _EtatLecture extends State<LectureAncienne> {
  final GlobalKey _contenu = GlobalKey();
  final DateTime _montee = DateTime.now();

  /// La derniere lecture reussie vue ici.
  DateTime? _lue;
  Timer? _depuis;
  bool _ancienne = false;

  static bool _gardee(AsyncValue<Object?> v) =>
      v.hasError && !erreurARemplacer(v);

  @override
  void initState() {
    super.initState();
    _suivre();
  }

  @override
  void didUpdateWidget(LectureAncienne ancien) {
    super.didUpdateWidget(ancien);
    _suivre();
  }

  @override
  void dispose() {
    _depuis?.cancel();
    super.dispose();
  }

  void _suivre() {
    if (widget.valeurs.any(_gardee)) {
      _depuis ??= Timer(AppDelais.lectureAncienne, () {
        if (mounted) setState(() => _ancienne = true);
      });
      return;
    }
    _depuis?.cancel();
    _depuis = null;
    _ancienne = false;
    if (widget.valeurs.every((AsyncValue<Object?> v) => v.hasValue)) {
      _lue = DateTime.now();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget contenu = KeyedSubtree(key: _contenu, child: widget.child);
    if (!_ancienne) return contenu;
    final DateTime? lue = _lue;
    final Widget ligne = Wrap(
      key: LectureAncienne.cle,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      children: <Widget>[
        Text(
          lue == null
              ? t.reseau.luAvant(heure: heureChezMoi(_montee))
              : t.reseau.luA(heure: heureChezMoi(lue)),
          style: AppPalette.of(context).inkMuted.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
        if (widget.onReessayer case final VoidCallback relire)
          ActionPrincipale(
            libelle: t.commun.reessayer,
            niveau: NiveauAction.tertiaire,
            compacte: true,
            pleineLargeur: false,
            onPress: relire,
          ),
      ],
    );
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints place) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ligne,
          if (place.hasBoundedHeight) Flexible(child: contenu) else contenu,
        ],
      ),
    );
  }
}
