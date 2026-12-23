// Hors du web : l'appareil dit s'il s'installe par un magasin. `Platform`, et
// non `defaultTargetPlatform`, que les essais posent sur Android.
import 'dart:io' show Platform;

/// Vrai sur un telephone ou une tablette Android, un iPhone ou un iPad.
bool surAppareilDesMagasins() => Platform.isAndroid || Platform.isIOS;

/// Vrai sur un iPhone ou un iPad.
bool surIphone() => Platform.isIOS;
