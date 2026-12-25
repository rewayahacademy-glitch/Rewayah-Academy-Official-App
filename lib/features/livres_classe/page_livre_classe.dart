import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/lignes_page.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/etat_de_page.dart';
import '../../core/widgets/skeleton.dart';
import '../tc_mushaf/police_mushaf.dart';
import 'libelles_livre_classe.dart';
import 'page_peinte.dart';
import 'regard_page.dart';

/// Une page d'un livre de classe : la meme dans la Bibliotheque et dans la
/// salle, pour l'enseignant et pour l'eleve.
///
/// Trois etats : elle arrive, elle est la, elle n'est pas arrivee (avec
/// « Reessayer »). **Le texte et la police vont ensemble** : sans la police du
/// Mushaf, la page ne s'affiche pas, jamais dans une autre ecriture.
class PageLivreClasse extends ConsumerWidget {
  /// Cree la page [numero] de [livre], telle que [reglage] la montre.
  const PageLivreClasse({
    required this.livre,
    required this.reglage,
    required this.numero,
    super.key,
    this.voisine,
    this.regard,
    this.onRegard,
  });

  /// Le livre.
  final LivreClasse livre;

  /// La taille, et pour un livre dessine les dessins et la lecture.
  final ReglageLivre reglage;

  /// Le numero de la page dans le livre, celui qui est ecrit en bas.
  final int numero;

  /// La page d'a cote, quand deux sont sous les yeux.
  final int? voisine;

  /// Comment la personne regarde la page, dans son lecteur ; `null` en salle : on
  /// la regarde ensemble, elle ne repond pas au doigt.
  final RegardPage? regard;

  /// Change ce regard ; `null` pour une page qui attend son tour.
  final ChangerLeRegard? onRegard;

  /// La cle de l'attente (tests, captures).
  static const Key chargementKey = ValueKey<String>('page-livre-chargement');

  /// La cle de l'echec (tests, captures).
  static const Key erreurKey = ValueKey<String>('page-livre-erreur');

  /// La cle de la page peinte (tests, captures).
  static const Key contenuKey = ValueKey<String>('page-livre-contenu');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VoletLivre volet = reglage.plan(livre).voletDe(numero);
    final String fichier = volet.fichier;
    final AsyncValue<LivreLu> lecture = ref.watch(livreLuProvider(fichier));
    final AsyncValue<bool> police = ref.watch(policeMushafDisponibleProvider);
    final LivreLu? lu = lecture.value;
    final bool enLecture =
        (lu == null && lecture.isLoading) || policeEnLecture(police);
    if (enLecture) {
      return DecoratedBox(
        key: chargementKey,
        decoration: AppPalette.of(context).surfaceRaised.decoration(),
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Skeleton.texte(lignes: 6),
        ),
      );
    }
    if (lu == null || police.value != true) {
      return PagePasArrivee(fichier: fichier, numero: numero);
    }
    final String version = reglage.version(livre);
    final PageLue page = lu.page(version, numero - volet.etat.premier + 1);
    return Semantics(
      key: contenuKey,
      container: true,
      label: lieuDeLaPage(ref, volet.partie, lu, version, page),
      child: PagePeinte(
        livre: lu,
        page: page,
        vue: switch (regard) {
          final RegardPage regard => (
            aLire: PageALire.de(livre, lu, version, page),
            numero: numero,
            voisine: voisine,
            regard: regard,
            changer: onRegard,
          ),
          null => null,
        },
      ),
    );
  }
}

/// Une page qui n'est pas arrivee : la phrase, et « Reessayer ».
class PagePasArrivee extends ConsumerWidget {
  /// Cree l'etat pour une page de [fichier].
  const PagePasArrivee({
    required this.fichier,
    super.key,
    this.numero,
    this.onReessayer,
  });

  /// Le fichier a redemander.
  final String fichier;

  /// Le numero de la page ; `null` tant qu'on ne sait pas laquelle.
  final int? numero;

  /// Ce que « Reessayer » fait de plus.
  final VoidCallback? onReessayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) => EtatDePage(
    key: PageLivreClasse.erreurKey,
    icone: AppIcons.attente,
    titre: t.livresClasse.illisible,
    detail: t.livresClasse.illisibleDetail,
    action: ActionPrincipale(
      key: const ValueKey<String>('page-livre-reessayer'),
      libelle: t.commun.reessayer,
      libelleSemantique: switch (numero) {
        final int n => t.salle.support.reessayerPage(page: n),
        null => null,
      },
      onPress: () {
        ref
          ..invalidate(policeMushafDisponibleProvider)
          ..invalidate(livreLuProvider(fichier));
        onReessayer?.call();
      },
      pleineLargeur: false,
      niveau: NiveauAction.secondaire,
    ),
  );
}
