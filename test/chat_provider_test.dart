import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/models/conversation.dart';
import 'package:laqait/providers/chat_provider.dart';
import 'package:laqait/services/chat_service.dart';

import 'fakes.dart';

void main() {
  late FakeChatService service;
  late ChatProvider chat;

  setUp(() async {
    service = FakeChatService();
    chat = ChatProvider(service: service)..setUser(me);
    await chat.loadConversations();
  });

  test('starts with no chats and listens for live messages', () {
    expect(chat.conversations, isEmpty);
    expect(chat.error, isNull);
    expect(service.isListening, isTrue);
  });

  test('Message finder creates one chat per report and reuses it', () async {
    final id = await chat.startChat('r1'); // owned by u2
    expect(chat.byId(id)?.userB, 'u2');
    expect(chat.otherName(chat.byId(id)!), 'Sara A.');
    expect(await chat.startChat('r1'), id);
    expect(chat.conversations.length, 1);
  });

  test('cannot message yourself about your own report', () async {
    await expectLater(chat.startChat('r7'), throwsA(isA<ChatFailure>()));
  });

  test('a sent message shows once, even after the Realtime echo', () async {
    final id = await chat.startChat('r1');
    await chat.open(id);
    await chat.send(id, '  Is it still there?  ');

    final list = chat.messagesFor(id)!;
    expect(list.length, 1);
    expect(list.single.text, 'Is it still there?');
    expect(chat.isMine(list.single), isTrue);
    expect(chat.isPending(list.single), isFalse);
    expect(chat.byId(id)!.lastMessage, 'Is it still there?');
  });

  test('a failed send removes the message and reports the error', () async {
    final id = await chat.startChat('r1');
    await chat.open(id);
    service.offline = true;
    await expectLater(chat.send(id, 'Hello'), throwsA(isA<ChatFailure>()));
    expect(chat.messagesFor(id), isEmpty);
  });

  test('new messages count as unread until the chat is opened', () async {
    final id = await chat.startChat('r1');
    service.receive(id, 'Hi, it is at the library desk');
    service.receive(id, 'Until 2 pm');
    expect(chat.unreadIn(id), 2);
    expect(chat.totalUnread, 2);

    await chat.open(id);
    expect(chat.unreadIn(id), 0);
    expect(service.markedRead, contains(id));
    expect(chat.messagesFor(id)!.length, 2);

    // While the chat is open, new messages are read straight away.
    service.receive(id, 'See you');
    expect(chat.unreadIn(id), 0);
    expect(chat.messagesFor(id)!.last.text, 'See you');

    chat.close(id);
    service.receive(id, 'Are you coming?');
    expect(chat.unreadIn(id), 1);
  });

  test('a chat someone else started appears in the list', () async {
    service.conversations.add(Conversation(
      id: 'c99',
      reportId: 'r7',
      userA: 'u3',
      userB: me,
      lastMessageAt: DateTime.now(),
    ));
    service.receive('c99', 'I found your backpack', from: 'u3');
    await pumpEventQueue();
    expect(chat.byId('c99'), isNotNull);
    expect(chat.otherName(chat.byId('c99')!), 'Mohammed K.');
  });

  test('load error is shown and signing out clears everything', () async {
    service.offline = true;
    await chat.loadConversations();
    expect(chat.error, contains('No connection'));

    chat.setUser(null);
    expect(chat.conversations, isEmpty);
    expect(chat.error, isNull);
    expect(service.isListening, isFalse);
  });

  test('display names are short and never empty', () {
    expect(ChatService.displayName('Sara Ahmed Alqahtani', 's@kfupm.edu.sa'),
        'Sara A.');
    expect(ChatService.displayName('Lina', 'l@kfupm.edu.sa'), 'Lina');
    expect(
        ChatService.displayName('  ', 's202012345@kfupm.edu.sa'), 's202012345');
  });
}
