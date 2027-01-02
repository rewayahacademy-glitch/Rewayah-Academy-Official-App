// L'explication d'un paiement, mise en mots.
//
// **Aucun chiffre n'est calcule ici** (FI6) : chaque montant, chaque mois,
// chaque taux, chaque nombre de seances arrive du serveur
// (`recharge_beneficiaires`) et se met en mots. Ce fichier ne fait que choisir
// la phrase qui dit un code (`premier_inscrit`, `plafond_atteint`...) et
// assembler une liste de mois (« decembre et janvier »).
//
// Un code que ce fichier ne connait pas est ignore : une ligne en trop vaut
// mieux qu'un paiement qu'on ne peut plus ouvrir ; le test de ce fichier liste
// tous les codes que le serveur rend aujourd'hui.

import 'package:flutter/foundation.dart';

import '../capacites/port_recharge_foyer.dart';
import '../i18n/isolat_bidi.dart';
import '../i18n/jour_du_mois.dart';
import '../i18n/strings.g.dart';
import 'format_montant.dart';
import 'montant.dart';

/// Une ligne de l'explication : ce qu'elle dit, sa valeur (un montant mis en
/// mots) et son registre.
@immutable
class LigneExplication {
  /// Cree la ligne.
  const LigneExplication({
    required this.cle,
    this.valeur,
    this.detail,
    this.note = false,
    this.fort = false,
  });

  /// Ce que la ligne designe (« Prix de 2 mois »).
  final String cle;

  /// Le montant, deja formate, ou `null` pour une phrase seule.
  final String? valeur;

  /// Une precision sous la cle, ou `null`.
  final String? detail;

  /// Vrai pour une phrase attenuee (une remise non accordee).
  final bool note;

  /// Vrai pour la ligne qui conclut (le total).
  final bool fort;
}

/// Le nom d'un mois, en toutes lettres, dans la langue de l'ecran.
String nomDuMois(DateTime d, {bool avecAnnee = false}) =>
    avecAnnee ? moisAvecAnnee(d) : t.commun.dates.mois[d.month - 1];

/// Une liste de mois : « novembre », « novembre et decembre »,
/// « novembre, decembre et janvier ».
String listeDeMois(List<DateTime> mois) {
  final List<String> noms = <String>[
    for (final DateTime m in mois) nomDuMois(m),
  ];
  return switch (noms.length) {
    0 => '',
    1 => noms.first,
    _ => t.adulte.recharge.explication.mois.et(
      liste: noms
          .sublist(0, noms.length - 1)
          .join(t.adulte.recharge.explication.mois.separateur),
      dernier: noms.last,
    ),
  };
}

/// Les mois qu'une offre couvre : un mois, deux mois, ou « de decembre a
/// mars » (l'annee s'ajoute quand la periode en change).
String moisCouvertsEnLettres(MoisCouverts m) {
  if (m.nbMois <= 1) return nomDuMois(m.debut);
  if (m.nbMois == 2) return listeDeMois(<DateTime>[m.debut, m.fin]);
  final bool annee = m.debut.year != m.fin.year;
  return t.adulte.recharge.explication.mois.plage(
    debut: nomDuMois(m.debut, avecAnnee: annee),
    fin: nomDuMois(m.fin, avecAnnee: annee),
  );
}

/// Un taux en pour mille mis en mots : 80 donne « 8 % », 125 « 12,5 % ».
String pourcentage(int pourMille) {
  final int entier = pourMille ~/ 10;
  final int dixieme = pourMille % 10;
  return dixieme == 0 ? '$entier %' : '$entier,$dixieme %';
}

String _m(Montant m) => sansAncre(formaterMontant(m));

/// Les mois que paie [o] pour [b], en lettres (« decembre et janvier ») ; `null`
/// quand le serveur ne les connait pas encore.
String? moisPayes(BeneficiaireRecharge b, OptionPaiement? o) {
  if (o == null) return null;
  final MoisCouverts? c = o.moisCouverts;
  // Des mois d'avance sans date : rien n'est affirme a moitie.
  if (o.nbMois > 0 && c == null) return null;
  final String dus = o.dette.estNul ? '' : _moisDus(b);
  if (c == null) return dus.isEmpty ? null : dus;
  if (dus.isEmpty) return moisCouvertsEnLettres(c);
  return listeDeMois(<DateTime>[
    for (final MoisDu m in b.dette?.mois ?? const <MoisDu>[]) m.mois,
    for (int i = 0; i < c.nbMois; i++)
      DateTime(c.debut.year, c.debut.month + i),
  ]);
}

String _moisDus(BeneficiaireRecharge b) => listeDeMois(<DateTime>[
  for (final MoisDu m in b.dette?.mois ?? const <MoisDu>[]) m.mois,
]);

