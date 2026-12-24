// Preparer un versement : a qui, combien il reste, par quel prestataire. Le
// serveur arrete le montant ; rien ne part, et une autre personne doit valider.
//
// Deduit : le mois, le montant, le prestataire s'il n'y en a qu'un. Choisi : le
// prestataire. Saisi : pourquoi ne pas passer par Wise, si ce mois est deja
// dans un fichier Wise.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/capacites/port_versement_ordres.dart';
import '../../../../core/fraicheur/avis_ephemere.dart';
import '../../../../core/i18n/strings.g.dart';
import '../../../../core/reseau/service_reseau.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/action_principale.dart';
import '../../../../core/widgets/carte_lignes.dart';
import '../../../../core/widgets/champ_etiquete.dart';
import '../../../../core/widgets/choice_card_group.dart';
import '../../../../core/widgets/ligne_cle_valeur.dart';
import '../../../../core/widgets/montant_argent.dart';
import '../../../../core/widgets/setting_row.dart';
import '../../../paiements_recus/etat_coordonnees.dart' show libelleMoisPaie;
import 'lignes_versement.dart';
import 'phrases_versement.dart';
import 'resultat_inconnu.dart';
import 'tableau_versements.dart';

/// Vrai pour un motif que le serveur accepte (3 a 500 caracteres).
bool motifVersementValable(String motif) =>
    motif.length >= 3 && motif.length <= 500;

/// La personne a payer, et « Preparer le versement ».
class PreparerVersement extends ConsumerStatefulWidget {
  /// Cree le bloc.
  const PreparerVersement({
    required this.personne,
    required this.mois,
    required this.onOrdre,
    required this.onPersonne,
    super.key,
  });

  /// La personne.
  final PersonneAVerser personne;

  /// Le mois de paie.
  final DateTime mois;

  /// Recoit le versement prepare, ou celui qui etait deja en cours.
  final ValueChanged<OrdreVersement> onOrdre;

  /// Recoit la personne relue ; nulle s'il ne lui reste rien a verser.
  final ValueChanged<PersonneAVerser?> onPersonne;

  /// La cle du bouton.
  static const Key cleAction = ValueKey<String>('versement-preparer');

  /// La cle du champ « Pourquoi ne pas passer par Wise ».
  static const Key cleMotif = ValueKey<String>('versement-pourquoi');

  /// La cle d'un prestataire.
  static Key cleVoie(VoieVersement v) =>
      ValueKey<String>('versement-voie-${v.name}');

  @override
  ConsumerState<PreparerVersement> createState() => _PreparerVersementEtat();
}

class _PreparerVersementEtat extends ConsumerState<PreparerVersement> {
  final TextEditingController _motif = TextEditingController();
  late VoieVersement? _voie = _seule(widget.personne);

  /// Une cle par prestataire choisi : rejouee, elle rend le meme versement.
  String _cle = const Uuid().v4();
  bool _envoi = false;
  bool _inconnu = false;
  bool _verification = false;
  bool _verificationRatee = false;
  bool _rien = false;
  String? _erreurMotif;

  static VoieVersement? _seule(PersonneAVerser p) =>
      p.voiesPossibles.length == 1 ? p.voiesPossibles.single : null;

  @override
  void didUpdateWidget(PreparerVersement ancien) {
    super.didUpdateWidget(ancien);
    // Relue apres un refus : un prestataire devenu impossible n'est plus
    // retenu, et aucun autre ne se choisit a la place de la personne (le bouton
    // est au meme endroit). Un seul active : rien a choisir.
    if (!widget.personne.voiesPossibles.contains(_voie)) {
      _voie = widget.personne.refus.length == 1
          ? _seule(widget.personne)
          : null;
    }
  }

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _preparer(VoieVersement voie) async {
    if (_envoi) return;
    final String motif = _motif.text.trim();
    final bool motifAttendu = widget.personne.demandeUnMotif(voie);
    if (motifAttendu && !motifVersementValable(motif)) {
      setState(() => _erreurMotif = t.admin.finance.versements.refus.motif);
      return;
    }
    final ProviderContainer portee = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final AvisEphemereControleur avis = portee.read(
      avisEphemereProvider.notifier,
    );
    final PortVersementOrdres port = portee.read(portVersementOrdresProvider);
    setState(() {
      _envoi = true;
      _rien = false;
      _erreurMotif = null;
    });
    try {
      final OrdreVersement o = await avecCodeSiDemande(
        context,
        () => port.preparer(
          enseignantId: widget.personne.enseignantId,
          mois: widget.mois,
          voie: voie,
          cle: _cle,
          motif: motifAttendu ? motif : null,
        ),
      );
      avis.reussite(t.admin.finance.versements.preparer.fait);
      if (mounted) widget.onOrdre(o);
    } on RefusVersement catch (e) {
      final String cause = phraseRefusVersement(e.cle, voie: voie);
      if (mounted && e.cle == RefusVersement.motifInvalide) {
        setState(() => _erreurMotif = cause);
      } else {
        avis.echec(cause);
        await _relire(port);
      }
    } on Object {
      if (mounted) {
        setState(() => _inconnu = true);
      } else {
        avis.echec(t.admin.finance.versements.inconnu.phrase);
      }
    } finally {
      relireVersements(portee);
      if (mounted) setState(() => _envoi = false);
    }
  }

