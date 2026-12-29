import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/models/comment.dart';

class CommentRepository {
  CommentRepository({FirebaseFirestore? dataBase})
    : _injectedDataBase = dataBase;

  final FirebaseFirestore? _injectedDataBase;

  // Lu au premier usage : l'appli doit démarrer même sans Firebase.
  CollectionReference<Map<String, dynamic>> get _comments =>
      (_injectedDataBase ?? FirebaseFirestore.instance).collection('comments');

  /// Les commentaires d'une pierre, triés par « j'aime » puis du plus récent.
  Stream<List<Comment>> getComments(String stoneId) => _comments
      .where('stoneId', isEqualTo: stoneId)
      .orderBy('like')
      .orderBy('date', descending: true)
      .snapshots()
      .map(
        (snapshot) => [
          for (final document in snapshot.docs)
            _fromMap(document.id, document.data()),
        ],
      );

  Future<void> addComment(Comment comment) => _comments.add(_toMap(comment));

  Future<void> updateComment(Comment comment) =>
      _comments.doc(comment.id).set(_toMap(comment));

  Comment _fromMap(String id, Map<String, dynamic> data) => Comment(
    id: id,
    title: data['title'] as String? ?? '',
    stoneId: data['stoneId'] as String? ?? '',
    user: data['user'] as String? ?? '',
    body: data['body'] as String? ?? '',
    date: (data['date'] as Timestamp?)?.toDate(),
    like: List<String>.from(data['like'] as List? ?? const []),
    dislike: List<String>.from(data['dislike'] as List? ?? const []),
    request: data['request'] as bool? ?? false,
  );

  Map<String, dynamic> _toMap(Comment comment) => {
    'title': comment.title,
    'stoneId': comment.stoneId,
    'user': comment.user,
    'body': comment.body,
    'date': Timestamp.fromDate(comment.date),
    'like': comment.like,
    'dislike': comment.dislike,
    'request': comment.request,
  };
}
