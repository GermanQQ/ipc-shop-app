import 'package:material_ui/material_ui.dart';
import 'package:ipc_bridge/ipc_bridge.dart';

import '../../theme.dart';

/// Журнал IPC у вигляді чату з Auth:
/// наші виклики праворуч, події ззовні ліворуч, зміна сесії по центру, помилки червоні.
class ChatLog extends StatelessWidget {
  const ChatLog({super.key, required this.log});

  final IpcLog log;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(children: [
                Icon(Icons.chat_rounded, size: 18, color: ShopColors.violet),
                SizedBox(width: 6),
                Text('Розмова з $authName', style: TextStyle(fontWeight: FontWeight.w700, color: ShopColors.violet)),
              ]),
            ),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: log,
                builder: (context, entries, _) => entries.isEmpty
                    ? Center(child: Text('Ще нічого не надіслано', style: TextStyle(color: Colors.grey.shade500)))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                        itemCount: entries.length,
                        itemBuilder: (_, i) => _Bubble(entries[i]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.entry);

  final IpcLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final (alignment, background, foreground, icon) = switch (entry.kind) {
      IpcLogKind.outgoing => (Alignment.centerRight, ShopColors.violet, Colors.white, '✔'),
      IpcLogKind.incoming => (Alignment.centerLeft, const Color(0xFFEDEBF7), Colors.black87, '⬅'),
      IpcLogKind.state => (Alignment.center, const Color(0xFFE3FAF1), Colors.black87, '●'),
      IpcLogKind.error => (Alignment.centerRight, const Color(0xFFFFE3E3), Colors.black87, '✖'),
    };
    final tailLeft = entry.kind == IpcLogKind.incoming;
    final tailRight = entry.kind == IpcLogKind.outgoing || entry.kind == IpcLogKind.error;

    return Align(
      alignment: alignment,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(tailLeft ? 4 : 16),
            bottomRight: Radius.circular(tailRight ? 4 : 16),
          ),
        ),
        child: Text('${entry.clock}  $icon ${entry.text}', style: TextStyle(fontSize: 12, color: foreground)),
      ),
    );
  }
}
