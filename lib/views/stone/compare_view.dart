import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/stone_comparison.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/feelings_model.dart';
import 'package:edelsten/views/note/stone_picker_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Demande à quelle pierre comparer ; null si on renonce.
Future<Stone?> pickStoneToCompare(BuildContext context, List<Stone> stones) =>
    Navigator.push(
      context,
      MaterialPageRoute<Stone>(
        fullscreenDialog: true,
        builder: (_) =>
            StonePickerView(stones: stones, title: 'Comparer avec…'),
      ),
    );

/// Deux pierres côte à côte. Rien n'est lu ici : le catalogue est en mémoire, et
/// les tendances sont celles que la fiche a lues pour toutes les pierres.
class CompareView extends StatefulWidget {
  const CompareView({
    super.key,
    required this.stone,
    required this.other,
    required this.choices,
    required this.feelings,
    required this.onOpenStone,
  });

  /// La pierre de la fiche d'où l'on vient.
  final Stone stone;

  /// Celle à laquelle on la compare d'abord.
  final Stone other;

  /// Les pierres qu'on peut mettre à sa place.
  final List<Stone> choices;

  /// Le modèle de la fiche, resté dessous.
  final FeelingsModel feelings;

  /// Ouvre la fiche d'une pierre, depuis celle d'où l'on vient.
  final void Function(String stoneId) onOpenStone;

  @override
  State<CompareView> createState() => _CompareViewState();
}

class _CompareViewState extends State<CompareView> {
  static const int _shown = 3;

  late Stone _other = widget.other;

  Stone get _stone => widget.stone;

  Future<void> _change() async {
    final picked = await pickStoneToCompare(context, widget.choices);
    if (picked != null && mounted) setState(() => _other = picked);
  }

