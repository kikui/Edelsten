import 'dart:math';

import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:edelsten/views/widgets/stones/favory_button.dart';
import 'package:edelsten/views/widgets/stones/photo_caption.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:material_ui/material_ui.dart';

class StoneListItem extends StatelessWidget {
  const StoneListItem({
    super.key,
    required this.model,
    required this.stone,
    this.onOpen,
  });

  final StoneListModel model;
  final Stone stone;

  /// Null : la fiche s'ouvre par-dessus.
  final void Function(String stoneId)? onOpen;

  /// De combien agrandir la carte pour qu'un grand texte y tienne.
  static double scaleOf(BuildContext context) =>
      max(1, MediaQuery.textScalerOf(context).scale(20) / 20);

  void _open(BuildContext context) => onOpen == null
      ? Navigator.pushNamed(context, RoutesNames.stone(stone.id))
      : onOpen!(stone.id);

  @override
  Widget build(BuildContext context) {
    final label = [
      ?model.otherNameFound(stone),
      ?model.rankLabel(stone),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Material(
        color: const Color(0xFF10213B),
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            StoneImage(stone.thumbnail),
            Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: double.infinity,
                child: ExcludeSemantics(
                  child: PhotoCaption(
                    title: stone.title,
                    overview: stone.overview,
                    titleSize: 20,
                  ),
                ),
              ),
            ),
            if (label.isNotEmpty)
              Positioned(
                top: 12,
                left: 12,
                // La place du bouton des favoris.
                right: 65,
                child: ExcludeSemantics(child: _Label(label)),
              ),
            Positioned.fill(
              child: MergeSemantics(
                child: Semantics(
                  button: true,
                  label: [
                    stone.title,
                    stone.overview,
                    if (label.isNotEmpty) label,
                  ].join(', '),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(onTap: () => _open(context)),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 5,
              right: 5,
              child: FavoryButton(
                stoneTitle: stone.title,
                isFavory: model.isFavory(stone.id),
                onPressed: () => model.toggleFavory(stone.id),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// L'autre nom qui l'a fait trouver et ce qui la classe, sur sa photo.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.topLeft,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.veil,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(text, style: const TextStyle(color: Colors.white)),
      ),
    ),
  );
}
