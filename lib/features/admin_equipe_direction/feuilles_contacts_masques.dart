// GESTION-ELEVES, V1-E-EQUIPE : les deux feuilles de la page « Contacts
// masques » : lire le message signale (motif obligatoire, lecture tracee par le
// serveur) et traiter le signalement (une decision, une note facultative).
// Mêmes regles que les autres feuilles de l'equipe : action attendue, cle
// d'idempotence gardee, refus nomme dans la feuille.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/gestion_eleves/port_contacts_masques.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/zone_saisie.dart';
import 'feuilles_equipe_direction.dart';
import 'libelles_equipe_direction.dart';

PortContactsMasques _port(WidgetRef ref) {
  final PortContactsMasques? p = ref.read(portContactsMasquesProvider);
  if (p == null) throw const CapaciteIndisponible(dependanceContactsMasques);
  return p;
}

// ---------------------------------------------------------------------------
// Lire le message signale
// ---------------------------------------------------------------------------

/// La feuille « Lire le message » : le motif d'abord, puis les deux textes.
class FeuilleLireSignalement extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleLireSignalement({
    required this.signalement,
    required this.onFermer,
    super.key,
  });

  /// Le signalement a lire.
  final SignalementContact signalement;

  /// La personne ferme la feuille.
  final VoidCallback onFermer;

  @override
  ConsumerState<FeuilleLireSignalement> createState() => _EtatLire();
}

class _EtatLire extends ConsumerState<FeuilleLireSignalement>
    with EnvoiEquipeDirection<FeuilleLireSignalement> {
  final TextEditingController _motif = TextEditingController();
  MessageSignale? _lu;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!motifValable(_motif.text)) {
      setState(() => tente = true);
      return;
    }
    await envoyerSans((String _) async {
      _lu = await _port(ref)
          .lire(widget.signalement.id, motif: _motif.text.trim());
      return '';
    }, (String _) => setState(() => enCours = false));
  }

  @override
  Widget build(BuildContext context) {
    final f = t.ge.antifuite.lire;
    final MessageSignale? lu = _lu;
    if (lu != null) return _lecture(context, lu);
    return Column(
      key: const ValueKey<String>('feuille-lire-signalement'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(f.consequence),
        Ecart.vLg,
        champMotif(
          controleur: _motif,
          libelle: f.motif,
          aide: f.motifAide,
          tente: tente,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.envoyer,
          onEnvoyer: _valider,
          onAnnuler: widget.onFermer,
        ),
      ],
    );
  }

  Widget _lecture(BuildContext context, MessageSignale lu) {
    final f = t.ge.antifuite.lire;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      key: const ValueKey<String>('feuille-signalement-lu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (lu.envoyeLe != null) ...<Widget>[
          Text(f.envoyeLe(date: dateCourte(lu.envoyeLe!))),
          Ecart.vLg,
        ],
        Text(f.recu, style: textes.titleSmall),
        Ecart.vSm,
        SelectableText(lu.texteEnregistre),
        Ecart.vLg,
        Text(f.original, style: textes.titleSmall),
        Ecart.vSm,
        if (lu.texteOriginal == null)
          Text(f.aucunOriginal)
        else
          SelectableText(lu.texteOriginal!),
        Ecart.vXxl,
        ActionPrincipale(
          key: const ValueKey<String>('equipe-direction-fermer'),
          libelle: f.fermer,
          niveau: NiveauAction.secondaire,
          pleineLargeur: false,
          onPress: widget.onFermer,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Traiter le signalement
// ---------------------------------------------------------------------------

/// La feuille « Traiter le signalement » : une decision, une note facultative.
class FeuilleTraiterSignalement extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleTraiterSignalement({
    required this.signalement,
    required this.onFini,
    required this.onAnnuler,
    super.key,
  });

  /// Le signalement a traiter.
  final SignalementContact signalement;

  /// Le geste est fait : le message du retour.
  final ValueChanged<String> onFini;

  /// La personne renonce.
  final VoidCallback onAnnuler;

  @override
  ConsumerState<FeuilleTraiterSignalement> createState() => _EtatTraiter();
}

class _EtatTraiter extends ConsumerState<FeuilleTraiterSignalement>
    with EnvoiEquipeDirection<FeuilleTraiterSignalement> {
  final TextEditingController _note = TextEditingController();
  DecisionContact? _decision;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _noteValable {
    final int n = _note.text.trim().length;
    return n == 0 || (n >= 3 && n <= 500);
  }

  Future<void> _valider() async {
    final DecisionContact? d = _decision;
    if (d == null || !_noteValable) {
      setState(() => tente = true);
      return;
    }
    final String note = _note.text.trim();
    await envoyerSans((String c) async {
      await _port(ref).traiter(
        widget.signalement.id,
        d,
        note: note.isEmpty ? null : note,
        cle: c,
      );
      return t.ge.antifuite.traiter.ok;
    }, widget.onFini);
  }

  @override
  Widget build(BuildContext context) {
    final f = t.ge.antifuite.traiter;
    return Column(
      key: const ValueKey<String>('feuille-traiter-signalement'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(f.consequence),
        Ecart.vLg,
        Text(f.decision, style: Theme.of(context).textTheme.titleSmall),
        Ecart.vMd,
        ChoiceCardGroup(
          autoriserSaisieLibre: false,
          options: <OptionChoix>[
            for (final DecisionContact d in DecisionContact.values)
              OptionChoix(
                cle: ValueKey<String>('equipe-direction-decision-${d.code}'),
                valeur: d.code,
                libelle: libelleDecisionContact(d),
                description: aideDecisionContact(d),
              ),
          ],
          onChange: (ReponseChoix r) {
            if (r.valeurs.isEmpty) return;
            modifie(
              () => _decision = DecisionContact.depuisCode(r.valeurs.first),
            );
          },
        ),
        if (tente && _decision == null) ...<Widget>[
          Ecart.vSm,
          Text(
            f.choixManquant,
            key: const ValueKey<String>('equipe-direction-choix-manquant'),
          ),
        ],
        Ecart.vLg,
        ZoneSaisie(
          cleChamp: const ValueKey<String>('equipe-direction-note'),
          controleur: _note,
          libelle: f.note,
          aide: f.noteAide,
          erreur: tente && !_noteValable ? f.noteAide : null,
          onChanged: (String _) => modifie(() {}),
        ),
        ...bandeauRefus(),
        ...boutons(
          libelle: f.envoyer,
          onEnvoyer: _valider,
          onAnnuler: widget.onAnnuler,
        ),
      ],
    );
  }
}