  void _open(Stone stone) {
    Navigator.pop(context);
    // La première a sa fiche juste dessous.
    if (stone.id != _stone.id) widget.onOpenStone(stone.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: Column(
          children: [
            const PageHeader(),
            Expanded(
              child: NarrowPage(
                maxWidth: readableWidth,
                child: ListenableBuilder(
                  listenable: widget.feelings,
                  builder: (context, _) => ListView(
                    padding: readablePadding(
                      context,
                      const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    ),
                    children: _content(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) => [
    const Heading(
      'Comparer deux pierres',
      style: Heading.page,
      textAlign: TextAlign.center,
    ),
    const SizedBox(height: 16),
    _Pair(
      stones: (_stone, _other),
      labelled: false,
      cell: (stone) => _StoneHead(stone: stone, onTap: () => _open(stone)),
    ),
    const SizedBox(height: 4),
    Center(
      child: TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        icon: const Icon(Icons.swap_horiz),
        label: const Text('Changer la seconde pierre'),
        onPressed: _change,
      ),
    ),
    ..._community(),
    ..._facts(),
    const SizedBox(height: 8),
    const Text(
      'Les sources de chaque donnée sont sur la fiche de la pierre.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Palette.soft, fontSize: 12),
    ),
  ];

  /// Ce que la communauté ressent avec chacune.
  List<Widget> _community() {
    final model = widget.feelings;
    if (model.state == ViewState.busy) return const [Loading()];
    final trends = model.allTrends;
    if (trends == null) {
      return [
        RetryMessage(
          'Tendances indisponibles.',
          online: !model.isSample,
          onRetry: () => model.load(_stone.id),
        ),
      ];
    }
    final first = trends[_stone.id];
    final second = trends[_other.id];
    final words = inCommon(
      (first?.shared ?? const <WordTrend>[]).map((trend) => trend.word),
      (second?.shared ?? const <WordTrend>[]).map((trend) => trend.word),
    );
    final chakras = inCommon(
      (first?.sharedChakras ?? const <ChakraTrend>[]).map((t) => t.chakra),
      (second?.sharedChakras ?? const <ChakraTrend>[]).map((t) => t.chakra),
    );
    return [
      _Section(
        title: 'Ressentis les plus partagés',
        stones: (_stone, _other),
        cell: (stone) => _words(trends[stone.id]),
        common: _list(words.map((word) => word.label)),
      ),
      _Section(
        title: 'Chakras les plus cités',
        stones: (_stone, _other),
        cell: (stone) => _chakras(trends[stone.id]),
        common: _list(chakras.map((chakra) => chakra.label)),
      ),
      CommunityNotice(isSample: model.isSample),
      const SizedBox(height: 20),
    ];
  }

  Widget _words(StoneTrends? trends) {
    final shared = trends?.shared.take(_shown).toList() ?? const [];
    if (trends == null || shared.isEmpty) {
      return const _Value('Rien de partagé pour l’instant.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final trend in shared)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TrendBar(trend: trend, total: trends.people, twoLines: true),
          ),
      ],
    );
  }

  Widget _chakras(StoneTrends? trends) {
    final shared = trends?.sharedChakras.take(_shown).toList() ?? const [];
    if (shared.isEmpty) return const _Value('Aucun pour l’instant.');
    return _Value(
      [
        for (final (:chakra, :people) in shared)
          '${chakra.label} ($people personnes)',
      ].join('\n'),
    );
  }

  /// Les données livrées des fiches.
  List<Widget> _facts() {
    final harder = harderOf(_stone, _other);
    Widget fact(StoneField field, String? common) => _Section(
      title: field.label,
      stones: (_stone, _other),
      cell: (stone) =>
          _Value(field.of(stone).isEmpty ? 'Non renseigné' : field.of(stone)),
      common: common,
    );
    return [
      fact(
        StoneField.colors,
        _list(
          inCommon(_stone.colors, _other.colors).map((color) => color.label),
        ),
      ),
      _Section(
        title: 'Dureté (échelle de Mohs)',
        stones: (_stone, _other),
        cell: (stone) =>
            _Value(stone.hardness.isEmpty ? 'Non renseigné' : stone.hardness),
        note: harder != null
            ? 'La plus dure : ${harder.title}'
            : _stone.hardness.isNotEmpty && _stone.hardness == _other.hardness
            ? 'Même dureté'
            : null,
      ),
      fact(StoneField.group, _list(inCommon([_stone.group], [_other.group]))),
      fact(
        StoneField.countries,
        _list(inCommon(_stone.countries, _other.countries)),
      ),
    ];
  }

  /// « Calme, Joie », ou null s'il n'y a rien à dire.
  static String? _list(Iterable<String> items) {
    final list = items.where((item) => item.isNotEmpty).join(', ');
    return list.isEmpty ? null : list;
  }
}

/// Une donnée des deux pierres, et ce qu'elles y ont en commun.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.stones,
    required this.cell,
    this.common,
    this.note,
  });

  final String title;
  final (Stone, Stone) stones;
  final Widget Function(Stone stone) cell;
  final String? common;

  /// Une remarque sous les deux, quand « En commun » ne convient pas.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final below = common != null ? 'En commun : $common' : note;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.secondary,
              fontSize: 15,
            ),
          ),
          const Divider(color: Colors.white24, height: 12),
          _Pair(stones: stones, cell: cell),
          if (below != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                below,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Palette.soft, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}

/// Les deux côte à côte ; l'un sous l'autre quand une moitié d'écran ne suffit
/// plus au texte (petit téléphone en grands caractères).
class _Pair extends StatelessWidget {
  const _Pair({required this.stones, required this.cell, this.labelled = true});

  final (Stone, Stone) stones;
  final Widget Function(Stone stone) cell;

  /// Faux si la case dit déjà le nom de sa pierre.
  final bool labelled;

  /// La largeur d'une colonne en deçà de laquelle des mots seraient coupés,
  /// pour un texte de taille normale.
  static const double _column = 130;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final needed = MediaQuery.textScalerOf(context).scale(14) / 14 * _column;
      final stacked = space.maxWidth / 2 < needed;
      if (stacked) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            _cell(stones.$1, stacked: true),
            _cell(stones.$2, stacked: true),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Expanded(child: _cell(stones.$1, stacked: false)),
          Expanded(child: _cell(stones.$2, stacked: false)),
        ],
      );
    },
  );

  Widget _cell(Stone stone, {required bool stacked}) {
    if (!labelled) return cell(stone);
    // Côte à côte, la place dit de quelle pierre il s'agit : un lecteur d'écran,
    // lui, a besoin de son nom.
    return MergeSemantics(
      child: Semantics(
        label: stacked ? null : '${stone.title} :',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stacked)
              Text(
                stone.title,
                style: const TextStyle(color: Palette.soft, fontSize: 13),
              ),
            cell(stone),
          ],
        ),
      ),
    );
  }
}

/// La photo et le nom d'une pierre ; ouvre sa fiche.
class _StoneHead extends StatelessWidget {
  const _StoneHead({required this.stone, required this.onTap});

  final Stone stone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF10213B),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 120, child: StoneImage(stone.thumbnail)),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Text(
                      stone.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 17),
                    ),
                    const Text(
                      'Voir la fiche',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Palette.soft, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Une donnée d'une pierre.
class _Value extends StatelessWidget {
  const _Value(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(color: Colors.white),
  );
}
