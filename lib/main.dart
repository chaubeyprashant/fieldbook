import 'dart:async';
import 'package:flutter/material.dart';
import 'store.dart';

const pine = Color(0xff125747);
const paper = Color(0xfff6f7f2);
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fieldbook',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: pine,
          primary: pine,
          surface: paper,
        ),
        scaffoldBackgroundColor: paper,
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      home: const Journal(),
    ),
  );
}

class Journal extends StatefulWidget {
  const Journal({super.key});
  @override
  State<Journal> createState() => _JournalState();
}

class _JournalState extends State<Journal> {
  VisitStore? store;
  List<Visit>? rows;
  bool busy = false, failed = false, again = false;
  late final Timer timer;
  late final AppLifecycleListener lifecycle;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 10), (_) => refresh());
    lifecycle = AppLifecycleListener(onResume: refresh);
  }

  @override
  void dispose() {
    timer.cancel();
    lifecycle.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (busy) {
      again = true;
      return;
    }
    busy = true;
    try {
      final db = store ??= await VisitStore.open();
      final local = await db.today();
      if (mounted) {
        setState(() {
          rows = local;
          failed = false;
        });
      }
      await db.sync();
      final updated = await db.today();
      if (mounted) setState(() => rows = updated);
    } on Exception {
      if (mounted) setState(() => failed = true);
    } finally {
      busy = false;
      if (again && mounted) {
        again = false;
        refresh();
      }
    }
  }

  Future<void> add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => Entry(store!)),
    );
    if (saved == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final visits = rows ?? [];
    final pending = visits.where((v) => v['synced'] == 0).length;
    final date = MaterialLocalizations.of(
      context,
    ).formatFullDate(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.menu_book_rounded, color: pine),
            SizedBox(width: 10),
            Text(
              'Fieldbook',
              style: TextStyle(color: pine, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: 'Retry sync',
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: pine,
              borderRadius: BorderRadius.circular(24),
            ),
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white, fontSize: 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(date),
                  const SizedBox(height: 12),
                  Text(
                    "Today’s visits · ${rows == null ? '–' : visits.length}",
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    pending > 0
                        ? '$pending waiting to sync · Saved on phone'
                        : visits.isEmpty
                        ? 'Visits save even when offline'
                        : 'All synced',
                    style: const TextStyle(color: Color(0xffccf5bc)),
                  ),
                ],
              ),
            ),
          ),
          if (failed)
            TextButton(
              onPressed: refresh,
              child: const Text('Couldn’t refresh visits. Tap to retry.'),
            ),
          Expanded(
            child: rows == null
                ? Center(
                    child: failed ? null : const CircularProgressIndicator(),
                  )
                : visits.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.storefront_outlined, size: 60, color: pine),
                        SizedBox(height: 14),
                        Text(
                          'No visits yet today',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text('Log your first stop below.'),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: visits.length,
                    itemBuilder: (_, i) => VisitCard(visits[i]),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: store == null ? null : add,
          icon: const Icon(Icons.add),
          label: const Text('Log visit'),
        ),
      ),
    );
  }
}

class VisitCard extends StatelessWidget {
  final Visit visit;
  const VisitCard(this.visit, {super.key});
  @override
  Widget build(BuildContext context) {
    final synced = visit['synced'] == 1;
    final time = TimeOfDay.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(visit['created'] as int),
    ).format(context);
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${visit['shop']}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(time),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${visit['outcome']}',
              style: const TextStyle(fontWeight: FontWeight.w600, color: pine),
            ),
            if (visit['note'] != '')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('${visit['note']}'),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  synced ? Icons.cloud_done_outlined : Icons.schedule,
                  size: 18,
                  color: synced ? pine : Colors.orange.shade900,
                ),
                const SizedBox(width: 6),
                Text(synced ? 'Synced' : 'Pending · Saved on phone'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class Entry extends StatefulWidget {
  final VisitStore store;
  const Entry(this.store, {super.key});
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  final form = GlobalKey<FormState>();
  String shop = '', note = '', outcome = '';
  bool saving = false;
  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      await widget.store.save(shop.trim(), outcome, note.trim());
      if (mounted) Navigator.pop(context, true);
    } on Exception {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Couldn’t save on this phone. Please retry.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Log visit')),
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Shop name'),
                textCapitalization: TextCapitalization.words,
                onChanged: (v) => shop = v,
                validator: (v) =>
                    v!.trim().isEmpty ? 'Enter a shop name' : null,
              ),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Outcome'),
                items: [
                  for (final label in [
                    'Order placed',
                    'Follow up',
                    'No order',
                    'Shop closed',
                  ])
                    DropdownMenuItem(value: label, child: Text(label)),
                ],
                onChanged: (v) => outcome = v!,
                validator: (v) => v == null ? 'Choose an outcome' : null,
              ),
              const SizedBox(height: 24),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  alignLabelWithHint: true,
                ),
                minLines: 4,
                maxLines: 8,
                onChanged: (v) => note = v,
              ),
              const SizedBox(height: 30),
              FilledButton(
                onPressed: saving ? null : save,
                child: Text(saving ? 'Saving…' : 'Save visit'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Saved on this phone first. Sync retries automatically.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
