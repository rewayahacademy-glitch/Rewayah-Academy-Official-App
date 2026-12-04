/// Hors navigateur : la page ne part jamais ; rien a ecouter. Rend de quoi
/// oublier l'ecoute.
void Function() ecouterPageQuittee(void Function() rappel) => () {};
