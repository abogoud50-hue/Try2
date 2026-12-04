import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/models/app_user.dart';
import '../../data/providers.dart';
import '../config/supabase_config.dart';

final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// يستمع للإشعارات الجديدة لحظياً، ويعرض تنبيهاً أعلى الشاشة.
class LiveNotifications extends ConsumerStatefulWidget {
  const LiveNotifications({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LiveNotifications> createState() => _LiveNotificationsState();
}

class _LiveNotificationsState extends ConsumerState<LiveNotifications> {
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    if (!SupabaseConfig.isConfigured) return;
    ref.listenManual<AppUser>(
      currentUserProvider,
      (_, me) => _subscribe(me.id),
      fireImmediately: true,
    );
  }

  void _subscribe(String uid) {
    final sb = Supabase.instance.client;
    final old = _channel;
    if (old != null) {
      sb.removeChannel(old);
      _channel = null;
    }
    if (uid.isEmpty) return;
    _channel = sb
        .channel('notifications-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (payload) => _onInsert(payload.newRecord),
        )
        .subscribe();
  }

  Future<void> _onInsert(Map<String, dynamic> rec) async {
    if (!mounted) return;
    ref.invalidate(notificationsProvider);
    if (rec['type'] == 'message') ref.invalidate(conversationsProvider);

    var name = 'شخص ما';
    try {
      final p = await Supabase.instance.client
          .from('profiles')
          .select('name')
          .eq('id', rec['actor_id'] as String)
          .maybeSingle();
      if (p != null) name = p['name'] as String;
    } catch (_) {}
    if (!mounted) return;

    rootMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          content: Text('$name ${rec['body'] ?? ''}'),
        ),
      );
  }

  @override
  void dispose() {
    final ch = _channel;
    if (ch != null && SupabaseConfig.isConfigured) {
      Supabase.instance.client.removeChannel(ch);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
