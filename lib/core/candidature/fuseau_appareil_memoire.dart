import '../telephone/telephone_android.dart';

String? _fuseau;

/// Demande une fois le fuseau au telephone, au demarrage de l'application
/// installee sur Android. Sans effet ailleurs.
Future<void> chargerFuseauAppareil() async {
  final String? lu = await TelephoneAndroid.fuseau();
  // `GMT` et les decalages (`GMT+03:00`) ne designent aucun lieu.
  _fuseau = lu != null && lu.contains('/') ? lu : null;
}

/// Le fuseau IANA de l'appareil, ou `null` quand la plateforme ne le donne pas.
/// L'ecran propose alors la liste des lieux, sans rien presumer.
String? fuseauIanaAppareil() => _fuseau;