  /// Relit le mois : un versement en cours pour cette personne s'ouvre, sinon
  /// ce que le serveur en dit maintenant. Faux si rien n'a pu etre lu.
  Future<bool> _relire(PortVersementOrdres port) async {
    final TableauVersements lu;
    try {
      lu = await port.tableau(mois: widget.mois);
    } on Object {
      return false;
    }
    if (!mounted) return true;
    final String id = widget.personne.enseignantId;
    final OrdreVersement? enCours = lu.ordres
        .where((OrdreVersement o) => o.enCours && o.enseignantId == id)
        .firstOrNull;
    if (enCours != null) {
      widget.onOrdre(enCours);
    } else if (lu.refus == null) {
      widget.onPersonne(
        lu.personnes
            .where((PersonneAVerser p) => p.enseignantId == id)
            .firstOrNull,
      );
    }
    return true;
  }

  Future<void> _verifier() async {
    if (_verification) return;
    setState(() => _verification = true);
    final bool lu = await _relire(ref.read(portVersementOrdresProvider));
    if (!mounted) return;
    setState(() {
      _verification = false;
      _verificationRatee = !lu;
      _inconnu = !lu;
      _rien = lu;
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = t.admin.finance.versements;
    final PersonneAVerser p = widget.personne;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    final VoieVersement? voie = _voie;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            nomEtMatricule(p.nom, p.matricule),
            style: textes.titleMedium,
          ),
        ),
        Ecart.vSm,
        MontantArgent(p.reste, taille: TailleMontant.grand),
        Ecart.vXs,
        Text(v.reste, style: attenue),
        Ecart.vMd,
        LigneCleValeur(
          cle: t.admin.finance.paieWise.mois,
          valeur: libelleMoisPaie(widget.mois),
        ),
        AVerifierVersement.fichier(p.fichierWiseLe),
        Ecart.vLg,
        if (_inconnu)
          ResultatInconnu(
            enCours: _verification,
            ratee: _verificationRatee,
            onVerifier: () => unawaited(_verifier()),
          )
        else ...<Widget>[
          Semantics(
            header: true,
            child: Text(v.preparer.payerPar, style: textes.titleMedium),
          ),
          Ecart.vXs,
          Text(v.preparer.payerParPhrase, style: attenue),
          Ecart.vMd,
          _prestataires(p),
          if (voie != null) ...<Widget>[
            if (p.demandeUnMotif(voie)) ...<Widget>[
              Ecart.vLg,
              ChampEtiquete(
                cleChamp: PreparerVersement.cleMotif,
                libelle: v.preparer.pourquoi,
                controller: _motif,
                aide: v.preparer.pourquoiAide,
                erreur: _erreurMotif,
                obligatoire: true,
                maxLines: 3,
                lectureSeule: _envoi,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (String _) {
                  if (_erreurMotif != null) setState(() => _erreurMotif = null);
                },
              ),
            ],
            Ecart.vXl,
            if (_rien) const RienEnregistre(),
            if (horsLigne)
              Text(t.admin.finance.pai.horsLigne, style: attenue)
            else
              ActionPrincipale(
                key: PreparerVersement.cleAction,
                libelle: v.preparer.action,
                enCours: _envoi,
                onPress: () => unawaited(_preparer(voie)),
              ),
          ],
        ],
      ],
    );
  }

  /// Aucun possible, ou un seul active : des lignes, sans faux choix. Sinon un
  /// choix, ou chaque prestataire impossible dit pourquoi.
  Widget _prestataires(PersonneAVerser p) {
    if (p.voiesPossibles.isEmpty || p.refus.length == 1) {
      return CarteLignes(
        lignes: <Widget>[
          for (final MapEntry<VoieVersement, String?> e in p.refus.entries)
            SettingRow(
              key: PreparerVersement.cleVoie(e.key),
              title: e.key.nom,
              description: p.voiesPossibles.contains(e.key)
                  ? null
                  : phraseRefusVersement(e.value!, voie: e.key),
            ),
        ],
      );
    }
    return IgnorePointer(
      ignoring: _envoi,
      child: ChoiceCardGroup(
        // Ce composant garde sa propre selection : il repart de [_voie] quand
        // les prestataires possibles changent.
        key: ValueKey<String>(
          p.voiesPossibles.map((VoieVersement v) => v.name).join(','),
        ),
        autoriserSaisieLibre: false,
        valeurInitiale: ReponseChoix(valeurs: <String>{?_voie?.name}),
        options: <OptionChoix>[
          for (final MapEntry<VoieVersement, String?> e in p.refus.entries)
            OptionChoix(
              cle: PreparerVersement.cleVoie(e.key),
              valeur: e.key.name,
              libelle: e.key.nom,
              disponible: p.voiesPossibles.contains(e.key),
              raisonIndisponible: e.value == null
                  ? null
                  : phraseRefusVersement(e.value!, voie: e.key),
            ),
        ],
        onChange: (ReponseChoix r) => setState(() {
          _voie = r.valeurs.isEmpty
              ? null
              : VoieVersement.values.byName(r.valeurs.first);
          _cle = const Uuid().v4();
          _erreurMotif = null;
          _rien = false;
        }),
      ),
    );
  }
}
