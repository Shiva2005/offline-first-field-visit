import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/visit.dart';
import 'services/visit_store.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SharedPreferences.getInstance();
  runApp(const FieldVisitApp());
}

const _purple = Color(0xff4169e1);
const _deepPurple = Color(0xff2f4fa2);
const _ink = Color(0xff16133d);

class FieldVisitApp extends StatefulWidget {
  const FieldVisitApp({super.key});

  @override
  State<FieldVisitApp> createState() => _FieldVisitAppState();
}

class _FieldVisitAppState extends State<FieldVisitApp> {
  late final VisitStore store = VisitStore()..load();

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Field Visit',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: 'NotoSans',
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xfff8f7fc),
          colorScheme: ColorScheme.fromSeed(seedColor: _purple),
          appBarTheme: const AppBarTheme(
            backgroundColor: _deepPurple,
            foregroundColor: Colors.white,
            centerTitle: false,
            systemOverlayStyle: SystemUiOverlayStyle.light,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            hintStyle: const TextStyle(color: Color(0xff777493)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Color(0xffdcd8ee)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: _purple, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              textStyle:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        home: TodayScreen(store: store),
      );
}

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.store});
  final VisitStore store;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  StreamSubscription<VisitSyncEvent>? _syncEvents;
  VisitStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _listenForSyncEvents();
  }

  @override
  void didUpdateWidget(covariant TodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      _syncEvents?.cancel();
      _listenForSyncEvents();
    }
  }

  void _listenForSyncEvents() {
    _syncEvents = store.syncEvents.listen((event) {
      if (!mounted) return;
      final success = event.type == SyncEventType.success;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(success
              ? '${event.visit.shopName} synced successfully.'
              : 'Sync failed for ${event.visit.shopName}. You can retry.'),
          backgroundColor:
              success ? const Color(0xff15803d) : const Color(0xffb91c1c),
          behavior: SnackBarBehavior.floating,
        ));
    });
  }

  Future<void> _retrySync() async {
    final didStart = await store.retrySync();
    if (!didStart && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('No sync needed. All visits are up to date.'),
          behavior: SnackBarBehavior.floating,
        ));
    }
  }

  @override
  void dispose() {
    _syncEvents?.cancel();
    super.dispose();
  }

  void _openLogVisit() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LogVisitScreen(store: store)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          children: [
            _Header(onLogVisit: _openLogVisit),
            Expanded(
              child: AnimatedBuilder(
                animation: store,
                builder: (context, _) {
                  final today = store.visits
                      .where((visit) => DateUtils.isSameDay(
                            visit.createdAt,
                            DateTime.now(),
                          ))
                      .toList();
                  final counts = {
                    SyncStatus.synced: today
                        .where((v) => v.status == SyncStatus.synced)
                        .length,
                    SyncStatus.pending: today
                        .where((v) => v.status == SyncStatus.pending)
                        .length,
                    SyncStatus.failed: today
                        .where((v) => v.status == SyncStatus.failed)
                        .length,
                  };

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                        child: _DaySummary(visits: today, counts: counts),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Visits (Today)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      color: _ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                            if (store.syncing)
                              const SizedBox(
                                width: 19,
                                height: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _purple,
                                ),
                              )
                            else
                              IconButton(
                                tooltip: 'Retry sync',
                                onPressed: _retrySync,
                                icon: const Icon(
                                  Icons.sync_rounded,
                                  color: _deepPurple,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: today.isEmpty
                            ? const _EmptyVisits()
                            : Scrollbar(
                                thumbVisibility: true,
                                interactive: true,
                                child: ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 0, 16, 20),
                                  itemCount: today.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) => _VisitCard(
                                    visit: today[index],
                                    onRetry: () => unawaited(_retrySync()),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.onLogVisit});

  final VoidCallback onLogVisit;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(
            22, MediaQuery.paddingOf(context).top + 20, 22, 29),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              colors: [_deepPurple, _purple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.storefront_rounded,
                  color: Colors.white, size: 31),
            ),
            const SizedBox(width: 15),
            const Expanded(
              child: Text('Field Visit',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w600)),
            ),
            IconButton.filled(
              tooltip: 'Log Visit',
              onPressed: onLogVisit,
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _purple,
                fixedSize: const Size(48, 48),
              ),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      );
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.visits, required this.counts});
  final List<Visit> visits;
  final Map<SyncStatus, int> counts;

  @override
  Widget build(BuildContext context) {
    final synced = counts[SyncStatus.synced] ?? 0;
    final percent = visits.isEmpty ? 0.0 : synced / visits.length;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(19),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Today’s Visits',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(color: _ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                      child: Text('${visits.length} visits · $synced synced',
                          style: const TextStyle(
                              color: Color(0xff514d7a), fontSize: 15))),
                  Text('${(percent * 100).round()}%',
                      style: const TextStyle(
                          color: _ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 11),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                    value: percent,
                    minHeight: 10,
                    backgroundColor: const Color(0xffe6e2f2),
                    color: const Color(0xff22b34b)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            _CountCard(
                label: 'Synced',
                value: counts[SyncStatus.synced] ?? 0,
                color: const Color(0xff20b34b),
                icon: Icons.check_circle),
            const SizedBox(width: 9),
            _CountCard(
                label: 'Pending',
                value: counts[SyncStatus.pending] ?? 0,
                color: const Color(0xffff9700),
                icon: Icons.sync_rounded),
            const SizedBox(width: 9),
            _CountCard(
                label: 'Failed',
                value: counts[SyncStatus.failed] ?? 0,
                color: const Color(0xffed4248),
                icon: Icons.error),
          ],
        ),
      ],
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard(
      {required this.label,
      required this.value,
      required this.color,
      required this.icon});
  final String label;
  final int value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
              color: color.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(17)),
          child: Column(
            children: [
              Icon(icon, color: color, size: 25),
              const SizedBox(height: 5),
              Text('$value',
                  style: const TextStyle(
                      color: _ink, fontSize: 22, fontWeight: FontWeight.w600)),
              Text(label,
                  style: TextStyle(
                      color: color.withValues(alpha: .95),
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit, required this.onRetry});
  final Visit visit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final color = switch (visit.status) {
      SyncStatus.synced => const Color(0xff20ad49),
      SyncStatus.pending => const Color(0xffff9100),
      SyncStatus.failed => const Color(0xffe94048),
    };
    final icon = switch (visit.status) {
      SyncStatus.synced => Icons.check_circle,
      SyncStatus.pending => Icons.sync_rounded,
      SyncStatus.failed => Icons.error,
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xffe8eeff),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: _purple,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visit.shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 7,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _formatTime(visit.createdAt),
                          style: const TextStyle(
                            color: Color(0xff514d7a),
                            fontSize: 12,
                          ),
                        ),
                        _OutcomeChip(outcome: visit.outcome),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              SizedBox(
                width: 64,
                child: Column(
                  children: [
                    Icon(icon, color: color, size: 28),
                    Text(
                      _statusLabel(visit.status),
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (visit.status == SyncStatus.failed)
                      GestureDetector(
                        onTap: onRetry,
                        child: const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Text(
                            'Retry',
                            style: TextStyle(
                              color: _purple,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (visit.imagePath != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Image.file(
                File(visit.imagePath!),
                width: double.infinity,
                height: 150,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 80,
                  color: const Color(0xfff2f3f7),
                  alignment: Alignment.center,
                  child: const Text(
                    'Saved photo could not be loaded',
                    style: TextStyle(color: Color(0xff6d6988)),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyVisits extends StatelessWidget {
  const _EmptyVisits();
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                      color: Color(0xffe8eeff), shape: BoxShape.circle),
                  child: const Icon(Icons.storefront_rounded,
                      color: _purple, size: 25)),
              const SizedBox(height: 8),
              Text('No visits yet today',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: _ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text('Log a shop visit to start your day.',
                  style: TextStyle(color: Color(0xff6d6988), fontSize: 13),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key, required this.store});
  final VisitStore store;
  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  static const outcomes = [
    'Order Taken',
    'Follow Up',
    'Not Interested',
    'Shop Closed',
    'Other'
  ];
  final _formKey = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _note = TextEditingController();
  final _imagePicker = ImagePicker();
  String? _outcome;
  XFile? _image;
  bool _saving = false;

  @override
  void dispose() {
    _shop.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _chooseImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
                leading:
                    const Icon(Icons.photo_camera_outlined, color: _purple),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera)),
            ListTile(
                leading:
                    const Icon(Icons.photo_library_outlined, color: _purple),
                title: const Text('Choose From Library'),
                onTap: () => Navigator.pop(context, ImageSource.gallery)),
          ],
        ),
      ),
    );
    if (source == null) return;
    final image = await _imagePicker.pickImage(
        source: source, imageQuality: 82, maxWidth: 1800);
    if (image != null && mounted) setState(() => _image = image);
  }

  Future<void> _saveVisit() async {
    if (!_formKey.currentState!.validate() || _outcome == null || _saving)
      return;
    setState(() => _saving = true);
    try {
      final id = VisitStore.newVisitId();
      final savedImagePath = _image == null
          ? null
          : await widget.store.saveImageLocally(_image!.path, id);
      await widget.store.add(Visit(
        id: id,
        shopName: _shop.text.trim(),
        outcome: _outcome!,
        note: _note.text.trim(),
        createdAt: DateTime.now(),
        status: SyncStatus.pending,
        syncAttempts: 0,
        imagePath: savedImagePath,
      ));
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save visit: $error')));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: _deepPurple,
          title: const Center(
              child: Text('Log Visit',
                  style: TextStyle(fontWeight: FontWeight.w600))),
          leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back)),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                Expanded(
                  child: Scrollbar(
                    thumbVisibility: true,
                    interactive: true,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                      children: [
                        const _FieldLabel('Shop Name', required: true),
                        TextFormField(
                          controller: _shop,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.storefront_rounded,
                                  color: _deepPurple),
                              hintText: 'Enter shop name'),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Shop name is required'
                                  : null,
                        ),
                        const SizedBox(height: 22),
                        const _FieldLabel('Outcome', required: true),
                        DropdownButtonFormField<String>(
                          initialValue: _outcome,
                          decoration: const InputDecoration(
                              prefixIcon: Icon(
                                  Icons.check_circle_outline_rounded,
                                  color: _deepPurple),
                              hintText: 'Select outcome'),
                          items: outcomes
                              .map((outcome) => DropdownMenuItem(
                                    value: outcome,
                                    child: _OutcomeChip(outcome: outcome),
                                  ))
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _outcome = value),
                          validator: (value) =>
                              value == null ? 'Select an outcome' : null,
                        ),
                        const SizedBox(height: 22),
                        const _FieldLabel('Note'),
                        TextFormField(
                          controller: _note,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          minLines: 4,
                          maxLines: 6,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                              prefixIcon:
                                  Icon(Icons.notes_rounded, color: _deepPurple),
                              hintText: 'Add a note (optional)',
                              alignLabelWithHint: true),
                        ),
                        const SizedBox(height: 22),
                        const _FieldLabel('Image'),
                        OutlinedButton.icon(
                          onPressed: _chooseImage,
                          icon: Icon(
                              _image == null
                                  ? Icons.add_a_photo_outlined
                                  : Icons.check_circle_outline,
                              color: _purple),
                          label: Text(
                              _image == null
                                  ? 'Add Photo (Optional)'
                                  : 'Change Photo',
                              style: const TextStyle(color: _deepPurple)),
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15)),
                              side: const BorderSide(color: Color(0xffdcd8ee))),
                        ),
                        if (_image != null) ...[
                          const SizedBox(height: 12),
                          ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.file(File(_image!.path),
                                  height: 180, fit: BoxFit.cover)),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => setState(() => _image = null),
                              icon: const Icon(Icons.delete_outline_rounded),
                              label: const Text('Remove Photo'),
                              style: TextButton.styleFrom(
                                  foregroundColor: Colors.redAccent),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 10),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x120c0734),
                        blurRadius: 12,
                        offset: Offset(0, -3),
                      ),
                    ],
                  ),
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _saveVisit,
                    icon: _saving
                        ? const SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded),
                    label: Text(_saving ? 'Saving…' : 'Save Visit'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.required = false});
  final String text;
  final bool required;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: RichText(
          text: TextSpan(
            style: const TextStyle(
                color: _ink, fontSize: 15, fontWeight: FontWeight.w600),
            children: [
              TextSpan(text: text),
              if (required)
                const TextSpan(text: ' *', style: TextStyle(color: Colors.red))
            ],
          ),
        ),
      );
}

BoxDecoration _cardDecoration() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      boxShadow: const [
        BoxShadow(
            color: Color(0x120c0734), blurRadius: 14, offset: Offset(0, 4))
      ],
    );

String _statusLabel(SyncStatus status) => switch (status) {
      SyncStatus.synced => 'Synced',
      SyncStatus.pending => 'Pending',
      SyncStatus.failed => 'Failed',
    };

String _formatTime(DateTime dateTime) {
  final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
  final minute = dateTime.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${dateTime.hour < 12 ? 'AM' : 'PM'}';
}

class _OutcomeChip extends StatelessWidget {
  const _OutcomeChip({required this.outcome});

  final String outcome;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = _outcomeColors(outcome);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        outcome,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

(Color, Color) _outcomeColors(String outcome) => switch (outcome) {
      'Order Taken' => (const Color(0xffdcfce7), const Color(0xff15803d)),
      'Follow Up' => (const Color(0xfffef3c7), const Color(0xffb45309)),
      'Not Interested' => (const Color(0xfffee2e2), const Color(0xffb91c1c)),
      'Shop Closed' => (const Color(0xffdbeafe), const Color(0xff1d4ed8)),
      _ => (const Color(0xffede9fe), const Color(0xff6d28d9)),
    };
