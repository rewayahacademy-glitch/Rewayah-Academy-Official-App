// CL-SANS-PROF (directeur, 01/12/2026) : l'eleve place dans une classe qui
// attend son enseignant a sa place. L'accueil le dit (« Classe confirmee,
// enseignant a venir ») au lieu de « Aucune classe », qui serait faux.
//
// Cinq etats : chargement (squelette de la forme de la carte), contenu (la
// carte), vide (l'eleve n'est dans aucune classe qui attend : la page garde
// ses blocs d'avant, ce bloc n'est pas rendu), erreur (« Reessayer »), hors
// ligne (ce qui manque, sans redire le bandeau, et la derniere lecture qui
// reste).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/classes_attente_foyer.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bento_tile.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/skeleton.dart';

/// La classe qui attend son enseignant de l'eleve [eleveId], lue dans
/// [attente] ; nulle quand il n'en a pas.
ClasseAttenteFoyer? classeAttenteDe(
  AsyncValue<List<ClasseAttenteFoyer>>? attente,
  String eleveId,
) => attente?.value
    ?.where((ClasseAttenteFoyer c) => c.eleveId == eleveId)
    .firstOrNull;

/// Vrai quand le bloc doit prendre la place des blocs « sans classe » :
/// une classe en attente, une lecture en cours, ou un echec.
bool blocAttenteARendre(
  AsyncValue<List<ClasseAttenteFoyer>>? attente,
  String eleveId,
) {
  if (attente == null) return false;
  if (classeAttenteDe(attente, eleveId) != null) return true;
  return attente.hasError || !attente.hasValue;
}

/// Le bloc de l'accueil pour un eleve place dans une classe sans enseignant.
class BlocClasseAttente extends ConsumerWidget {
  /// Cree le bloc.
  const BlocClasseAttente({
    required this.attente,
    required this.eleveId,
    required this.prenom,
    super.key,
  });

  /// La cle de la carte.
  static const Key cleCarte = ValueKey<String>('carte-classe-attente');

  /// La lecture groupee du foyer.
  final AsyncValue<List<ClasseAttenteFoyer>> attente;

  /// L'eleve choisi.
  final String eleveId;

  /// Son prenom.
  final String prenom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ClasseAttenteFoyer? classe = classeAttenteDe(attente, eleveId);
    final k = t.tuteur.accueil.classeAttente;
    if (classe != null) {
      return _CarteClasseAttente(classe: classe, prenom: prenom);
    }
    if (attente.hasError) {
      void relire() => ref.invalidate(classesAttenteFoyerProvider);
      // Hors ligne se dit une fois (EA-HL-DOUBLE-1) : le bandeau de la page
      // le dit deja ; le bloc dit seulement ce qui manque.
      if (ref.watch(horsLigneProvider).value ?? false) {
        return EtatSansDonnees(quoi: k.sansDonnees, onAction: relire);
      }
      return EtatSysteme(
        nature: NatureEtat.echecServeur,
        phrase: k.erreur,
        libelleAction: t.commun.reessayer,
        onAction: relire,
      );
    }
    return const Skeleton.texte(lignes: 3);
  }
}

class _CarteClasseAttente extends ConsumerWidget {
  const _CarteClasseAttente({required this.classe, required this.prenom});

  final ClasseAttenteFoyer classe;
  final String prenom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final k = t.tuteur.accueil.classeAttente;
    final Map<String, FuseauVu?> fuseaux = fuseauxDesCreneaux(ref, <String>[
      if (classe.fuseau.isNotEmpty) classe.fuseau,
    ]);
    return BentoTile(
      key: BlocClasseAttente.cleCarte,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(prenom, style: textes.bodySmall),
          Ecart.vXs,
          Text(k.titre, style: textes.titleMedium),
          Ecart.vSm,
          Text(
            k.phrase(prenom: prenom, classe: classe.libelle),
            style: textes.bodyMedium,
          ),
          if (classe.fuseau.isNotEmpty)
            for (final ({int jour, int heure, int minute}) c
                in classe.creneaux) ...<Widget>[
              Ecart.vMd,
              LigneCleValeur(
                cle: k.horaire,
                valeur: libelleCreneauLu(fuseaux, (
                  jour: c.jour,
                  heure: c.heure,
                  fuseau: classe.fuseau,
                ), minute: c.minute),
              ),
            ],
        ],
      ),
    );
  }
}
