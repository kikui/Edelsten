/// Vrai si l'appli est compilée pour la communauté en ligne. Connu dès la
/// compilation : celle d'exemple n'y est alors pas livrée.
const bool isOnlineBuild = String.fromEnvironment('FIREBASE_PROJECT_ID') != '';
