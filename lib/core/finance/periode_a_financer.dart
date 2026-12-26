// La periode a financer d'un profil, et ce qui reste a payer : partages par le
// Foyer et la fiche Finances, pour que les deux ecrans disent la meme chose du
// meme enfant.

import '../i18n/strings.g.dart';
import 'finances_profil.dart';

/// Le mois que le debit attendu doit financer, en toutes lettres, `null` sans
/// debit.
String? moisAFinancer(FinancesProfil f) => switch (f.prochainDebit) {
  final ProchainDebit d => t.commun.dates.mois[d.date.month - 1],
  null => null,
};

/// Vrai quand le debit attendu est celui d'une periode **non financee** : il ne
/// se dit pas « prochain débit », sa date pouvant etre deja passee.
bool periodeNonFinancee(FinancesProfil f) =>
    f.periode == null &&
    f.prochainDebit != null &&
    switch (f.etat) {
      EtatFinancier.aRegulariser ||
      EtatFinancier.manque ||
      EtatFinancier.expire => true,
      _ => false,
    };

/// Vrai quand le mois en cours est regle, paye ou offert : la mensualite rendue
/// est alors celle d'une facture deja fermee, plus une somme a payer.
bool moisRegle(FinancesProfil f) =>
    f.etat == EtatFinancier.finance && f.periode != null;

/// Le mois suivant, en toutes lettres, quand il reste a payer ; `null` sans
/// debit attendu, pour un debit de 0 $ (acces offert) ou quand le solde le
/// couvre deja.
String? moisSuivantAPayer(FinancesProfil f) => switch (f.prochainDebit) {
  final ProchainDebit d
      when d.montant.mineur > 0 &&
          (d.montant.devise != f.solde.devise ||
              d.montant.mineur > f.solde.mineur) =>
    moisAFinancer(f),
  _ => null,
};

/// Ce que ses finances disent qu'il reste a payer : une somme due ou le mois
/// suivant (vrai), rien (faux). `null` : sans facture (premier mois, essai,
/// acces offert), elles ne le disent pas. Pendant une confirmation, payer encore
/// serait payer deux fois.
bool? resteAPayer(FinancesProfil f) {
  if (f.etat == EtatFinancier.enConfirmation) return false;
  if (f.manque != null) return true;
  // En pause, ce mois ne se paie pas : seul le mois payable suivant compte.
  return moisRegle(f) || f.etat == EtatFinancier.pause
      ? moisSuivantAPayer(f) != null
      : null;
}
