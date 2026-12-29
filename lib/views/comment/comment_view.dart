import 'package:edelsten/core/models/user.dart';
import 'package:edelsten/core/models/vote.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/comments_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/comment/comment_item.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CommentsView extends StatelessWidget {
  const CommentsView({super.key, required this.uuidStone});

  final String uuidStone;

  @override
  Widget build(BuildContext context) {
    final connected = context.watch<User?>() != null;
    return BaseView<CommentModel>(
      onModelReady: (model) => model.getComments(uuidStone),
      builder: (context, model, child) => Scaffold(
        body: GradientBackground(
          child: Column(
            children: [
              const PageHeader(),
              Expanded(child: _comments(context, model)),
              if (connected) _messageBar(context, model),
            ],
          ),
        ),
      ),
    );
  }

  Widget _comments(BuildContext context, CommentModel model) {
    if (model.state == ViewState.busy) {
      return const Center(child: CircularProgressIndicator());
    }
    final message =
        model.errorMessage ??
        (model.comments.isEmpty ? 'Aucun commentaire pour le moment.' : null);
    if (message != null) return Center(child: MessageText(message));
    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: model.comments.length,
      itemBuilder: (context, index) {
        final comment = model.comments[index];
        return CommentItemWidget(
          comment: comment,
          onVote: (Vote vote) async {
            final saved = await model.toggleVote(comment, vote);
            if (!saved && context.mounted) _showNotSaved(context);
          },
        );
      },
    );
  }

  Widget _messageBar(BuildContext context, CommentModel model) {
    Future<void> send() async {
      final sent = await model.sendMessage(uuidStone);
      if (!sent && context.mounted) _showNotSaved(context);
    }

    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: model.messageBarController,
                onSubmitted: (_) => send(),
                decoration: const InputDecoration(
                  hintText: 'Envoie ton message ici ;)',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Envoyer',
              icon: const Icon(Icons.send),
              onPressed: send,
            ),
          ],
        ),
      ),
    );
  }

  void _showNotSaved(BuildContext context) => showErrorNotification(
    context,
    title: 'Non enregistré',
    message: 'La base de données ne répond pas, réessaye plus tard.',
  );
}
