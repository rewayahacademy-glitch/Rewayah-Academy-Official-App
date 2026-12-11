// Le son recu est-il reellement muet dans le navigateur ? (SALLE-1B, T01)
//
// `Room.canPlaybackAudio` de LiveKit lit l'etat d'un `AudioContext` que
// Safari (iPad) laisse « suspendu » alors que les elements `<audio>` jouent :
// la valeur reste fausse pendant une heure de cours qui s'entend tres bien.
// La seule mesure honnete est celle des elements `<audio>` de LiveKit
// eux-memes : un element en pause avec un flux attache est un son muet.
export 'son_recu_navigateur_memoire.dart'
    if (dart.library.js_interop) 'son_recu_navigateur_web.dart';
