import 'package:flutter/foundation.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../services/chat_service.dart';

/// Chats (F4): the conversation list, the messages of each chat, unread
/// counts and live updates from Supabase Realtime.
class ChatProvider extends ChangeNotifier {
  ChatProvider({ChatService? service}) : _service = service ?? ChatService();

  final ChatService _service;

  String? _me;
  List<Conversation> conversations = [];
  bool isLoading = false;
  String? error;

  final Map<String, List<Message>> _messages = {};
  final Map<String, String> _messageErrors = {};
  final Set<String> _loadingMessages = {};
  final Set<String> _pending = {};
  final Map<String, String> _names = {};
  final Map<String, int> _unread = {};
  String? _openId;
  VoidCallback? _stopListening;

  String? get myId => _me;

  /// Called by main.dart whenever the signed-in user changes.
  void setUser(String? userId) {
    if (userId == _me) return;
    _stopListening?.call();
    _stopListening = null;
    _me = userId;
    conversations = [];
    error = null;
    _messages.clear();
    _messageErrors.clear();
    _names.clear();
    _unread.clear();
    _openId = null;
    notifyListeners();
    if (userId == null) return;
    loadConversations();
    try {
      _stopListening = _service.listen(
        onMessage: _onMessage,
        onConversation: _onConversation,
      );
    } catch (_) {
      // No live updates; pull to refresh still works.
    }
  }

  Conversation? byId(String id) {
    for (final c in conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  String nameOf(String userId) => _names[userId] ?? 'KFUPM student';

  String otherName(Conversation c) => nameOf(c.otherUser(_me ?? ''));

  bool isMine(Message m) => m.senderId == _me;

  /// True while a message is on its way to the server.
  bool isPending(Message m) => _pending.contains(m.id);

  int unreadIn(String conversationId) => _unread[conversationId] ?? 0;

  /// Badge on the Chats tab.
  int get totalUnread => _unread.values.fold(0, (a, b) => a + b);

  List<Message>? messagesFor(String conversationId) =>
      _messages[conversationId];

  String? messageErrorFor(String conversationId) =>
      _messageErrors[conversationId];

  Future<void> loadConversations() async {
    if (_me == null) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final list = await _service.fetchConversations();
      final unread = await _service.fetchUnreadCounts();
      conversations = list;
      _unread
        ..clear()
        ..addAll(unread);
      if (_openId != null) _unread.remove(_openId);
      await _loadNames(list);
    } catch (e) {
      error = ChatService.describe(e);
    }
    isLoading = false;
    notifyListeners();
  }

  /// The chat screen calls this when it opens: loads the messages and
  /// marks the chat as read. New messages in it stay read while it is open.
  Future<void> open(String conversationId) async {
    _openId = conversationId;
    if (_unread.remove(conversationId) != null) notifyListeners();
    _service.markRead(conversationId).catchError((_) {});
    await loadMessages(conversationId);
  }

  void close(String conversationId) {
    if (_openId == conversationId) _openId = null;
  }

  Future<void> loadMessages(String conversationId) async {
    if (!_loadingMessages.add(conversationId)) return;
    _messageErrors.remove(conversationId);
    notifyListeners();
    try {
      final fetched = await _service.fetchMessages(conversationId);
      // Keep anything Realtime delivered while the list was loading.
      final byId = {for (final m in fetched) m.id: m};
      for (final m in _messages[conversationId] ?? const <Message>[]) {
        if (!_pending.contains(m.id)) byId.putIfAbsent(m.id, () => m);
      }
      final pending = [
        for (final m in _messages[conversationId] ?? const <Message>[])
          if (_pending.contains(m.id)) m,
      ];
      _messages[conversationId] = [...byId.values, ...pending]
        ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    } catch (e) {
      _messageErrors[conversationId] = ChatService.describe(e);
    }
    _loadingMessages.remove(conversationId);
    notifyListeners();
  }

  /// "Message finder" / "Message owner" on a report. Returns the id of the
  /// chat to open. Throws [ChatFailure] or a Supabase error; use
  /// [ChatService.describe] for the message.
  Future<String> startChat(String reportId) async {
    for (final c in conversations) {
      if (c.reportId == reportId && c.userA == _me) return c.id;
    }
    final c = await _service.startConversation(reportId);
    _putConversation(c);
    await _loadNames([c]);
    notifyListeners();
    return c.id;
  }

  /// Shows the message at once, then sends it. If sending fails the message
  /// is removed again and the error is re-thrown so the screen can say so.
  Future<void> send(String conversationId, String text) async {
    final body = text.trim();
    if (body.isEmpty || _me == null) return;
    final temp = Message(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      conversationId: conversationId,
      senderId: _me!,
      text: body,
      sentAt: DateTime.now(),
    );
    _pending.add(temp.id);
    _messages[conversationId] = [..._messages[conversationId] ?? [], temp];
    notifyListeners();
    try {
      final saved = await _service.sendMessage(conversationId, body);
      _removeMessage(temp);
      _addMessage(saved);
    } catch (_) {
      _removeMessage(temp);
      rethrow;
    } finally {
      _pending.remove(temp.id);
      notifyListeners();
    }
  }

  void _onMessage(Message m) {
    final isNewChat = byId(m.conversationId) == null;
    _addMessage(m);
    if (m.senderId != _me && m.conversationId != _openId) {
      _unread[m.conversationId] = unreadIn(m.conversationId) + 1;
    } else if (m.conversationId == _openId) {
      _service.markRead(m.conversationId).catchError((_) {});
    }
    // Someone started a chat with this user: fetch it with its names.
    if (isNewChat) loadConversations();
    notifyListeners();
  }

  void _onConversation(Conversation c) {
    final isNew = byId(c.id) == null;
    _putConversation(c);
    if (isNew) _loadNames([c]).then((_) => notifyListeners());
    notifyListeners();
  }

  void _addMessage(Message m) {
    final list = _messages[m.conversationId];
    if (list != null && !list.any((x) => x.id == m.id)) {
      _messages[m.conversationId] = [...list, m]
        ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    }
    final c = byId(m.conversationId);
    if (c != null && !m.sentAt.isBefore(c.lastMessageAt)) {
      _putConversation(
          c.copyWith(lastMessage: m.text, lastMessageAt: m.sentAt));
    }
  }

  void _removeMessage(Message m) {
    final list = _messages[m.conversationId];
    if (list == null) return;
    _messages[m.conversationId] = [
      for (final x in list)
        if (x.id != m.id) x,
    ];
  }

  /// Adds or replaces a chat, keeping the newest message first.
  void _putConversation(Conversation c) {
    conversations = [
      c,
      for (final x in conversations)
        if (x.id != c.id) x,
    ]..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
  }

  Future<void> _loadNames(List<Conversation> list) async {
    final me = _me;
    if (me == null) return;
    final missing = {
      for (final c in list) c.otherUser(me),
    }.where((id) => !_names.containsKey(id));
    if (missing.isEmpty) return;
    try {
      _names.addAll(await _service.fetchNames(missing));
    } catch (_) {
      // Names are optional; "KFUPM student" is shown instead.
    }
  }

  @override
  void dispose() {
    _stopListening?.call();
    super.dispose();
  }
}
