import 'dart:io';
import 'package:diary_app/services/auth_service.dart';
import 'package:diary_app/services/image_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/diary_entry.dart';
import '../services/diary_service.dart';

class WriteDiaryScreen extends StatefulWidget {
  final VoidCallback? onEntrySaved;
  final VoidCallback? onNavigateToHome;
  final String? userId;
  final DiaryEntry? entryToEdit; // 用于编辑现有日记

  const WriteDiaryScreen({
    super.key,
    this.onEntrySaved,
    this.onNavigateToHome,
    this.userId,
    this.entryToEdit,
  });

  @override
  State<WriteDiaryScreen> createState() => _WriteDiaryScreenState();
}

class _WriteDiaryScreenState extends State<WriteDiaryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _diaryService = DiaryService();
  final _authService = AuthService();
  final _imageService = ImageService();

  DateTime _selectedDate = DateTime.now();
  String _selectedMood = 'Happy';
  bool _isSaving = false;
  bool _isShared = false; // 是否存储在共享组

  // NEW: multiple images
  final List<File> _newImages = []; // images picked in this session
  List<String> _keptImageUrls = <String>[]; // existing images kept (edit mode)

  final List<String> _moods = const [
    'Happy',
    'Sad',
    'Angry',
    'Excited',
    'Anxious',
    'Grateful',
  ];

  bool get _isEdit => widget.entryToEdit != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      final e = widget.entryToEdit!;
      _titleController.text = e.title ?? '';
      _contentController.text = e.content;
      _selectedDate = e.date;
      _selectedMood = e.mood;
      _isShared = e.isShared;
      _keptImageUrls = List<String>.from(e.imageUrls); // preload existing urls
      _newImages.clear(); // ensure fresh session images
    } else {
      _keptImageUrls = [];
      _newImages.clear();
    }
  }

  // If parent reuses this screen and switches edit<->create, keep state correct
  @override
  void didUpdateWidget(covariant WriteDiaryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entryToEdit?.id != widget.entryToEdit?.id) {
      if (_isEdit) {
        final e = widget.entryToEdit!;
        _titleController.text = e.title ?? '';
        _contentController.text = e.content;
        _selectedDate = e.date;
        _selectedMood = e.mood;
        _isShared = e.isShared;
        setState(() {
          _keptImageUrls = List<String>.from(e.imageUrls);
          _newImages.clear();
        });
      } else {
        _resetForm(keepDate: true);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Color _getMoodColor(String mood) {
    switch (mood.toLowerCase()) {
      case 'happy':
        return Colors.green;
      case 'sad':
        return Colors.blue;
      case 'angry':
        return Colors.red;
      case 'excited':
        return Colors.orange;
      case 'anxious':
        return Colors.purple;
      case 'grateful':
        return Colors.indigo;
      default:
        return Colors.grey;
    }
  }

  void _resetForm({bool keepDate = false}) {
    setState(() {
      if (!keepDate) _selectedDate = DateTime.now();
      _titleController.clear();
      _contentController.clear();
      _selectedMood = 'Happy';
      _isShared = false;
      _newImages.clear();
      _keptImageUrls = [];
    });
  }

  // ---- Image picking ----

  Future<void> _pickFromGallery() async {
    final image = await _imageService.pickImage();
    if (image != null) {
      setState(() {
        _newImages.add(image);
      });
    }
  }

  Future<void> _takePhoto() async {
    final image = await _imageService.takePhoto();
    if (image != null) {
      setState(() {
        _newImages.add(image);
      });
    }
  }

  void _removeKeptUrl(String url) {
    setState(() {
      _keptImageUrls.remove(url);
    });
  }

  void _removeNewFile(File f) {
    setState(() {
      _newImages.remove(f);
    });
  }

  // ---- Save ----

  Future<void> _saveEntry() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final userId = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please log in to write a diary entry'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (_isEdit) {
        final authorDisplayName =
            await _authService.getCurrentUserDisplayName();
        final updated = widget.entryToEdit!.copyWith(
          date: _selectedDate,
          title: _titleController.text.trim().isEmpty
              ? null
              : _titleController.text.trim(),
          content: _contentController.text.trim(),
          mood: _selectedMood,
          authorDisplayName: authorDisplayName,
          isShared: _isShared,
          imageUrls: _keptImageUrls, // service will merge with new uploads
        );

        await _diaryService.updateEntry(
          updated,
          _newImages,
          _keptImageUrls,
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Diary entry updated successfully!')),
        );
        widget.onEntrySaved?.call();
        Navigator.pop(context, true);
      } else {
        final authorDisplayName =
            await _authService.getCurrentUserDisplayName();
        final entryId = DateTime.now().millisecondsSinceEpoch.toString();

        final entry = DiaryEntry(
          id: entryId,
          date: _selectedDate,
          title: _titleController.text.trim().isEmpty
              ? null
              : _titleController.text.trim(),
          content: _contentController.text.trim(),
          mood: _selectedMood,
          authorId: userId,
          authorDisplayName: authorDisplayName,
          isShared: _isShared,
          imageUrls: const [], // service will fill with uploads
        );

        // Snapshot then clear local list to prevent accidental reuse
        final imagesToUpload = List<File>.from(_newImages);
        _newImages.clear();

        await _diaryService.addEntry(entry, imagesToUpload);

        if (!mounted) return;
        _resetForm(keepDate: true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Diary entry saved successfully!')),
        );
        widget.onEntrySaved?.call();
        widget.onNavigateToHome?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving entry: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ---- UI ----

  Widget _buildImageGrid() {
    // We show kept URLs first (to preserve stable positions), then new files.
    final kept = _keptImageUrls
        .map<Widget>((u) => _ImageTile.network(
              url: u,
              onRemove: () => _removeKeptUrl(u),
            ))
        .toList();

    final added = _newImages
        .map<Widget>((f) => _ImageTile.file(
              file: f,
              onRemove: () => _removeNewFile(f),
            ))
        .toList();

    final tiles = [...kept, ...added];

    if (tiles.isEmpty) {
      return const SizedBox.shrink();
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tiles.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 16 / 9, // 👈 all tiles same size (pick 1.0 for squares)
      ),
      itemBuilder: (_, i) => tiles[i],
    );
  }

  @override
  Widget build(BuildContext context) {
    final userId = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? 'Edit Diary' : 'Write Diary'),
          centerTitle: true,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text('Please log in to write a diary entry',
                  style: TextStyle(fontSize: 18, color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Diary' : 'Write Diary'),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Date
            Card(
              child: ListTile(
                leading: const Icon(Icons.calendar_today),
                title: const Text('Date'),
                subtitle: Text(
                  DateFormat('EEEE, MMMM dd, yyyy').format(_selectedDate),
                ),
                onTap: _selectDate,
                trailing: const Icon(Icons.arrow_drop_down),
              ),
            ),

            const SizedBox(height: 16),

            // Title
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Give your entry a title',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.title),
              ),
            ),

            const SizedBox(height: 16),

            // Mood
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mood',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _moods.map((mood) {
                        final isSelected = mood == _selectedMood;
                        final moodColor = _getMoodColor(mood);
                        return ChoiceChip(
                          label: Text(mood),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _selectedMood = mood);
                            }
                          },
                          selectedColor: moodColor.withOpacity(0.2),
                          backgroundColor: moodColor.withOpacity(0.1),
                          side: BorderSide(
                            color: isSelected
                                ? moodColor
                                : moodColor.withOpacity(0.3),
                            width: isSelected ? 2 : 1,
                          ),
                          labelStyle: TextStyle(
                            color: isSelected
                                ? moodColor
                                : moodColor.withOpacity(0.8),
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Storage Location
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Storage Location',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<bool>(
                            title: const Text('Personal'),
                            subtitle: const Text('Only you can see this entry'),
                            value: false,
                            groupValue: _isShared,
                            onChanged: (value) =>
                                setState(() => _isShared = value!),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<bool>(
                            title: const Text('Shared'),
                            subtitle:
                                const Text('Visible to your bound partner'),
                            value: true,
                            groupValue: _isShared,
                            onChanged: (value) =>
                                setState(() => _isShared = value!),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Images
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Images',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickFromGallery,
                            icon: const Icon(Icons.photo_library),
                            label: const Text('From Gallery'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _takePhoto,
                            icon: const Icon(Icons.camera_alt),
                            label: const Text('Take Photo'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildImageGrid(),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Content
            TextFormField(
              controller: _contentController,
              decoration: const InputDecoration(
                labelText: 'What happened today?',
                hintText: 'Write about your day, thoughts, feelings...',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              maxLines: 8,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please write something about your day';
                }
                return null;
              },
            ),

            const SizedBox(height: 24),

            // Save
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveEntry,
                child: _isSaving
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text('Saving...'),
                        ],
                      )
                    : Text(_isEdit ? 'Update Entry' : 'Save Entry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small reusable tile for image preview with a remove button.
class _ImageTile extends StatelessWidget {
  final VoidCallback onRemove;
  final File? file;
  final String? url;

  const _ImageTile._({required this.onRemove, this.file, this.url});

  factory _ImageTile.file(
          {required File file, required VoidCallback onRemove}) =>
      _ImageTile._(file: file, onRemove: onRemove);

  factory _ImageTile.network(
          {required String url, required VoidCallback onRemove}) =>
      _ImageTile._(url: url, onRemove: onRemove);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.expand, // 👈 fill the grid cell exactly
        children: [
          if (file != null)
            Image.file(file!, fit: BoxFit.cover)
          else
            Image.network(
              url!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: Colors.grey[200],
                child: const Center(child: Icon(Icons.error, color: Colors.red, size: 40)),
              ),
              loadingBuilder: (_, child, evt) =>
                  evt == null ? child : const Center(child: CircularProgressIndicator()),
            ),

          // draw border on top so it doesn't influence size
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!, width: 1),
                borderRadius: radius,
              ),
            ),
          ),

          Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
