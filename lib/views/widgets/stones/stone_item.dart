import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/user.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/stones/favory_button.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class StoneListItem extends StatelessWidget {
  const StoneListItem({super.key, required this.model, required this.stone});

  final StoneListModel model;
  final Stone stone;

  Future<void> _open(BuildContext context) async {
    await Navigator.pushNamed(context, RoutesNames.stone, arguments: stone);
    model.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final connected = context.watch<User?>() != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Material(
        color: const Color(0xFF10213B),
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            StoneImage(stone.defaultPicture),
            // Voile sombre : le texte reste lisible sur une photo claire.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    stone.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    stone.overview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: () => _open(context)),
              ),
            ),
            if (connected)
              Positioned(
                top: 5,
                right: 5,
                child: FavoryButton(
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
