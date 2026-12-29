import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

class ParametersModel extends BaseModel {
  final AuthenticationService _authService = locator<AuthenticationService>();

  Future<bool> logout() async {
    setState(ViewState.busy);
    final result = await _authService.logout();
    setState(ViewState.idle);
    return result;
  }
}
