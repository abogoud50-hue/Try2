import '../models/chat_message.dart';
import '../models/post_comment.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/conversation.dart';
import '../models/post.dart';
import '../models/trending_topic.dart';

/// عقود الوصول للبيانات. الواجهات تتعامل معها فقط؛
/// وفي المرحلة القادمة نضيف تنفيذ Firebase ونبدّله في providers.dart.
abstract class UserRepository {
  AppUser get currentUser;
  Future<List<AppUser>> suggestedUsers();
}

abstract class PostRepository {
  Future<List<Post>> fetchFeed();
  Future<Post> create(String text);
  Future<List<TrendingTopic>> trendingTopics();
}

abstract class ChatRepository {
  Future<List<Conversation>> fetchConversations();
}

abstract class NotificationRepository {
  Future<List<AppNotification>> fetchNotifications();
}

/// إعجاب / تعليق / رسائل / قراءة الإشعارات.
abstract class SocialRepository {
  Future<void> setLike(String postId, bool liked);
  Future<List<PostComment>> comments(String postId);
  Future<void> addComment(String postId, String text);
  Future<List<ChatMessage>> thread(String otherId);
  Future<void> sendMessage(String toId, String text);
  Future<void> markThreadRead(String otherId);
  Future<void> markNotificationsRead();
}

/// تنفيذ فارغ يُستخدم عند عدم ضبط Supabase.
class NoopSocialRepository implements SocialRepository {
  @override
  Future<void> setLike(String postId, bool liked) async {}
  @override
  Future<List<PostComment>> comments(String postId) async => const [];
  @override
  Future<void> addComment(String postId, String text) async {}
  @override
  Future<List<ChatMessage>> thread(String otherId) async => const [];
  @override
  Future<void> sendMessage(String toId, String text) async {}
  @override
  Future<void> markThreadRead(String otherId) async {}
  @override
  Future<void> markNotificationsRead() async {}
}
