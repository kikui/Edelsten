import 'dart:async';

import 'package:edelsten/core/helper/comment_helper.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/comment_repository.dart';
import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';

class CommentModel extends BaseModel {
  final CommentRepository _commentRepo = locator<CommentRepository>();
  final AuthenticationService _auth = locator<AuthenticationService>();
  final TextEditingController messageBarController = TextEditingController();
  StreamSubscription<List<Comment>>? _subscription;

  List<Comment> comments = const [];
  String? errorMessage;

  void getComments(String stoneId) {
    setState(ViewState.busy);
    try {
      _subscription = _commentRepo.getComments(stoneId).listen((list) {
        comments = list;
        errorMessage = null;
        setState(ViewState.idle);
      }, onError: (_) => _loadingFailed());
    } catch (_) {
      _loadingFailed();
    }
  }

  void _loadingFailed() {
    errorMessage = 'Commentaires indisponibles, réessaye plus tard.';
    setState(ViewState.idle);
  }

  /// Envoie le message tapé. Renvoie false s'il n'a pas pu partir : il reste
  /// alors dans le champ.
  Future<bool> sendMessage(String stoneId) async {
    final user = _auth.user;
    final body = messageBarController.text.trim();
    if (user == null || body.isEmpty) return true;
    messageBarController.clear();
    try {
      await _commentRepo.addComment(
        Comment(stoneId: stoneId, user: user.pseudo, body: body),
      );
      return true;
    } catch (_) {
      if (!_closed) messageBarController.text = body;
      return false;
    }
  }

  /// Renvoie false si le vote n'a pas pu être enregistré ; il est alors annulé.
  Future<bool> toggleVote(Comment comment, Vote vote) async {
    final user = _auth.user;
    if (user == null) return true;
    final like = [...comment.like];
    final dislike = [...comment.dislike];
    CommentHelper.toggleVote(comment, vote, user.pseudo);
    notifyListeners();
    try {
      await _commentRepo.updateComment(comment);
      return true;
    } catch (_) {
      comment.like
        ..clear()
        ..addAll(like);
      comment.dislike
        ..clear()
        ..addAll(dislike);
      notifyListeners();
      return false;
    }
  }

  bool _closed = false;

  @override
  void dispose() {
    _closed = true;
    messageBarController.dispose();
    _subscription?.cancel();
    super.dispose();
  }
}
