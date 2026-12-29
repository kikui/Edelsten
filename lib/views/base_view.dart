import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Prévient les écrans quand on y revient ; à donner au navigateur de l'appli.
final routeObserver = RouteObserver<PageRoute<dynamic>>();

/// Crée le modèle d'un écran, le donne à [builder] à chaque changement, et le
/// ferme avec l'écran.
class BaseView<T extends ChangeNotifier> extends StatefulWidget {
  const BaseView({
    super.key,
    required this.builder,
    this.onModelReady,
    this.onReturn,
  });

  final Widget Function(BuildContext context, T model, Widget? child) builder;
  final void Function(T model)? onModelReady;

  /// Au retour d'un écran ouvert par-dessus, quel que soit ce qui l'a ouvert :
  /// un bouton d'ici, ou une adresse web (attendre `pushNamed` la manquerait).
  final void Function(T model)? onReturn;

  @override
  State<BaseView<T>> createState() => _BaseViewState<T>();
}

class _BaseViewState<T extends ChangeNotifier> extends State<BaseView<T>>
    with RouteAware {
  late final T _model;

  @override
  void initState() {
    super.initState();
    _model = locator<T>();
    widget.onModelReady?.call(_model);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.onReturn == null) return;
    final route = ModalRoute.of(context);
    if (route is PageRoute) routeObserver.subscribe(this, route);
  }

  @override
  void didPopNext() => widget.onReturn?.call(_model);

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<T>.value(
      value: _model,
      child: Consumer<T>(builder: widget.builder),
    );
  }
}
