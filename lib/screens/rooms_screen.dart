import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firebase_service.dart';
import 'room_home_screen.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen>
    with TickerProviderStateMixin {
  final _search = TextEditingController();
  late final AnimationController _enterCtrl;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 250))
      ..forward();
  }

  @override
  void dispose() {
    _search.dispose();
    _enterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = FirebaseSvc.I;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            title: const Text('Rooms'),
            actions: [
              IconButton(
                tooltip: 'Sign out',
                onPressed: () => FirebaseAuth.instance.signOut(),
                icon: const Icon(Icons.logout_rounded),
              )
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(58),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SearchBar(
                  controller: _search,
                  elevation: const WidgetStatePropertyAll(0),
                  leading: const Icon(Icons.search),
                  hintText: 'Search by name or ID',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ),
          SliverFillRemaining(
            child: FadeTransition(
              opacity:
                  CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOut),
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: svc.myRoomsStream(),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const _SkeletonList();
                  }

                  final docs = snap.data?.docs ?? [];
                  final q = _search.text.trim().toLowerCase();
                  final items = q.isEmpty
                      ? docs
                      : docs.where((d) {
                          final name = (d['name'] as String?) ?? 'Room';
                          return name.toLowerCase().contains(q) ||
                              d.id.toLowerCase().contains(q);
                        }).toList();

                  if (items.isEmpty) {
                    return const _EmptyState(
                      title: 'No rooms',
                      subtitle: 'Create a room or join with a 6-character code',
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async => setState(() {}),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(height: 0),
                      itemBuilder: (context, i) {
                        final d = items[i];
                        final id = d.id;
                        final name =
                            (d['name'] as String?)?.trim().isNotEmpty == true
                                ? d['name']
                                : 'Room';

                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          background: const _SwipeBackground(),
                          confirmDismiss: (_) async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text('Leave room?'),
                                content:
                                    Text('You will be removed from "$name"'),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancel')),
                                  FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Leave')),
                                ],
                              ),
                            );
                            if (ok == true) {
                              try {
                                await FirebaseSvc.I.joinRoomByCode(
                                    id); // ensure this exists in your service
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Left "$name"')));
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content:
                                              Text('Could not leave room')));
                                }
                                return false;
                              }
                            }
                            return ok ?? false;
                          },
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            leading: _InitialsAvatar(text: name),
                            title: Text(name,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(id,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: PopupMenuButton<_RoomAction>(
                              tooltip: 'More',
                              onSelected: (a) =>
                                  _onAction(a, id: id, name: name),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: _RoomAction.copyId,
                                    child: _MenuRow(
                                        icon: Icons.copy_rounded,
                                        label: 'Copy ID')),
                                PopupMenuItem(
                                    value: _RoomAction.shareCode,
                                    child: _MenuRow(
                                        icon: Icons.share_rounded,
                                        label: 'Share')),
                              ],
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => RoomHomeScreen(
                                        roomId: id, roomName: name)),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _PrimaryFab(
        onCreate: () => _createSheet(context),
        onJoin: () => _joinSheet(context),
      ),
    );
  }

  // Actions menu handlers
  Future<void> _onAction(_RoomAction a,
      {required String id, required String name}) async {
    switch (a) {
      case _RoomAction.copyId:
        await Clipboard.setData(ClipboardData(text: id));
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Room ID copied')));
        }
        break;
      case _RoomAction.shareCode:
        // Plug in your share logic if you use share_plus. For now, copy to clipboard.
        await Clipboard.setData(ClipboardData(text: id));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Share "$name": ID copied')));
        }
        break;
    }
  }

  // Create / Join sheets
  Future<void> _createSheet(BuildContext context) async {
    final ctrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FormSheet(
        title: 'Create room',
        controller: ctrl,
        label: 'Room name',
        hint: 'e.g. Standup, Alpha',
        actionLabel: 'Create',
        validator: (v) => null,
        onSubmit: () async {
          final name = ctrl.text.trim().isEmpty ? 'My Room' : ctrl.text.trim();
          final id = await FirebaseSvc.I.createRoom(name);
          if (!mounted) return;
          Navigator.pop(context);
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => RoomHomeScreen(roomId: id, roomName: name)));
        },
      ),
    );
  }

  Future<void> _joinSheet(BuildContext context) async {
    final ctrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FormSheet(
        title: 'Join room',
        controller: ctrl,
        label: '6-character code',
        hint: 'ABC123',
        textCap: TextCapitalization.characters,
        maxLen: 6,
        actionLabel: 'Join',
        validator: (v) => (v == null || v.trim().length != 6)
            ? 'Enter the 6-character code'
            : null,
        onSubmit: () async {
          final code = ctrl.text.trim().toUpperCase();
          final id = await FirebaseSvc.I.joinRoomByCode(code);
          if (!mounted) return;
          Navigator.pop(context);
          if (id == null) {
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Room not found')));
          } else {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        RoomHomeScreen(roomId: id, roomName: 'Room')));
          }
        },
      ),
    );
  }
}