/// La phrase qui dit ce que la famille paie pour ce profil avec cette offre :
/// « Vous payez d'abord 25,30 $ (novembre), puis 2 mois d'avance (decembre et
/// janvier) : 135,30 $ en tout. »
String phraseSynthese(BeneficiaireRecharge b, OptionPaiement o) {
  final e = t.adulte.recharge.explication.synthese;
  final MoisCouverts? couverts = o.moisCouverts;
  if (o.nbMois == 0) {
    return e.detteSeule(montant: _m(o.montant), mois: _moisDus(b));
  }
  if (couverts == null) {
    // Avant le premier mois reel : le mois couvert n'est pas encore connu.
    final String mois = e.moisSansDate(montant: _m(o.avance));
    return o.dette.estNul
        ? mois
        : '${e.detteSeule(montant: _m(o.dette), mois: _moisDus(b))} $mois';
  }
  if (o.dette.estNul) {
    return e.avanceSeule(
      n: o.nbMois,
      moisCouverts: moisCouvertsEnLettres(couverts),
      montant: _m(o.montant),
    );
  }
  return e.detteEtAvance(
    n: o.nbMois,
    dette: _m(o.dette),
    moisDus: _moisDus(b),
    moisCouverts: moisCouvertsEnLettres(couverts),
    montant: _m(o.montant),
  );
}

/// Ce que la famille lit d'un paiement a verifier : les deux sommes quand le
/// serveur les connait, et de ne pas payer une seconde fois.
String phraseAVerifier(PaiementAVerifier p) => switch (p.recu) {
  final Montant recu => t.adulte.recharge.aVerifier.somme(
    recu: _m(recu),
    demande: _m(p.demande),
  ),
  null => t.adulte.recharge.resultat.aVerifierPhrase,
};

/// La phrase d'un profil auquel rien n'est proposable, ou `null` ; une limite
/// que le serveur explique ([phraseLimite]) la remplace.
String? phraseEtat(BeneficiaireRecharge b) {
  if (b.options.isNotEmpty || b.aVerifier != null) return null;
  final e = t.adulte.recharge.explication.synthese;
  return switch (b.etat) {
    EtatRecharge.aucunCreneau => e.aucunCreneau,
    _ when b.montantsProposes.isEmpty && b.limite == null => e.rienAPayer,
    _ => null,
  };
}

/// La phrase « un seul mois avant le debut des cours », ou `null`.
String? phraseAvantPremierMois(BeneficiaireRecharge b) =>
    b.etat == EtatRecharge.avantPremierMois && b.options.isNotEmpty
    ? t.adulte.recharge.explication.synthese.avantPremierMois
    : null;

/// La phrase qui dit pourquoi les mois d'avance s'arretent (bourse qui se
/// termine) ou n'existent pas (acces offert), ou `null`.
String? phraseLimite(BeneficiaireRecharge b) {
  final LimiteRecharge? l = b.limite;
  if (l == null) return null;
  final String mois = nomDuMois(l.jusquA);
  final e = t.adulte.recharge.explication.synthese;
  return switch (l.nature) {
    NatureLimiteRecharge.bourseFin => e.limiteBourse(mois: mois),
    NatureLimiteRecharge.accesOffert => e.limiteAccesOffert(mois: mois),
  };
}

