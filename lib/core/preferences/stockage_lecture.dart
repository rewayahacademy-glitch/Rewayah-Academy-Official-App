import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preferences_locales.dart';

/// Fabrique le stockage des reglages du lecteur a la place de celui de
/// l'appareil (la suite de tests : `test/flutter_test_config.dart` pose une
/// memoire neuve par conteneur, la base locale ne repond jamais sous test).
@visibleForTesting
StockagePreferences Function()? fabriqueStockageMushaf;

/// Le stockage de la lecture sur l'appareil (les reglages et les signets du
/// Moushaf, les places lues) : celui des preferences d'affichage
/// ([stockagePreferencesProvider]).
final Provider<StockagePreferences> stockageMushafProvider =
    Provider<StockagePreferences>(
      (Ref ref) =>
          fabriqueStockageMushaf?.call() ??
          ref.watch(stockagePreferencesProvider),
    );