enum _RoomAction { copyId, shareCode }

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Icon(icon, size: 18),
      const SizedBox(width: 10),
      Text(label),
    ]);
  }
}

class _PrimaryFab extends StatelessWidget {
  const _PrimaryFab({required this.onCreate, required this.onJoin});
  final VoidCallback onCreate;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      builder: (context, controller, _) => FloatingActionButton.extended(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New'),
      ),
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.add_circle_outline_rounded),
          onPressed: onCreate,
          child: const Text('Create room'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.login_rounded),
          onPressed: onJoin,
          child: const Text('Join by code'),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.meeting_room_outlined,
                size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(title,
                style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final initials = text.trim().isEmpty
        ? 'R'
        : text
            .trim()
            .split(RegExp(r'\s+'))
            .map((w) => w[0])
            .take(2)
            .join()
            .toUpperCase();
    return CircleAvatar(child: Text(initials));
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground();
  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: Theme.of(context).colorScheme.error.withOpacity(.10),
      child: Icon(Icons.logout_rounded,
          color: Theme.of(context).colorScheme.error),
    );
  }
}

class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      itemCount: 8,
      separatorBuilder: (_, __) => const Divider(height: 0),
      itemBuilder: (_, __) => const _SkeletonTile(),
    );
  }
}

class _SkeletonTile extends StatefulWidget {
  const _SkeletonTile();

  @override
  State<_SkeletonTile> createState() => _SkeletonTileState();
}

class _SkeletonTileState extends State<_SkeletonTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    final hi = Theme.of(context).colorScheme.surface;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value;
        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          leading: CircleAvatar(backgroundColor: Color.lerp(base, hi, t)),
          title: Container(
              height: 14,
              decoration: BoxDecoration(
                  color: Color.lerp(base, hi, t),
                  borderRadius: BorderRadius.circular(8))),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
                height: 12,
                decoration: BoxDecoration(
                    color: Color.lerp(base, hi, t),
                    borderRadius: BorderRadius.circular(8))),
          ),
        );
      },
    );
  }
}

class _FormSheet extends StatefulWidget {
  const _FormSheet({
    required this.title,
    required this.controller,
    required this.label,
    required this.hint,
    required this.actionLabel,
    required this.onSubmit,
    this.validator,
    this.textCap,
    this.maxLen,
  });

  final String title;
  final TextEditingController controller;
  final String label;
  final String hint;
  final String actionLabel;
  final Future<void> Function() onSubmit;
  final String? Function(String?)? validator;
  final TextCapitalization? textCap;
  final int? maxLen;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _form = GlobalKey<FormState>();
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, view + 16),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(widget.title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: widget.controller,
              textInputAction: TextInputAction.done,
              textCapitalization: widget.textCap ?? TextCapitalization.none,
              maxLength: widget.maxLen,
              decoration: InputDecoration(
                labelText: widget.label,
                hintText: widget.hint,
                counterText: '',
              ),
              validator: widget.validator,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(widget.actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await widget.onSubmit();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