/// Le detail, ligne par ligne : ce qui est du d'abord, puis les mois d'avance
/// avec leurs remises, puis ce qui n'a pas ete accorde et pourquoi.
List<LigneExplication> detailOption(BeneficiaireRecharge b, OptionPaiement o) {
  final e = t.adulte.recharge.explication;
  final List<LigneExplication> lignes = <LigneExplication>[];

  final DetteRecharge? dette = b.dette;
  if (dette != null && dette.mois.isNotEmpty) {
    lignes.add(LigneExplication(cle: e.dette.titre));
    for (final MoisDu m in dette.mois) {
      lignes.add(
        LigneExplication(
          cle: m.apercu
              ? e.dette.moisApercu(mois: nomDuMois(m.mois))
              : nomDuMois(m.mois),
          valeur: _m(m.montant),
        ),
      );
      // Le calcul du mois : prix, remise de famille, prorata (D3).
      for (final LigneDue l in m.lignes) {
        final String? cle = cleLigneDue(l);
        if (cle == null) continue;
        lignes.add(
          LigneExplication(
            cle: cle,
            valeur: _m(l.montant),
            detail: l.nature == 'prorata' ? _detailFacture(m) : null,
            note: true,
          ),
        );
      }
    }
    if (!dette.solde.estNul) {
      lignes.add(
        LigneExplication(
          cle: e.dette.solde,
          valeur: sansAncre(formaterMontant(dette.solde, signe: true)),
          note: true,
        ),
      );
    }
  }

  if (o.nbMois > 0) {
    // Un titre pour les mois d'avance, apres ce qui est du (directeur,
    // 27/11/2026 : « je ne comprends pas comment les remises sont calculees »).
    final MoisCouverts? couverts = o.moisCouverts;
    if (couverts != null && dette != null && dette.mois.isNotEmpty) {
      lignes.add(
        LigneExplication(
          cle: e.avance.titre(
            n: o.nbMois,
            moisCouverts: moisCouvertsEnLettres(couverts),
          ),
        ),
      );
    }
    // Le prix plein des mois d'avance : chaque remise se dit « 8 % de 660 $ ».
    final Montant? prixPlein = <Montant?>[
      for (final LigneOption l in o.lignes)
        if (l.code == 'prix') l.montant,
    ].firstOrNull;
    for (final LigneOption l in o.lignes) {
      final String? cle = _cleLigne(l, o);
      if (cle == null) continue;
      lignes.add(
        LigneExplication(
          cle: cle,
          valeur: l.montant == null ? null : _m(l.montant!),
          detail: _detailLigne(l, prixPlein),
        ),
      );
    }
  }

  lignes.add(
    LigneExplication(cle: e.ligne.total, valeur: _m(o.montant), fort: true),
  );

  for (final RemiseNonAppliquee n in o.nonAppliquees) {
    final String? phrase = _phraseNonAppliquee(n);
    if (phrase != null) lignes.add(LigneExplication(cle: phrase, note: true));
  }
  return lignes;
}

/// Le prorata d'un mois du (« Debut le 14 novembre : 6 seances sur 12 »).
String? _detailFacture(MoisDu m) {
  final ProrataExplique? p = m.prorata;
  if (p == null) return null;
  return t.adulte.recharge.explication.dette.prorata(
    restantes: p.seancesRestantes,
    total: p.seancesDuMois,
    date: '${p.entreeLe.day} ${nomDuMois(p.entreeLe)}',
  );
}

/// La precision sous une ligne d'avance : sur quoi la remise se calcule.
String? _detailLigne(LigneOption l, Montant? prixPlein) {
  final e = t.adulte.recharge.explication.avance;
  final String? prix = prixPlein == null ? null : _m(prixPlein);
  return switch (l.code) {
    'remise_famille' || 'remise_prepaiement' when prix != null => e.tauxDuPrix(
      taux: pourcentage(l.pourMille ?? 0),
      prix: prix,
    ),
    'arrondi' => e.arrondi,
    _ => null,
  };
}

/// Le rang d'un inscrit dans sa famille, en toutes lettres : « deuxième inscrit
/// », « troisième inscrit »... (« second member », « المسجَّل الثاني »). `null`
/// quand la source ne rend pas de rang : la ligne dit alors « Remise de famille
/// », jamais un rang suppose.
///
/// « 2ᵉ inscrit » s'affichait « 2≡ inscrit », la lettre en exposant n'etant pas
/// dans les polices du depot. Les rangs se disent en mots, comme sur le site
/// public (« Deuxième inscrit du foyer ») ; au-dela du dixieme, « inscrit
/// numéro 11 ».
String? inscritDeRang(int? rang) {
  if (rang == null || rang < 1) return null;
  final r = t.adulte.recharge.explication.inscrit;
  return switch (rang) {
    1 => r.n1,
    2 => r.n2,
    3 => r.n3,
    4 => r.n4,
    5 => r.n5,
    6 => r.n6,
    7 => r.n7,
    8 => r.n8,
    9 => r.n9,
    10 => r.n10,
    _ => r.autre(rang: rang),
  };
}

String? _cleLigne(LigneOption l, OptionPaiement o) {
  final ligne = t.adulte.recharge.explication.ligne;
  return switch (l.code) {
    'prix' => ligne.prix(n: l.nbMois ?? o.nbMois),
    'remise_famille' => switch (inscritDeRang(l.rang)) {
      final String inscrit => ligne.remiseFamille(
        inscrit: inscrit,
        taux: pourcentage(l.pourMille ?? 0),
      ),
      null => ligne.remiseFamilleSansRang(taux: pourcentage(l.pourMille ?? 0)),
    },
    'remise_prepaiement' => ligne.remisePrepaiement(
      taux: pourcentage(l.pourMille ?? 0),
    ),
    'plafond' => ligne.plafond(taux: pourcentage(l.pourMille ?? 0)),
    'arrondi' => ligne.arrondi,
    'bourse' => ligne.bourse,
    'prix_special' => ligne.prixSpecial,
    'acces_offert' => ligne.accesOffert,
    // L'argent deja verse, deduit du mois : la derniere ligne avant le total.
    'solde' => ligne.solde,
    _ => null,
  };
}

