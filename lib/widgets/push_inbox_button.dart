import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/push_inbox.dart';

class PushInboxButton extends StatelessWidget {
  const PushInboxButton({
    super.key,
    required this.onOpen,
    this.emptyLabel = 'No workout notifications yet.',
  });

  final void Function(PushWorkoutEntry entry) onOpen;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: PushInbox.instance,
      builder: (context, _) {
        final unread = PushInbox.instance.unreadCount;

        return IconButton(
          tooltip: 'Workout notifications',
          onPressed: () => _openSheet(context),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.fitness_center),
              if (unread > 0)
                Positioned(
                  right: -6,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      unread > 9 ? '9+' : '$unread',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    final inbox = PushInbox.instance;
    await inbox.load();

    if (!context.mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return AnimatedBuilder(
          animation: inbox,
          builder: (context, _) {
            final entries = inbox.entries;

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.6,
                child: Column(
                  children: [
                    if (kDebugMode)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () async {
                              await inbox.add(
                                PushWorkoutEntry(
                                  id: 'debug-${DateTime.now().microsecondsSinceEpoch}',
                                  title: 'New training assigned',
                                  body: 'New workout: Speed Test · Target 0:24.50 · Sprint Invitational',
                                  receivedAt: DateTime.now(),
                                  planId: int.tryParse(
                                    const String.fromEnvironment(
                                      'DEBUG_PLAN_ID',
                                    ),
                                  ),
                                  workoutIds: const [],
                                ),
                              );
                            },
                            icon: const Icon(Icons.bug_report_outlined),
                            label: const Text('Simulate a test push'),
                          ),
                        ),
                      ),
                    Expanded(
                      child: entries.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  emptyLabel,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              itemCount: entries.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final entry = entries[index];

                                return Card(
                                  margin: EdgeInsets.zero,
                                  child: ListTile(
                                    leading: Icon(
                                      entry.seen
                                          ? Icons.notifications_none
                                          : Icons.notifications_active,
                                      color: entry.seen
                                          ? Colors.grey
                                          : Theme.of(context)
                                                .colorScheme
                                                .primary,
                                    ),
                                    title: Text(
                                      entry.title.isEmpty
                                          ? 'New workout'
                                          : entry.title,
                                      style: TextStyle(
                                        fontWeight: entry.seen
                                            ? FontWeight.normal
                                            : FontWeight.bold,
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (entry.body.isNotEmpty)
                                          Text(entry.body),
                                        Text(
                                          _receivedLabel(entry.receivedAt),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () async {
                                      await inbox.markSeen(entry.id);
                                      if (!sheetContext.mounted) {
                                        return;
                                      }
                                      Navigator.of(sheetContext).pop();
                                      onOpen(entry);
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _receivedLabel(DateTime receivedAt) {
    final difference = DateTime.now().difference(receivedAt);

    if (difference.inMinutes < 1) {
      return 'Just now';
    }
    if (difference.inHours < 1) {
      return '${difference.inMinutes} min ago';
    }
    if (difference.inDays < 1) {
      return '${difference.inHours} hr ago';
    }

    return '${difference.inDays} day(s) ago';
  }
}
