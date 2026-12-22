// Le detail des seances d'un mois, a garder : une ligne par seance, telle que la
// page des revenus la montre. Une estimation, dite dans la bande du titre ; tout
// montant vient du serveur, rien n'est recalcule.
library;

import '../../core/capacites/port_revenus_enseignant.dart';
import '../../core/documents/carte_membre.dart' show EspaceCarte;
import '../../core/documents/liste_imprimee.dart';
import '../../core/documents/sortie_papier.dart';
import '../../core/finance/format_montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../carte_membre/textes_carte.dart' show dateCarte, moisCarte;
import '../fiche_partage/bandeau_papier.dart';
import '../listes_imprimees/dessin_liste.dart';

/// Le papier du mois de [revenus] pour [nom], cree le [jour].
PapierASortir papierDuMois(
  RevenusEnseignant revenus, {
  required String nom,
  required DateTime jour,
}) {
  final p = t.enseignant.revenus.papier;
  final String titre = p.titre(mois: moisCarte(t, revenus.debut));
  final DessinListe dessin = DessinListe(
    titre: titre,
    precision: p.precision(
      nom: nom,
      montant: formaterMontant(revenus.totalEstime),
    ),
    enteteNom: p.colDate,
    donnees: <DonneeListe>[
      DonneeListe(cle: 'classe', titre: p.colClasse, poids: 3),
      // Une duree que le serveur ne rend pas n'a pas de colonne.
      if (revenus.seances.any((RevenusSeance s) => s.minutesPayees != null))
        DonneeListe(cle: 'duree', titre: p.colDuree),
      DonneeListe(cle: 'presents', titre: p.colPresents, latine: true),
      DonneeListe(cle: 'montant', titre: p.colMontant, latine: true),
    ],
    lignes: <LigneListe>[
      for (final RevenusSeance s in revenus.seances.reversed)
        LigneListe(
          id: s.seanceId,
          nom: dateCarte(t, chezMoi(s.debut)),
          valeurs: <String, String>{
            'classe': s.classe,
            if (s.minutesPayees case final int m)
              'duree': LibellesGroupe.insecable(
                t.enseignant.revenus.minutes(minutes: m),
              ),
            'presents':
                '${s.eleves.where((RevenusEleveSeance e) => e.present).length}'
                '/${s.eleves.length}',
            if (s.montant case final m?) 'montant': formaterMontant(m),
          },
        ),
    ],
    date: dateCarte(t, jour),
    arabe: LocaleSettings.currentLocale == AppLocale.ar,
    espace: EspaceCarte.enseignant,
    gravure: BandeauPapier.jourGrave(jour),
  );
  return PapierASortir(
    pages: dessin.pages,
    page: dessin.page,
    format: dessin.format,
    titre: '$titre, $nom',
    langue: LocaleSettings.currentLocale.languageCode,
    creeLe: jour,
  );
}
