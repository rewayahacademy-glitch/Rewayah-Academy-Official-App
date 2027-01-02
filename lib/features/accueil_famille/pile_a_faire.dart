import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/port_reponse_presentation.dart'
    show demandesPresentationProvider;
import '../../core/attente_classe/modele_attente.dart';
import '../../core/capacites/consentements_supabase.dart'
    show accordsTitulaireProvider, acceptationObservation;
import '../../core/dossier/whatsapp_famille.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/mouvement/apparition_douce.dart';
import '../../core/offres/port_suivi_demandes.dart'
    show portSuiviDemandesProvider, suiviDemandesProvider;
import '../../core/placer/port_placer.dart' show mesAutresHeuresProvider;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/section_header.dart';
import '../attente_classe/carte_suivi_attente.dart';
import '../attente_classe/suivi_attente_page.dart' show CheminsAttente;
import '../consentements/consentement_observation_page.dart';
import '../placer/autre_heure_demandee.dart';
import '../presentation_tuteur/demandes_presentation_page.dart'
    show CarteDemandePresentation;
import '../suivi_demandes/carte_suivi_demandes.dart';
import 'ligne_whatsapp_famille.dart';

/// La pile « À faire » de l'Accueil de la famille.
///
/// Un seul endroit pour ce qui attend un geste de la famille : l'alerte d'acces
/// ou d'appareil ([alerte], rendue par l'Accueil), le suivi d'une demande de
/// classe, la demande de presentation, l'invite de l'accord des visites et le
/// numero WhatsApp. **Aucune carte n'est supprimee** : ce sont les memes
/// cartes, chacune garde son geste, sa cle et sa regle d'affichage ; elles ne
/// sont plus empilees au-dessus de la carte de la seance.
///
/// Quand rien n'attend la famille, la pile disparait entiere (un titre sans
/// ligne serait un bloc vide) ; le compteur ne compte que ce qui s'affiche.
class PileAFaire extends ConsumerWidget {
  /// Cree la pile. [alerte] : le blocage ou l'acces a regler, sinon `null`.
  const PileAFaire({super.key, this.alerte});

  /// La cle de la pile (tests).
  static const Key pileKey = ValueKey<String>('accueil-pile-a-faire');

  /// L'alerte d'acces ou d'appareil, en tete de la pile.
  final Widget? alerte;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int n = (alerte == null ? 0 : 1) + compterALaFaire(ref);
    if (n == 0) return const ApparitionPresence(child: null);
    return ApparitionPresence(
      child: Column(
        key: pileKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            header: true,
            child: SectionHeader(
              titre: t.tuteur.accueil.aFaireTitre,
              compteur: n,
            ),
          ),
          Ecart.vMd,
          ?alerte,
          if (alerte != null) Ecart.vMd,
          // Une autre heure demandee, pour reunir des eleves : une reponse.
          const AutresHeuresDemandees(),
          const CarteSuiviAttente(
            chemins: CheminsAttente.tuteur,
            repli: CarteSuiviDemandes(),
          ),
          const CarteDemandePresentation(),
          // Les comptes d'avant l'accord des visites y sont conduits.
          const InviteConsentementObservation(),
          // Les comptes sans numero le donnent ici.
          const LigneWhatsappFamille(),
          Ecart.vLg,
        ],
      ),
    );
  }
}

/// Combien de cartes de la pile s'affichent, selon **la regle d'affichage de
/// chacune** (relue ici pour ne compter que le visible).
int compterALaFaire(WidgetRef ref) {
  var n = ref.watch(mesAutresHeuresProvider).value?.length ?? 0;
  // Suivi de la demande de classe, ou son ancienne carte tant que le suivi
  // n'est pas branche.
  if (ref.watch(portSuiviAttenteProvider) == null) {
    if (ref.watch(portSuiviDemandesProvider) != null) {
      final suivies = ref.watch(suiviDemandesProvider);
      final bool echec = !suivies.hasValue && suivies.hasError;
      if (echec || (suivies.value?.isNotEmpty ?? false)) n++;
    }
  } else {
    final lues = ref.watch(suivisAttenteProvider);
    if (!lues.hasValue && lues.hasError) {
      n++;
    } else {
      n += suivisPourAccueil(lues.value ?? const <SuiviAttente>[]).length;
    }
  }
  if (ref.watch(demandesPresentationProvider).value?.isNotEmpty ?? false) {
    n++;
  }
  final accords = ref.watch(accordsTitulaireProvider).value;
  if (accords != null && acceptationObservation(accords) == null) n++;
  final EtatWhatsapp? wa = ref.watch(monWhatsappProvider).value;
  if (wa != null && wa.possible && wa.numero == null) n++;
  return n;
}
