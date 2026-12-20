import 'package:flutter/material.dart';
import 'package:offline_sync/offline_sync.dart';

import 'demo_backend.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key, required this.sync, required this.backend});

  final OfflineSync sync;
  final DemoBackend backend;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  late final Collection notes = widget.sync.store.collection('notes');

  SyncEngine get engine => widget.sync.engine;

  Future<void> _add() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New note'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (title == null || title.trim().isEmpty) return;
    await notes.create(notes.newId(), {'title': title.trim(), 'done': false});
  }

  Future<void> _simulateSilentPush() async {
    widget.backend.addElsewhere(notes.newId(), 'Added on another device');
    final handler = SyncSilentPushHandler(engine);
    final result = await handler.handle(
      const SilentPushMessage({'sync': 'notes'}),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Silent push handled: ${result.name}')),
    );
  }

  Future<void> _editFirstElsewhere() async {
    final all = await notes.getAll();
    if (all.isEmpty) return;
    widget.backend.editElsewhere(all.first.id, {'title': 'Edited elsewhere'});
  }

  void _showAttention() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => _AttentionSheet(sync: widget.sync),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        actions: [
          _StatusChip(sync: widget.sync),
          PopupMenuButton<String>(
            onSelected: (value) => switch (value) {
              'sync' => widget.sync.coordinator.syncNow(),
              'push' => _simulateSilentPush(),
              _ => _editFirstElsewhere(),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'sync', child: Text('Sync now')),
              PopupMenuItem(value: 'push', child: Text('Simulate silent push')),
              PopupMenuItem(
                value: 'edit',
                child: Text('Edit first note on another device'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          SwitchListTile(
            title: const Text('Network'),
            subtitle: Text(
              widget.backend.online
                  ? 'Online: changes sync in the background'
                  : 'Offline: changes are kept on this device',
            ),
            value: widget.backend.online,
            onChanged: (value) => setState(() => widget.backend.online = value),
          ),
          StreamBuilder<QueueSummary>(
            stream: widget.sync.store.watchQueue(),
            builder: (context, snapshot) {
              final attention = snapshot.data?.needsAttention ?? 0;
              if (attention == 0) return const SizedBox.shrink();
              return MaterialBanner(
                content: Text('$attention change(s) need your attention'),
                actions: [
                  TextButton(
                    onPressed: _showAttention,
                    child: const Text('Review'),
                  ),
                ],
              );
            },
          ),
          Expanded(
            child: StreamBuilder<List<CachedEntity>>(
              stream: notes.watchAll(),
              builder: (context, snapshot) {
                final items = snapshot.data ?? const <CachedEntity>[];
                if (items.isEmpty) {
                  return const Center(child: Text('No notes yet'));
                }
                return ListView(
                  children: [for (final note in items) _tile(note)],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        tooltip: 'Add note',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _tile(CachedEntity note) {
    final done = note.data['done'] == true;
    return Dismissible(
      key: ValueKey(note.id),
      onDismissed: (_) => notes.delete(note.id),
      background: const ColoredBox(color: Colors.redAccent),
      child: CheckboxListTile(
        value: done,
        onChanged: (value) => notes.update(note.id, {'done': value ?? false}),
        title: Text('${note.data['title']}'),
        subtitle: note.dirty ? const Text('Waiting to sync') : null,
        secondary: Icon(note.dirty ? Icons.cloud_upload : Icons.cloud_done),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.sync});

  final OfflineSync sync;

  SyncEngine get engine => sync.engine;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SyncPhase>(
      valueListenable: engine.phase,
      builder: (context, phase, _) {
        return StreamBuilder<QueueSummary>(
          stream: sync.store.watchQueue(),
          builder: (context, snapshot) {
            final pending = snapshot.data?.pending ?? 0;
            final label = switch (phase) {
              SyncPhase.syncing => 'Syncing',
              SyncPhase.offline => 'Offline',
              SyncPhase.authRequired => 'Sign in',
              SyncPhase.idle => pending == 0 ? 'Synced' : '$pending waiting',
            };
            return Chip(label: Text(label));
          },
        );
      },
    );
  }
}

class _AttentionSheet extends StatelessWidget {
  const _AttentionSheet({required this.sync});

  final OfflineSync sync;

  SyncEngine get engine => sync.engine;

  /// A decision changes the queue; deliver it now instead of waiting for the
  /// next trigger.
  Future<void> _then(BuildContext context, Future<void> decision) async {
    await decision;
    await sync.coordinator.syncNow();
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Mutation>>(
      future: sync.store.queued(),
      builder: (context, snapshot) {
        final parked = (snapshot.data ?? const <Mutation>[])
            .where((m) => m.state == MutationState.needsAttention)
            .toList();
        return ListView(
          shrinkWrap: true,
          children: [
            for (final m in parked)
              ListTile(
                title: Text('${m.operation.name} ${m.entityId}'),
                subtitle: Text(m.failureCode ?? ''),
                trailing: Wrap(
                  spacing: 8,
                  children: m.conflictSnapshot == null
                      ? [
                          TextButton(
                            onPressed: () => _then(context, engine.retry(m.id)),
                            child: const Text('Retry'),
                          ),
                          TextButton(
                            onPressed: () =>
                                _then(context, engine.discard(m.id)),
                            child: const Text('Discard'),
                          ),
                        ]
                      : [
                          TextButton(
                            onPressed: () => _then(
                              context,
                              engine.resolveConflict(
                                m.id,
                                ConflictChoice.keepMine,
                              ),
                            ),
                            child: const Text('Keep mine'),
                          ),
                          TextButton(
                            onPressed: () => _then(
                              context,
                              engine.resolveConflict(
                                m.id,
                                ConflictChoice.keepTheirs,
                              ),
                            ),
                            child: const Text('Keep theirs'),
                          ),
                        ],
                ),
              ),
          ],
        );
      },
    );
  }
}
