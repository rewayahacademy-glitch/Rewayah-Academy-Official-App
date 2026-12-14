import 'dart:async';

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
import '../../core/mouvement/apparition_douce.dart';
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
  EtapeVitrine.verifier || EtapeVitrine.envoyee => t.vitrine.etapes.verifier,
};

/// La carte « Choisir un creneau » de l'enfant choisi, a l'Accueil du tuteur.
class CarteChoisirClasse extends ConsumerWidget {
  /// Cree la carte de [apprenant], dont l'etape est « Horaire a choisir ».
  const CarteChoisirClasse({
    required this.apprenant,
    this.soi = false,
    super.key,
  });

  /// Vrai quand l'apprenant est la personne qui regarde (un adulte qui
  /// s'inscrit lui-meme) : la carte lui parle a la deuxieme personne, sans
  /// son prenom a la troisieme (INSCRIPTIONS-P2, R-04).
  final bool soi;

  /// L'apprenant.
  final ParcoursApprenant apprenant;

  /// La largeur maximale de la carte sur grand ecran.
  static const double largeurMax = 520;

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
      return const ApparitionPresence(child: null);
    }
    final TextTheme textes = Theme.of(context).textTheme;
    // R-04 : sur ordinateur, jamais une carte de telephone etiree sur toute
    // la largeur : largeur de lecture bornee, calee au debut.
    return ApparitionPresence(
      child: Align(
        alignment: AlignmentDirectional.topStart,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: largeurMax),
          child: _carte(context, textes, etape),
        ),
      ),
    );
  }

  Widget _carte(BuildContext context, TextTheme textes, EtapeVitrine? etape) {
    return BentoTile(
      key: const ValueKey<String>('carte-choisir-classe'),
      contourFort: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!soi) ...<Widget>[
            Text(apprenant.prenom, style: textes.bodySmall),
            Ecart.vXs,
          ],
          Text(t.vitrine.titre, style: textes.titleMedium),
          Ecart.vSm,
          Text(
            etape == null
                ? detailEtape(
                    EtapeParcours.horaireAChoisir,
                    prenom: apprenant.prenom,
                    minimumLancement: null,
                    soi: soi,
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
            // NAV-FAMILLE-ENSEIGNANT : empile ; le retour rend l'Accueil.
            // ADULTE-FICHE : l'adulte, pour lui-meme, reste dans son espace
            // d'eleve (`/eleve/adulte/parcours`, la meme page) : l'adresse du
            // tuteur est refusee au role `student`.
            onPress: () => unawaited(
              GoRouter.of(context).push<void>(
                soi
                    ? Routes.eleveAdulteParcours
                    : Routes.parcoursPour(apprenant.eleveId),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
