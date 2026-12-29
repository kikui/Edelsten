import 'package:edelsten/core/models/comment.dart';
import 'package:edelsten/core/models/vote.dart';

class CommentHelper {
  /// Pose le vote de [pseudo], ou le retire s'il est déjà posé. Un vote
  /// remplace le vote contraire.
  static void toggleVote(Comment comment, Vote vote, String pseudo) {
    final (votes, others) = switch (vote) {
      Vote.like => (comment.like, comment.dislike),
      Vote.dislike => (comment.dislike, comment.like),
    };
    others.remove(pseudo);
    if (!votes.remove(pseudo)) votes.add(pseudo);
  }
}
