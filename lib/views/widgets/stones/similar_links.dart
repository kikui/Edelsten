import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/views/widgets/common/title_content.dart';
import 'package:material_ui/material_ui.dart';

/// Une valeur de la fiche, et ce qui trouve les autres pierres qui l'ont.
typedef SimilarValue = ({String label, StoneFilters filters});

/// Les pays ou les couleurs d'une fiche : toucher l'un d'eux ouvre les pierres
/// qui l'ont aussi. Celui que cette pierre est seule à avoir reste un texte.
class SimilarLinks extends StatelessWidget {
  const SimilarLinks({
    super.key,
    required this.values,
    required this.others,
    required this.hint,
    required this.onOpen,
    required this.plain,
    this.mark = '',
  });

  final List<SimilarValue> values;

  /// Les autres pierres du catalogue.
  final List<Stone> others;

  /// Ce que fait un appui, pour un lecteur d'écran.
  final String hint;
  final void Function(StoneFilters filters) onOpen;

  /// À montrer si aucune valeur ne mène à une autre pierre.
  final Widget plain;

  /// Renvoi vers les sources, après la dernière valeur.
  final String mark;

  static const _style = TextStyle(color: Colors.white);

  @override
  Widget build(BuildContext context) {
    final shared = [
      for (final value in values) others.any(value.filters.matches),
    ];
    if (!shared.contains(true)) return plain;
    return Wrap(
      spacing: 14,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (index, value) in values.indexed)
          if (shared[index])
            SimilarLink(
              hint: hint,
              onTap: () => onOpen(value.filters),
              child: Text(
                value.label,
                style: _style.merge(SimilarLink.underlined),
              ),
            )
          else
            Text(value.label, style: _style),
        if (mark.isNotEmpty) Text.rich(sourceMark(mark)),
      ],
    );
  }
}

/// Une donnée de la fiche qui ouvre les pierres qui lui ressemblent, assez
/// grande pour un doigt.
class SimilarLink extends StatelessWidget {
  const SimilarLink({
    super.key,
    required this.hint,
    required this.onTap,
    required this.child,
  });

  final String hint;
  final VoidCallback onTap;
  final Widget child;

  static const underlined = TextStyle(
    decoration: TextDecoration.underline,
    decorationColor: Colors.white54,
  );

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      hint: hint,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            heightFactor: 1,
            child: child,
          ),
        ),
      ),
    ),
  );
}
