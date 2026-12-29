import 'package:edelsten/core/models/comment.dart';
import 'package:edelsten/core/models/user.dart';
import 'package:edelsten/core/models/vote.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CommentItemWidget extends StatelessWidget {
  const CommentItemWidget({
    super.key,
    required this.comment,
    required this.onVote,
  });

  final Comment comment;
  final void Function(Vote vote) onVote;

  @override
  Widget build(BuildContext context) {
    final pseudo = context.watch<User?>()?.pseudo;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: const Color(0xFF10213B),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      comment.title.isEmpty
                          ? comment.user
                          : '${comment.user} - ${comment.title}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.secondary,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      _formatDate(comment.date.toLocal()),
                      style: const TextStyle(
                        color: Color(0xFF9A9A9A),
                        fontStyle: FontStyle.italic,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              _voteButton(
                Vote.like,
                comment.like,
                Icons.thumb_up,
                Colors.green,
                pseudo,
              ),
              _voteButton(
                Vote.dislike,
                comment.dislike,
                Icons.thumb_down,
                Colors.redAccent,
                pseudo,
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            comment.body,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _voteButton(
    Vote vote,
    List<String> votes,
    IconData icon,
    Color activeColor,
    String? pseudo,
  ) {
    return TextButton.icon(
      onPressed: pseudo == null ? null : () => onVote(vote),
      icon: Icon(
        icon,
        color: votes.contains(pseudo) ? activeColor : Colors.grey,
      ),
      label: Text(
        '${votes.length}',
        style: const TextStyle(color: Colors.grey, fontSize: 18),
      ),
    );
  }

  static String _formatDate(DateTime date) {
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }
}
