/// La cle d'envoi des gestes de la direction : un geste renvoye avec la meme
/// cle ne se fait pas deux fois.
library;

import 'package:uuid/uuid.dart';

/// Une cle d'envoi neuve : un UUID v4 (le parametre serveur est de type `uuid`,
/// une autre forme y leve 22P02).
String nouvelleCleEnvoi() => const Uuid().v4();
