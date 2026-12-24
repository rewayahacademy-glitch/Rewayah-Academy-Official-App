// Le compte a payer, pour la seule personne qui fait le virement : chaque
// identifiant se copie d'un toucher. Le montant ne se copie pas : il se lit et
// se retape, sinon « 1 234,50 $ » se colle de travers chez un prestataire.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/capacites/port_versement_ordres.dart';
import '../../../../core/fraicheur/avis_ephemere.dart';
import '../../../../core/i18n/isolation_bidi.dart';
import '../../../../core/i18n/pays_iso.dart';
import '../../../../core/i18n/strings.g.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/bouton_icone.dart';
import '../../../../core/widgets/carte_groupee.dart';
import '../../../../core/widgets/ligne_cle_valeur.dart';
import '../../../salle_seance/information_controle.dart' show coupuresAdresse;
import 'phrases_versement.dart';

/// Les coordonnees du virement, a recopier chez le prestataire.
class BlocCompteAPayer extends ConsumerWidget {
  /// Cree le bloc.
  const BlocCompteAPayer({required this.compte, required this.voie, super.key});

  /// Le compte.
  final CompteAPayer compte;

  /// Le prestataire du versement.
  final VoieVersement? voie;

  /// La cle du bouton qui copie [champ].
  static Key cleCopier(String champ) => ValueKey<String>('copier-$champ');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = t.admin.finance.versements.virement;
    final c = t.comptable.beneficiaires.recevoir.wise.champ;
    final a = t.admin.finance.paieWise;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final CompteAPayer x = compte;
    final String prestataire = nomPrestataire(voie);
    Widget? ligne(
      String champ,
      String cle,
      String? valeur, {
      bool numero = false,
      bool copiable = true,
      String? affiche,
    }) {
      if (valeur == null || valeur.isEmpty) return null;
      return Row(
        children: <Widget>[
          Expanded(
            child: LigneCleValeur(
              cle: cle,
              valeur: affiche ?? donneeDansLeSens(context, valeur),
              chiffres: numero,
            ),
          ),
          Ecart.hSm,
          if (copiable)
            BoutonIcone(
              key: cleCopier(champ),
              icone: AppIcons.copier,
              libelle: v.copier(champ: cle),
              forme: FormeBoutonIcone.nue,
              onPress: () => unawaited(_copier(ref, valeur)),
            )
          else
            const SizedBox(width: AppTouchTarget.standard),
        ],
      );
    }

    final List<Widget> lignes = <Widget?>[
      ligne('titulaire', a.titulaire, x.titulaire),
      ligne('numero', a.numero, x.numeroCompte, numero: true),
      ligne('iban', c.iban, x.iban, numero: true),
      ligne('swift', c.swift, x.swift, numero: true),
      ligne(
        'reference',
        v.compteChez(prestataire: prestataire),
        x.referenceCompte,
        numero: true,
      ),
      // Le pays s'ecrit en toutes lettres, dans la langue de l'ecran : le
      // copier ne servirait pas chez le prestataire.
      ligne(
        'pays',
        a.pays,
        x.pays,
        copiable: false,
        affiche: switch (x.pays) {
          null => null,
          final String pays => nomDuPays(pays),
        },
      ),
      ligne('region', c.adresseEtat, x.region),
      ligne('ville', c.adresseVille, x.ville),
      ligne('adresse', c.adresseLigne, x.adresse),
      ligne('codePostal', c.codePostal, x.codePostal, numero: true),
      ligne(
        'courriel',
        t.admin.comptes.colonneCourriel,
        x.courriel,
        affiche: switch (x.courriel) {
          null => null,
          final String courriel => coupuresAdresse(courriel),
        },
      ),
      ligne('libelle', v.libelle, x.libelle),
    ].nonNulls.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(v.compte, style: textes.titleMedium),
        ),
        Ecart.vXs,
        Text(
          v.comptePhrase(prestataire: prestataire),
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        CarteGroupee(sections: lignes),
      ],
    );
  }

  Future<void> _copier(WidgetRef ref, String valeur) async {
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    try {
      await Clipboard.setData(ClipboardData(text: valeur));
      avis.reussite(t.compte.matriculeCopie);
    } on Object {
      avis.echec(t.admin.finance.versements.virement.copieEchec);
    }
  }
}
