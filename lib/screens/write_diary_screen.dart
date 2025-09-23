import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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

  DateTime _selectedDate = DateTime.now();
  String _selectedMood = 'Happy';
  bool _isSaving = false;

  final List<String> _moods = [
    'Happy',
    'Sad',
    'Angry',
    'Excited',
    'Anxious',
    'Grateful',
  ];

  @override
  void initState() {
    super.initState();
    // 如果是编辑模式，初始化数据
    if (widget.entryToEdit != null) {
      _titleController.text = widget.entryToEdit!.title ?? '';
      _contentController.text = widget.entryToEdit!.content;
      _selectedDate = widget.entryToEdit!.date;
      _selectedMood = widget.entryToEdit!.mood;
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

  Future<void> _saveEntry() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // 获取当前用户ID，如果widget.userId为null则从Firebase Auth获取
      final userId = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;

      // 检查用户是否已登录
      if (userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please log in to write a diary entry'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (widget.entryToEdit != null) {
        // 编辑模式：更新现有日记
        final authorDisplayName =
            await _diaryService.getCurrentUserDisplayName();
        final updatedEntry = widget.entryToEdit!.copyWith(
          date: _selectedDate,
          title: _titleController.text.trim().isEmpty
              ? null
              : _titleController.text.trim(),
          content: _contentController.text.trim(),
          mood: _selectedMood,
          authorDisplayName: authorDisplayName,
        );

        await _diaryService.updateEntry(updatedEntry);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Diary entry updated successfully!')),
          );

          // Notify parent to refresh the entries list
          widget.onEntrySaved?.call();

          // Navigate back to view screen
          Navigator.pop(context, true);
        }
      } else {
        // 新建模式：创建新日记
        final authorDisplayName =
            await _diaryService.getCurrentUserDisplayName();
        final entry = DiaryEntry(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          date: _selectedDate,
          title: _titleController.text.trim().isEmpty
              ? null
              : _titleController.text.trim(),
          content: _contentController.text.trim(),
          mood: _selectedMood,
          authorId: userId,
          authorDisplayName: authorDisplayName,
        );

        await _diaryService.addEntry(entry);

        if (mounted) {
          // Clear the form after successful save
          _titleController.clear();
          _contentController.clear();
          _selectedDate = DateTime.now();
          _selectedMood = 'Happy';

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Diary entry saved successfully!')),
          );

          // Notify parent to refresh the entries list
          widget.onEntrySaved?.call();

          // Navigate to home page
          widget.onNavigateToHome?.call();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving entry: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 检查用户是否已登录
    final userId = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return Scaffold(
        appBar: AppBar(
          title:
              Text(widget.entryToEdit != null ? 'Edit Diary' : 'Write Diary'),
          centerTitle: true,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline,
                size: 64,
                color: Colors.grey,
              ),
              SizedBox(height: 16),
              Text(
                'Please log in to write a diary entry',
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entryToEdit != null ? 'Edit Diary' : 'Write Diary'),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Date Selection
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

            // Title Input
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

            // Mood Selection
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'How are you feeling?',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _moods.map((mood) {
                        final isSelected = mood == _selectedMood;
                        return ChoiceChip(
                          label: Text(mood),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _selectedMood = mood;
                              });
                            }
                          },
                          selectedColor: Theme.of(context).primaryColor,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : null,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Content Input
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

            // Save Button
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
                    : Text(widget.entryToEdit != null
                        ? 'Update Entry'
                        : 'Save Entry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