String? _phraseNonAppliquee(RemiseNonAppliquee n) {
  final non = t.adulte.recharge.explication.nonAppliquee;
  return switch ((n.type, n.code)) {
    ('remise_famille', 'premier_inscrit') => non.premierInscrit,
    ('remise_famille', 'prix_special_non_cumulable') => non.familleSpecial,
    ('remise_famille', 'acces_offert_non_cumulable') => non.familleOffert,
    ('remise_famille', 'bourse_non_cumulable') => non.familleBourse,
    ('remise_prepaiement', 'moins_de_trois_mois') =>
      non.prepaiementMoinsDeTrois,
    ('remise_prepaiement', 'prix_special_non_cumulable') =>
      non.prepaiementSpecial,
    ('remise_prepaiement', 'acces_offert_non_cumulable') =>
      non.prepaiementOffert,
    ('remise_prepaiement', 'bourse_non_cumulable') => non.prepaiementBourse,
    ('remise', 'plafond_atteint') => non.plafondAtteint(
      taux: pourcentage(n.pourMille ?? 0),
      montant: n.montant == null ? '' : _m(n.montant!),
    ),
    _ => null,
  };
}

/// Les lignes d'une facture due, mises en mots (le detail d'un mois).
String? cleLigneDue(LigneDue l) {
  final d = t.adulte.recharge.explication.dette;
  return switch (l.nature) {
    'tarif' => d.factureTarif,
    'remise_rang' => switch (inscritDeRang(l.rang)) {
      final String inscrit => d.factureRemiseRang(inscrit: inscrit),
      null => d.factureRemiseFamille,
    },
    'prorata' => d.factureProrata,
    'remise_prepaiement' => d.facturePrepaiement,
    'bourse' => switch (l.remise) {
      'acces_offert' => t.adulte.recharge.explication.ligne.accesOffert,
      'prix_special' => t.adulte.recharge.explication.ligne.prixSpecial,
      _ => t.adulte.recharge.explication.ligne.bourse,
    },
    _ => null,
  };
}

/// Le libelle d'une offre au pas du « moins / plus » : le montant que le
/// serveur rend, dit en mots (la dette seule, la dette et N mois d'avance, N
/// mois d'avance). Aucun chiffre n'est calcule ici.
String libelleOption(OptionPaiement o) {
  final String montant = sansAncre(formaterMontant(o.montant));
  if (o.formule == 'mois' && o.moisCouverts == null) {
    return t.adulte.recharge.explication.libelleUnMois(montant: montant);
  }
  if (o.nbMois == 0) {
    return t.adulte.recharge.explication.libelleDette(montant: montant);
  }
  if (!o.dette.estNul) {
    return t.adulte.recharge.explication.libelleDetteEtMois(
      n: o.nbMois,
      montant: montant,
    );
  }
  return t.adulte.recharge.explication.libelleMois(
    n: o.nbMois,
    montant: montant,
  );
}

/// La ligne d'un profil qui n'a qu'un choix (H22, directeur, 18/12/2026 :
/// « par defaut, il ne peut payer qu'un seul mois ») : le montant et ce qu'il
/// couvre, en une phrase, sans « moins » ni « plus ». « 75,90 $ : ce qui est
/// du (novembre et decembre) », « 55 $ pour un mois (janvier) », « 55 $ pour
/// un mois » avant le premier mois reel (le mois n'est pas encore connu).
/// Aucun chiffre n'est calcule ici.
String libelleChoixUnique(BeneficiaireRecharge b, OptionPaiement o) {
  final e = t.adulte.recharge.explication;
  final String montant = sansAncre(formaterMontant(o.montant));
  final MoisCouverts? couverts = o.moisCouverts;
  if (o.nbMois == 0) {
    final String mois = _moisDus(b);
    return mois.isEmpty
        ? e.libelleDette(montant: montant)
        : e.libelleDetteDe(montant: montant, mois: mois);
  }
  if (o.dette.estNul && o.nbMois == 1 && couverts != null) {
    return e.libelleUnMoisDe(
      montant: montant,
      mois: moisCouvertsEnLettres(couverts),
    );
  }
  return libelleOption(o);
}

/// Le libelle du montant [m] de [b], redige **au moment de l'affichage**, dans
/// la langue de l'ecran.
String? libelleMontant(BeneficiaireRecharge b, Montant m) {
  for (final OptionPaiement o in b.options) {
    if (o.montant == m) return libelleOption(o);
  }
  return b.montantsRediges[m];
}
