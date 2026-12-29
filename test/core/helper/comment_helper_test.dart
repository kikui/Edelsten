import 'package:edelsten/core/helper/comment_helper.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('un vote se pose, remplace le contraire, puis se retire', () {
    final comment = Comment(
      stoneId: 'ruby',
      user: 'Camille',
      body: '',
      like: ['Sacha'],
    );

    CommentHelper.toggleVote(comment, Vote.like, 'Alix');
    expect(comment.like, ['Sacha', 'Alix']);

    CommentHelper.toggleVote(comment, Vote.dislike, 'Alix');
    expect(comment.like, ['Sacha']);
    expect(comment.dislike, ['Alix']);

    CommentHelper.toggleVote(comment, Vote.dislike, 'Alix');
    expect(comment.dislike, isEmpty);
  });
}
