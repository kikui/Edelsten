/// La liste commune des mots d'un ressenti, dans l'ordre où on la propose. Les
/// données les désignent par leur nom ici (`"words": ["calme"]`) : ne plus
/// renommer un mot déjà utilisé.
enum FeelingWord {
  calme('Calme'),
  energie('Énergie'),
  courage('Courage'),
  sommeil('Sommeil'),
  joie('Joie'),
  confiance('Confiance'),
  concentration('Concentration'),
  creativite('Créativité'),
  douceur('Douceur'),
  reconfort('Réconfort'),
  protection('Protection'),
  ancrage('Ancrage'),
  clarte('Clarté'),
  intuition('Intuition');

  const FeelingWord(this.label);

  final String label;
}
