// VT-F (30/11/2026), VT-STOCK-E (01/12/2026) : a l'Accueil du tuteur, la carte
// de l'enfant sans classe mene au parcours « Choisir un creneau ». Quand le
// parcours est commence, elle dit ou l'on en etait et « Reprendre » rouvre
// cette etape, reponses gardees (`brouillonsVitrineProvider`). Elle disparait
// des qu'une demande vit pour cet enfant (la barre de suivi prend le relais).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bento_tile.dart';
import '../parcours_offres/brouillon_vitrine.dart';
import '../parcours_offres/libelles_parcours.dart';

/// Le nom d'une etape du parcours, tel que la carte le dit.
String nomEtapeVitrine(EtapeVitrine e) => switch (e) {
  EtapeVitrine.genre => t.vitrine.etapes.genre,
  EtapeVitrine.jours => t.vitrine.etapes.jours,
  EtapeVitrine.heure || EtapeVitrine.recherche => t.vitrine.etapes.heure,
  EtapeVitrine.places || EtapeVitrine.autres => t.vitrine.etapes.places,
  EtapeVitrine.photo => t.vitrine.etapes.photo,
  EtapeVitrine.verifier ||
  EtapeVitrine.envoyee => t.vitrine.etapes.verifier,
};

/// La carte « Choisir un creneau » de l'enfant choisi, a l'Accueil du tuteur.
class CarteChoisirClasse extends ConsumerWidget {
  /// Cree la carte de [apprenant], dont l'etape est « Horaire a choisir ».
  const CarteChoisirClasse({required this.apprenant, super.key});

  /// L'apprenant.
  final ParcoursApprenant apprenant;

  /// La cle du bouton (« Choisir un creneau » ou « Reprendre »).
  static const Key boutonKey = ValueKey<String>('carte-choisir-classe-bouton');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<SuiviAttente> suivis =
        ref.watch(suivisAttenteProvider).value ?? const <SuiviAttente>[];
    final EtapeVitrine? etape = ref
        .watch(brouillonsVitrineProvider)[apprenant.eleveId]
        ?.courante;
    // Une demande vit deja pour cet enfant : la barre de suivi le dit.
    if (etape == EtapeVitrine.envoyee ||
        suivis.any((SuiviAttente s) => s.eleveId == apprenant.eleveId)) {
      return const SizedBox.shrink();
    }
    final TextTheme textes = Theme.of(context).textTheme;
    return BentoTile(
      key: const ValueKey<String>('carte-choisir-classe'),
      contourFort: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(apprenant.prenom, style: textes.bodySmall),
          Ecart.vXs,
          Text(t.vitrine.titre, style: textes.titleMedium),
          Ecart.vSm,
          Text(
            etape == null
                ? detailEtape(
                    EtapeParcours.horaireAChoisir,
                    prenom: apprenant.prenom,
                    minimumLancement: null,
                  )
                : t.vitrine.carteReprise(etape: nomEtapeVitrine(etape)),
            style: textes.bodyMedium,
          ),
          Ecart.vMd,
          ActionPrincipale(
            key: boutonKey,
            libelle: etape == null ? t.vitrine.titre : t.vitrine.reprendre,
            affirmee: true,
            // Entrer dans le parcours depuis l'Accueil ; a l'interieur, plus
            // aucune navigation ne remplace la pile.
            onPress: () =>
                GoRouter.of(context).go(Routes.parcoursPour(apprenant.eleveId)),
          ),
        ],
      ),
    );
  }
}
