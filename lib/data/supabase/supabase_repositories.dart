import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/time_ago.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../models/post.dart';
import '../models/post_comment.dart';
import '../models/trending_topic.dart';
import '../repositories/repositories.dart';

SupabaseClient get _sb => Supabase.instance.client;

const _defaultColor = 0xFF6A3DF0;
const _profileCols = 'id,name,handle,color_value,bio';

int _int(Object? v, [int d = 0]) => v is num ? v.toInt() : d;

DateTime _time(Object? v) => DateTime.parse(v as String).toLocal();

AppUser _user(Map<String, dynamic> m) => AppUser(
      id: m['id'] as String,
      name: (m['name'] as String?) ?? 'مستخدم',
      handle: (m['handle'] as String?) ?? '',
      colorValue: _int(m['color_value'], _defaultColor),
      bio: (m['bio'] as String?) ?? '',
    );

String? get _myId => _sb.auth.currentUser?.id;

class SupabaseUserRepository implements UserRepository {
  @override
  AppUser get currentUser {
    final u = _sb.auth.currentUser;
    final meta = u?.userMetadata ?? const <String, dynamic>{};
    return AppUser(
      id: u?.id ?? '',
      name: (meta['name'] as String?) ?? 'مستخدم',
      handle: (meta['handle'] as String?) ??
          (u?.email?.split('@').first ?? 'user'),
      colorValue: _int(meta['color'], _defaultColor),
    );
  }

  @override
  Future<List<AppUser>> suggestedUsers() async {
    final rows = await _sb
        .from('profiles')
        .select(_profileCols)
        .neq('id', _myId ?? '')
        .limit(30);
    return rows.map(_user).toList();
  }
}

class SupabasePostRepository implements PostRepository {
  SupabasePostRepository({required this.me});

  final AppUser me;

  @override
  Future<List<Post>> fetchFeed() async {
    final rows = await _sb
        .from('posts_feed')
        .select()
        .order('created_at', ascending: false)
        .limit(50);
    return rows
        .map(
          (r) => Post(
            id: r['id'] as String,
            author: AppUser(
              id: r['author_id'] as String,
              name: (r['author_name'] as String?) ?? 'مستخدم',
              handle: (r['author_handle'] as String?) ?? '',
              colorValue: _int(r['author_color'], _defaultColor),
            ),
            text: r['text'] as String,
            createdAt: _time(r['created_at']),
            likes: _int(r['like_count']),
            comments: _int(r['comment_count']),
            isLiked: r['liked_by_me'] == true,
          ),
        )
        .toList();
  }

  @override
  Future<Post> create(String text) async {
    final row = await _sb
        .from('posts')
        .insert({'text': text})
        .select('id,created_at')
        .single();
    return Post(
      id: row['id'] as String,
      author: me,
      text: text,
      createdAt: _time(row['created_at']),
    );
  }

  @override
  Future<List<TrendingTopic>> trendingTopics() async => const [];
}

class SupabaseChatRepository implements ChatRepository {
  @override
  Future<List<Conversation>> fetchConversations() async {
    final me = _myId;
    if (me == null) return const [];
    final rows = await _sb
        .from('messages')
        .select('id,text,created_at,sender_id,receiver_id,read_at,'
            'sender:profiles!sender_id($_profileCols),'
            'receiver:profiles!receiver_id($_profileCols)')
        .or('sender_id.eq.$me,receiver_id.eq.$me')
        .order('created_at', ascending: false)
        .limit(300);

    final last = <String, Conversation>{};
    final unread = <String, int>{};
    for (final r in rows) {
      final mine = r['sender_id'] == me;
      final otherRow = (mine ? r['receiver'] : r['sender']) as Map<String, dynamic>?;
      if (otherRow == null) continue;
      final other = _user(otherRow);
      if (!mine && r['read_at'] == null) {
        unread[other.id] = (unread[other.id] ?? 0) + 1;
      }
      last.putIfAbsent(
        other.id,
        () => Conversation(
          id: other.id,
          user: other,
          lastMessage: '${mine ? 'أنت: ' : ''}${r['text']}',
          time: timeAgoAr(_time(r['created_at'])),
        ),
      );
    }
    return [
      for (final c in last.values)
        Conversation(
          id: c.id,
          user: c.user,
          lastMessage: c.lastMessage,
          time: c.time,
          unread: unread[c.id] ?? 0,
        ),
    ];
  }
}

class SupabaseNotificationRepository implements NotificationRepository {
  @override
  Future<List<AppNotification>> fetchNotifications() async {
    final rows = await _sb
        .from('notifications')
        .select('id,type,body,is_read,created_at,'
            'actor:profiles!actor_id($_profileCols)')
        .order('created_at', ascending: false)
        .limit(60);
    return [
      for (final r in rows)
        if (r['actor'] != null)
          AppNotification(
            id: r['id'] as String,
            user: _user(r['actor'] as Map<String, dynamic>),
            type: NotificationType.values.firstWhere(
              (t) => t.name == r['type'],
              orElse: () => NotificationType.like,
            ),
            text: (r['body'] as String?) ?? '',
            createdAt: _time(r['created_at']),
            isRead: r['is_read'] == true,
          ),
    ];
  }
}

class SupabaseSocialRepository implements SocialRepository {
  @override
  Future<void> setLike(String postId, bool liked) async {
    final me = _myId;
    if (me == null) return;
    if (liked) {
      try {
        await _sb.from('likes').insert({'post_id': postId});
      } on PostgrestException catch (e) {
        if (e.code != '23505') rethrow; // الإعجاب موجود مسبقاً
      }
    } else {
      await _sb.from('likes').delete().eq('post_id', postId).eq('user_id', me);
    }
  }

  @override
  Future<List<PostComment>> comments(String postId) async {
    final rows = await _sb
        .from('comments')
        .select('id,text,created_at,author:profiles!author_id($_profileCols)')
        .eq('post_id', postId)
        .order('created_at', ascending: true)
        .limit(100);
    return [
      for (final r in rows)
        if (r['author'] != null)
          PostComment(
            id: r['id'] as String,
            author: _user(r['author'] as Map<String, dynamic>),
            text: r['text'] as String,
            createdAt: _time(r['created_at']),
          ),
    ];
  }

  @override
  Future<void> addComment(String postId, String text) async {
    await _sb.from('comments').insert({'post_id': postId, 'text': text});
  }

  @override
  Future<List<ChatMessage>> thread(String otherId) async {
    final me = _myId;
    if (me == null) return const [];
    final rows = await _sb
        .from('messages')
        .select('id,text,created_at,sender_id')
        .or('and(sender_id.eq.$me,receiver_id.eq.$otherId),'
            'and(sender_id.eq.$otherId,receiver_id.eq.$me)')
        .order('created_at', ascending: true)
        .limit(200);
    return [
      for (final r in rows)
        ChatMessage(
          id: r['id'] as String,
          mine: r['sender_id'] == me,
          text: r['text'] as String,
          createdAt: _time(r['created_at']),
        ),
    ];
  }

  @override
  Future<void> sendMessage(String toId, String text) async {
    await _sb.from('messages').insert({'receiver_id': toId, 'text': text});
  }

  @override
  Future<void> markThreadRead(String otherId) async {
    final me = _myId;
    if (me == null) return;
    await _sb
        .from('messages')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('sender_id', otherId)
        .eq('receiver_id', me)
        .isFilter('read_at', null);
  }

  @override
  Future<void> markNotificationsRead() async {
    final me = _myId;
    if (me == null) return;
    await _sb
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', me)
        .eq('is_read', false);
  }
}
