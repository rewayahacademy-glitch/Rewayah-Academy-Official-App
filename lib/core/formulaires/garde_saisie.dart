import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n/strings.g.dart';
import '../widgets/confirm_destructive.dart';

/// LG-7 (22/12/2026) : un texte écrit dans une feuille ne se perd plus quand on
/// la glisse, qu'on touche à côté, qu'on presse Échap ou qu'on revient en
/// arrière : la feuille demande d'abord.
///
/// Posée une fois par `AppBottomSheet`. Elle suit le champ qui a le focus : ce
/// que la personne écrit compte, un champ rempli par l'écran ne compte pas. Un
/// champ de recherche ou un code reçu ne se perd pas : ils ne comptent pas non
/// plus. Une feuille qui ferme après son geste (`Navigator.pop`) passe sans
/// question, et une feuille qui porte déjà sa propre `PopScope` pose la sienne.
class GardeSaisie extends StatefulWidget {
  /// Cree la garde.
  const GardeSaisie({required this.child, super.key});

  /// Le contenu de la feuille.
  final Widget child;

  @override
  State<GardeSaisie> createState() => _GardeSaisieEtat();
}

class _GardeSaisieEtat extends State<GardeSaisie> {
  /// Le texte de chaque champ quand la personne y est entrée.
  final Map<TextEditingController, String> _departs =
      <TextEditingController, String>{};
  bool _ecrit = false;
  bool _demande = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_surFocus);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_surFocus);
    for (final TextEditingController c in _departs.keys) {
      c.removeListener(_relire);
    }
    super.dispose();
  }

  void _surFocus() {
    final BuildContext? foyer = FocusManager.instance.primaryFocus?.context;
    if (!mounted || foyer == null || !foyer.mounted) return;
    if (foyer.findAncestorStateOfType<_GardeSaisieEtat>() != this) return;
    final EditableText? champ = foyer
        .findAncestorWidgetOfExactType<EditableText>();
    if (champ == null || !_compte(champ)) return;
    if (_departs.containsKey(champ.controller)) return;
    _departs[champ.controller] = champ.controller.text;
    champ.controller.addListener(_relire);
  }

  static bool _compte(EditableText champ) =>
      !champ.readOnly &&
      champ.textInputAction != TextInputAction.search &&
      !(champ.autofillHints?.contains(AutofillHints.oneTimeCode) ?? false);

  bool _change(TextEditingController c) =>
      c.text.trim().isNotEmpty && c.text != _departs[c];

  void _relire() {
    // Une feuille qui porte sa propre garde sait si son texte est déjà parti :
    // celle-ci s'efface, deux gardes poseraient deux questions.
    final bool ecrit = _departs.keys.any(_change) && _lire().autreGarde == null;
    if (mounted && ecrit != _ecrit) setState(() => _ecrit = ecrit);
  }

  /// Ce que la feuille montre encore (un champ parti de l'écran, envoyé ou
  /// étape suivante, n'est plus à perdre) et, si elle porte sa propre garde,
  /// si celle-ci laisse sortir.
  ({bool texte, bool? autreGarde}) _lire() {
    bool texte = false;
    bool? autreGarde;
    void visiter(Element e) {
      final Widget w = e.widget;
      if (w is EditableText &&
          _departs.containsKey(w.controller) &&
          _change(w.controller)) {
        texte = true;
      }
      if (w is PopScope && w.child != widget.child) {
        autreGarde = (autreGarde ?? true) && w.canPop;
      }
      e.visitChildElements(visiter);
    }

    context.visitChildElements(visiter);
    return (texte: texte, autreGarde: autreGarde);
  }

  Future<void> _surSortie(bool faite, Object? _) async {
    if (faite || _demande || !_ecrit) return;
    final ({bool texte, bool? autreGarde}) lu = _lire();
    if (lu.autreGarde == false) return;
    final NavigatorState navigateur = Navigator.of(context);
    if (lu.texte && lu.autreGarde == null) {
      final s = t.formulaire.sortie;
      _demande = true;
      final bool abandon = await ConfirmDestructive.demander(
        context,
        question: s.question,
        consequence: s.consequence,
        libelleConfirmer: s.abandonner,
        libelleAnnuler: s.continuer,
      );
      _demande = false;
      if (!abandon || !mounted) return;
    }
    navigateur.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !_ecrit,
    onPopInvokedWithResult: (bool faite, Object? r) =>
        unawaited(_surSortie(faite, r)),
    child: widget.child,
  );
}
