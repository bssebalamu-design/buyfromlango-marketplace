import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:marketplace/models/local_chat_model.dart';
import 'package:marketplace/utils/local_chat_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('keeps conversations isolated by inbox owner', () async {
    final LocalChatConversation conversation = LocalChatConversation(
      id: 'listing-1',
      title: 'Tomatoes',
      subtitle: 'Listing enquiry',
      updatedAt: DateTime(2026, 1, 1),
      messages: const <LocalChatMessage>[],
    );

    await LocalChatStore.save('owner-a', conversation);

    final List<LocalChatConversation> ownerInbox = await LocalChatStore.load(
      'owner-a',
    );
    expect(ownerInbox, hasLength(1));
    expect(ownerInbox.single.id, conversation.id);
    expect(ownerInbox.single.title, conversation.title);
    expect(await LocalChatStore.load('owner-b'), isEmpty);
  });
}
