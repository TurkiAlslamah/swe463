import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../providers/reports_provider.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/campus_map.dart';

/// Frame 09 - New Report for a found or lost item (F1, F2).
///
/// Form -> validation -> ReportsProvider -> Supabase -> "Report posted".
/// Posting also starts the smart match in the database (F6).
class NewReportScreen extends StatefulWidget {
  const NewReportScreen({super.key});

  /// Message shown when the phone blocks the camera or the photo library.
  static String accessDeniedMessage(ImageSource source) =>
      source == ImageSource.camera
          ? 'Laqait is not allowed to use the camera. Allow camera access '
              'for Laqait in your phone settings, or choose a photo from '
              'the gallery.'
          : 'Laqait is not allowed to open your photos. Allow photo access '
              'for Laqait in your phone settings, then try again.';

  @override
  State<NewReportScreen> createState() => _NewReportScreenState();
}

class _NewReportScreenState extends State<NewReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _item = TextEditingController();
  final _description = TextEditingController();

  ReportType _type = ReportType.found;
  String? _category;
  String? _buildingId;
  XFile? _photo;
  Uint8List? _photoBytes;
  DateTime _when = DateTime.now();
  bool _submitted = false;
  Report? _posted;

  @override
  void dispose() {
    _item.dispose();
    _description.dispose();
    super.dispose();
  }

  /// A photo is required for found items and optional for lost items.
  bool get _photoMissing => _type == ReportType.found && _photo == null;

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true, // cover the bottom navigation bar too
      showDragHandle: true,
      builder: (_) => const _PhotoSourceSheet(),
    );
    if (source == null || !mounted) return;
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1600,
      );
      if (file == null) return; // the user closed the camera or gallery
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = file;
        _photoBytes = bytes;
      });
    } on PlatformException catch (e) {
      if (e.code.contains('access_denied')) {
        _showAccessDenied(source);
      } else {
        _showMessage(source == ImageSource.camera
            ? 'Could not open the camera. Try the gallery instead.'
            : 'Could not open the photo library');
      }
    } catch (_) {
      _showMessage('Could not add the photo. Try again.');
    }
  }

  /// Camera or photos blocked in the phone settings (permission denied).
  void _showAccessDenied(ImageSource source) {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.no_photography_outlined),
        title: Text(source == ImageSource.camera
            ? 'Camera access is off'
            : 'Photo access is off'),
        content: Text(NewReportScreen.accessDeniedMessage(source)),
        actions: [
          if (source == ImageSource.camera)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _addPhoto();
              },
              child: const Text('Use gallery'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _removePhoto() => setState(() {
        _photo = null;
        _photoBytes = null;
      });

  Future<void> _pickBuilding() async {
    final id = await context.push<String>('/map-picker');
    if (id == null || !mounted) return;
    setState(() => _buildingId = id);
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 60)),
      lastDate: now,
      initialDate: _when.isAfter(now) ? now : _when,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (!mounted) return;
    final t = time ?? TimeOfDay.fromDateTime(_when);
    var picked = DateTime(date.year, date.month, date.day, t.hour, t.minute);
    if (picked.isAfter(now)) picked = now; // cannot be in the future
    setState(() => _when = picked);
  }

  Future<void> _post() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    final formOk = _formKey.currentState!.validate();
    if (!formOk || _photoMissing || _category == null || _buildingId == null) {
      _showMessage('Fill in the fields marked in red');
      return;
    }

    final reports = context.read<ReportsProvider>();
    final draft = Report(
      id: '', // the database gives the real id
      type: _type,
      title: _item.text.trim(),
      description: _description.text.trim(),
      category: _category!,
      buildingId: _buildingId!,
      occurredAt: _when,
      status: ReportStatus.active,
      ownerId: context.read<AuthProvider>().user?.id ?? '',
    );

    try {
      final saved = await reports.addReport(draft, photo: _photo);
      if (!mounted) return;
      setState(() => _posted = saved);
    } catch (e) {
      _showMessage(ReportService.describe(e));
    }
  }

  void _reset() {
    _item.clear();
    _description.clear();
    setState(() {
      _type = ReportType.found;
      _category = null;
      _buildingId = null;
      _photo = null;
      _photoBytes = null;
      _when = DateTime.now();
      _submitted = false;
      _posted = null;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final posted = _posted;
    if (posted != null) {
      return _PostedView(
        report: posted,
        onView: () {
          _reset();
          context.push('/reports/${posted.id}');
        },
        onAnother: _reset,
      );
    }

    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final provider = context.watch<ReportsProvider>();
    final posting = provider.isPosting;
    final photoError = _submitted && _photoMissing;
    final categoryError = _submitted && _category == null;
    final buildingError = _submitted && _buildingId == null;
    final found = _type == ReportType.found;

    return Scaffold(
      appBar: AppBar(title: const Text('New report')),
      body: AbsorbPointer(
        absorbing: posting,
        child: Form(
          key: _formKey,
          autovalidateMode: _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          // A Column (not ListView): error rows appear between the fields,
          // and the text fields must keep their state when that happens.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<ReportType>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ReportType.lost,
                      label: Text('I lost something'),
                    ),
                    ButtonSegment(
                      value: ReportType.found,
                      label: Text('I found something'),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                if (provider.isOffline)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _Notice(
                      icon: Icons.cloud_off,
                      text: 'You seem to be offline. Posting needs a '
                          'connection.',
                      color: colors.textError,
                      background: colors.errorSubtle,
                    ),
                  ),
                const SizedBox(height: 16),
                _PhotoBox(
                  bytes: _photoBytes,
                  hasError: photoError,
                  optional: !found,
                  onAdd: _addPhoto,
                  onRemove: _removePhoto,
                ),
                if (photoError)
                  _FieldError(found
                      ? 'Found items need a photo so the owner can recognise them'
                      : 'Add a photo'),
                const SizedBox(height: 18),
                const _Label('Item'),
                TextFormField(
                  key: const ValueKey('item'),
                  controller: _item,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Black AirPods case',
                    prefixIcon: Icon(Icons.sell_outlined),
                  ),
                  validator: (v) {
                    final value = v?.trim() ?? '';
                    if (value.isEmpty) return 'Enter the item name';
                    if (value.length < 3) return 'Use at least 3 characters';
                    return null;
                  },
                ),
                const _Label('Category'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in ReportService.categories)
                      ChoiceChip(
                        label: Text(c),
                        selected: _category == c,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                  ],
                ),
                if (categoryError) const _FieldError('Pick a category'),
                const SizedBox(height: 8),
                const _Label('Where'),
                Row(
                  children: [
                    Expanded(
                      child: _TapField(
                        icon: Icons.location_on_outlined,
                        text: _buildingId == null
                            ? 'Pick the building on the campus map'
                            : ReportService.buildingLabel(_buildingId!),
                        placeholder: _buildingId == null,
                        hasError: buildingError,
                        onTap: _pickBuilding,
                      ),
                    ),
                    if (_buildingId != null) ...[
                      const SizedBox(width: 10),
                      _MapThumb(buildingId: _buildingId!, onTap: _pickBuilding),
                    ],
                  ],
                ),
                if (buildingError) const _FieldError('Pick a building'),
                const SizedBox(height: 8),
                _Label(
                    found ? 'When did you find it?' : 'When did you lose it?'),
                _TapField(
                  icon: Icons.calendar_today_outlined,
                  text: DateFormat('EEE, MMM d · h:mm a').format(_when),
                  onTap: _pickDateTime,
                ),
                const SizedBox(height: 8),
                const _Label('Description (optional)'),
                TextFormField(
                  key: const ValueKey('description'),
                  controller: _description,
                  maxLines: 3,
                  maxLength: 300,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: found
                        ? 'Where exactly you found it, where you left it'
                        : 'Colour, brand, marks, what is inside',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: colors.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.join_inner, size: 16, color: colors.textAccent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        "We'll start looking for matches right away",
                        style: text.bodySmall
                            ?.copyWith(color: colors.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: posting ? null : _post,
                    child: posting
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: colors.onBrand),
                          )
                        : const Text('Post report'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.labelLarge),
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.error)),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}

