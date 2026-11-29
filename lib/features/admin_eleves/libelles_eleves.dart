// Les mots et les tons des phases, des signaux et des etats de famille, et la
// marque de famille. Un seul endroit pour les pages Eleves, Familles et
// Famille (GESTION-ELEVES, V1-E-ELEVES-FAMILLES).

import 'package:flutter/material.dart';

import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/accent_profil.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/status_pill.dart';

/// Le mot d'une phase.
String libellePhase(PhaseEleve p) => switch (p) {
  PhaseEleve.accepteSansClasse => t.ge.eleves.phase.accepteSansClasse,
  PhaseEleve.enClasse => t.ge.eleves.phase.enClasse,
  PhaseEleve.enPause => t.ge.eleves.phase.enPause,
  PhaseEleve.suspendu => t.ge.eleves.phase.suspendu,
  PhaseEleve.parti => t.ge.eleves.phase.parti,
  PhaseEleve.inconnue => t.ge.eleves.signal.inconnu,
};

/// Le ton d'une phase.
TonEtat tonPhase(PhaseEleve p) => switch (p) {
  PhaseEleve.accepteSansClasse => TonEtat.avertissement,
  PhaseEleve.enClasse => TonEtat.succes,
  PhaseEleve.enPause => TonEtat.neutre,
  PhaseEleve.suspendu => TonEtat.alerte,
  PhaseEleve.parti || PhaseEleve.inconnue => TonEtat.neutre,
};

/// Le mot d'un signal.
String libelleSignal(SignalEleve s) => switch (s) {
  SignalEleve.paiementRetard => t.ge.eleves.signal.paiementRetard,
  SignalEleve.photoManquante => t.ge.eleves.signal.photoManquante,
  SignalEleve.dossierIncomplet => t.ge.eleves.signal.dossierIncomplet,
  SignalEleve.signalementOuvert => t.ge.eleves.signal.signalementOuvert,
  SignalEleve.demandeFamille => t.ge.eleves.signal.demandeFamille,
  SignalEleve.departPrevu => t.ge.eleves.signal.departPrevu,
  SignalEleve.accesEchu => t.ge.eleves.signal.accesEchu,
  _ => t.ge.eleves.signal.inconnu,
};

/// Le ton d'un signal : jamais le vert (un signal demande un regard).
TonEtat tonSignal(SignalEleve s) => switch (s) {
  SignalEleve.paiementRetard || SignalEleve.signalementOuvert => TonEtat.alerte,
  _ => TonEtat.avertissement,
};

/// Le mot de l'etat d'une famille.
String libelleEtatFamille(EtatFamille e) => switch (e) {
  EtatFamille.demandeEnvoyee => t.ge.familles.etat.demandeEnvoyee,
  EtatFamille.aCompleter => t.ge.familles.etat.aCompleter,
  EtatFamille.active => t.ge.familles.etat.active,
  EtatFamille.activeSignal => t.ge.familles.etat.activeSignal,
  EtatFamille.partie => t.ge.familles.etat.partie,
  EtatFamille.refusee => t.ge.familles.etat.refusee,
  EtatFamille.inscriptionInterrompue =>
    t.ge.familles.etat.inscriptionInterrompue,
  EtatFamille.inconnu => t.ge.eleves.signal.inconnu,
};

/// Le ton de l'etat d'une famille.
TonEtat tonEtatFamille(EtatFamille e) => switch (e) {
  EtatFamille.active => TonEtat.succes,
  EtatFamille.activeSignal || EtatFamille.aCompleter => TonEtat.avertissement,
  EtatFamille.demandeEnvoyee => TonEtat.accent,
  EtatFamille.partie ||
  EtatFamille.refusee ||
  EtatFamille.inconnu => TonEtat.neutre,
  EtatFamille.inscriptionInterrompue => TonEtat.avertissement,
};

/// « Prenom Nom », sans espace en trop.
String nomComplet(String prenom, String nom) => '$prenom $nom'.trim();

/// La marque de famille posee sur une ligne : nom court, nombre de membres,
/// teinte stable. **Le nom et le nombre disent tout, la teinte n'aide qu'a
/// reconnaitre les freres et soeurs** (jamais la couleur seule). Un toucher
/// ouvre la famille ; sans [onOuvrir], la marque est une simple etiquette.
class MarqueFamilleChip extends StatelessWidget {
  /// Cree la marque.
  const MarqueFamilleChip({required this.marque, super.key, this.onOuvrir});

  /// La marque lue du serveur.
  final MarqueFamille marque;

  /// Ouvre la page Famille.
  final VoidCallback? onOuvrir;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    // Une teinte douce parmi les six accents de profil (la couleur aide a
    // reconnaitre les freres et soeurs, le nom et le nombre disent tout).
    final AppColorPair teinte = palette.accentProfil(
      AccentProfil.values[marque.couleur % AccentProfil.values.length],
    );
    final TextStyle style = teinte.applyTo(
      Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
    );
    final Widget corps = DecoratedBox(
      decoration: teinte.decoration(borderRadius: AppRadius.arrondiFull),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          enTeteArabe(
            t.ge.eleves.marque(nom: marque.nom, n: '${marque.membres}'),
          ),
          style: style,
          textAlign: TextAlign.center,
        ),
      ),
    );
    final VoidCallback? ouvrir = onOuvrir;
    if (ouvrir == null) return corps;
    return Pressable(
      onPress: ouvrir,
      respecterCibleTactile: false,
      libelleSemantique: t.ge.eleves.marqueLue(
        nom: marque.nom,
        n: '${marque.membres}',
      ),
      child: Center(widthFactor: 1, child: corps),
    );
  }
}