/// A read-only field that opens a picker (building, date).
class _TapField extends StatelessWidget {
  const _TapField({
    required this.icon,
    required this.text,
    required this.onTap,
    this.placeholder = false,
    this.hasError = false,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final bool placeholder;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: hasError ? scheme.error : colors.borderStrong,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              Icon(icon, color: colors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: placeholder
                          ? colors.textTertiary
                          : colors.textPrimary),
                ),
              ),
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small campus map with the chosen building, next to the Where field.
class _MapThumb extends StatelessWidget {
  const _MapThumb({required this.buildingId, required this.onTap});

  final String buildingId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.borderStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: CampusMap(
          focusBuildingId: buildingId,
          zoom: 1.2,
          interactive: false,
          showAttribution: false,
          highlights: {buildingId: MapHighlight.brand},
        ),
      ),
    );
  }
}

/// Photo area: a big "Add a photo" box, or the photo with Change / Remove.
class _PhotoBox extends StatelessWidget {
  const _PhotoBox({
    required this.bytes,
    required this.hasError,
    required this.optional,
    required this.onAdd,
    required this.onRemove,
  });

  final Uint8List? bytes;
  final bool hasError;
  final bool optional;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final image = bytes;

    if (image != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 190,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(image, fit: BoxFit.cover),
              Positioned(
                right: 10,
                bottom: 10,
                child: Row(
                  children: [
                    _PhotoAction(
                        icon: Icons.photo_camera_outlined,
                        label: 'Change',
                        onTap: onAdd),
                    const SizedBox(width: 8),
                    _PhotoAction(
                        icon: Icons.delete_outline,
                        label: 'Remove',
                        onTap: onRemove),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      color: colors.surfaceMuted,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: hasError ? scheme.error : colors.borderStrong,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onAdd,
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 150,
          width: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: colors.surface,
                child: Icon(Icons.add_a_photo_outlined, color: colors.brand),
              ),
              const SizedBox(height: 10),
              Text(optional ? 'Add a photo (optional)' : 'Add a photo',
                  style: text.titleMedium),
              Text('Take one now or choose from your gallery',
                  style: text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoAction extends StatelessWidget {
  const _PhotoAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Frame 24 - "Add a photo": camera or gallery.
class _PhotoSourceSheet extends StatelessWidget {
  const _PhotoSourceSheet();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    Widget tile({
      required IconData icon,
      required String title,
      required String subtitle,
      required ImageSource source,
      required bool primary,
    }) {
      final fg = primary ? colors.onBrand : colors.textPrimary;
      return Expanded(
        child: Material(
          color: primary ? colors.brand : colors.surfaceMuted,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => Navigator.pop(context, source),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: primary
                        ? colors.onBrand.withValues(alpha: 0.2)
                        : colors.surface,
                    child: Icon(icon, color: primary ? fg : colors.brand),
                  ),
                  const SizedBox(height: 18),
                  Text(title, style: text.titleMedium?.copyWith(color: fg)),
                  Text(subtitle,
                      style: text.bodySmall
                          ?.copyWith(color: fg.withValues(alpha: 0.8))),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add a photo', style: text.headlineMedium),
            const SizedBox(height: 4),
            Text('Clear photos help the owner recognise the item.',
                style: text.bodyMedium?.copyWith(color: colors.textSecondary)),
            const SizedBox(height: 18),
            Row(
              children: [
                tile(
                  icon: Icons.photo_camera_outlined,
                  title: 'Take a photo',
                  subtitle: 'Use the camera',
                  source: ImageSource.camera,
                  primary: true,
                ),
                const SizedBox(width: 12),
                tile(
                  icon: Icons.photo_library_outlined,
                  title: 'From gallery',
                  subtitle: 'Pick one photo',
                  source: ImageSource.gallery,
                  primary: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Frame 11 - Report posted.
class _PostedView extends StatelessWidget {
  const _PostedView({
    required this.report,
    required this.onView,
    required this.onAnother,
  });

  final Report report;
  final VoidCallback onView;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final found = report.type == ReportType.found;
    return Scaffold(
      appBar: AppBar(title: const Text('New report')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: colors.foundSubtle,
                child: Icon(Icons.check_rounded, size: 48, color: colors.found),
              ),
              const SizedBox(height: 20),
              Text('Report posted', style: text.headlineMedium),
              const SizedBox(height: 8),
              Text(
                found
                    ? 'Thank you! If someone reported losing a '
                        '${report.title.toLowerCase()}, they will be told '
                        'right away.'
                    : 'We will tell you as soon as someone finds something '
                        'like it.',
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onView,
                  child: const Text('View report'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onAnother,
                  child: const Text('Post another report'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
