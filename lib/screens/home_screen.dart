import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/diary_entry.dart';
import '../models/comment.dart';
import '../services/diary_service.dart';
import '../services/comment_service.dart';
import 'view_diary_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final DiaryService _diaryService = DiaryService();
  final CommentService _commentService = CommentService();

  DateTime? _selectedDate;
  int _selectedTabIndex = 0; // 0: All, 1: Personal, 2: Shared

  // ✅ 固定 entries 的流，避免在 build 里 new stream
  late final Stream<List<DiaryEntry>> _entriesStream;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _entriesStream = _diaryService.watchUserEntries();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      setState(() {
        _selectedTabIndex = _tabController.index;
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<DiaryEntry> _filteredEntries(List<DiaryEntry> entries) {
    List<DiaryEntry> filteredEntries = entries;

    // Filter by tab selection
    if (_selectedTabIndex == 1) {
      // Personal only
      filteredEntries = entries.where((entry) => !entry.isShared).toList();
    } else if (_selectedTabIndex == 2) {
      // Shared only
      filteredEntries = entries.where((entry) => entry.isShared).toList();
    }

    // Filter by date if selected
    if (_selectedDate != null) {
      filteredEntries = filteredEntries.where((entry) {
        return entry.date.year == _selectedDate!.year &&
            entry.date.month == _selectedDate!.month &&
            entry.date.day == _selectedDate!.day;
      }).toList();
    }

    return filteredEntries;
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _clearDateFilter() => setState(() => _selectedDate = null);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Diary'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // 标签页
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(20),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.grey[600],
              labelStyle: const TextStyle(fontWeight: FontWeight.w600),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.normal),
              tabs: const [
                Tab(text: 'All'),
                Tab(text: 'Personal'),
                Tab(text: 'Shared'),
              ],
            ),
          ),

          // 日期筛选
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today, color: Colors.grey[600]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: _selectDate,
                        child: Text(
                          _selectedDate == null
                              ? 'Select a date to filter entries'
                              : DateFormat('EEEE, MMMM dd, yyyy')
                                  .format(_selectedDate!),
                          style:
                              Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: _selectedDate == null
                                        ? Colors.grey[600]
                                        : Colors.black87,
                                  ),
                        ),
                      ),
                    ),
                    if (_selectedDate != null)
                      IconButton(
                        onPressed: _clearDateFilter,
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear filter',
                      ),
                  ],
                ),
              ),
            ),
          ),

          // ✅ 用固定的 entries stream
          Expanded(
            child: StreamBuilder<List<DiaryEntry>>(
              stream: _entriesStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _buildError(snapshot.error);
                }

                final entries = _filteredEntries(snapshot.data ?? []);
                if (entries.isEmpty) return _buildEmptyState();

                return _buildEntriesListWithComments(entries);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(Object? error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
          const SizedBox(height: 16),
          Text('Error loading entries',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            error.toString(),
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => setState(() {}),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEntriesListWithComments(List<DiaryEntry> entries) {
    return RefreshIndicator(
      // ✅ 下拉只做个动效，真实数据靠流推送
      onRefresh: () async =>
          Future<void>.delayed(const Duration(milliseconds: 300)),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return _buildEntryCardWithComments(entry);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    String message;
    IconData icon;

    if (_selectedDate != null) {
      message = 'No entries found for this date';
      icon = Icons.calendar_today;
    } else {
      switch (_selectedTabIndex) {
        case 1:
          message = 'No personal diary entries yet';
          icon = Icons.person_outline;
          break;
        case 2:
          message = 'No shared diary entries yet';
          icon = Icons.share_outlined;
          break;
        default:
          message = 'No diary entries yet';
          icon = Icons.book_outlined;
      }
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            message,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedDate != null
                ? 'Try selecting a different date or clear the filter'
                : 'Tap the Write tab to create your first entry',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  Widget _buildEntryCardWithComments(DiaryEntry entry) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      child: InkWell(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) => ViewDiaryScreen(entry: entry)),
          );
          // ✅ 返回后无需刷新，流会自动推送
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (entry.title != null && entry.title!.trim().isNotEmpty)
                    Expanded(
                      child: Text(
                        entry.title!,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  else
                    const Expanded(child: SizedBox.shrink()),
                  const SizedBox(width: 12),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getMoodColor(entry.mood),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      entry.mood,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // 作者名称
              Row(
                children: [
                  Icon(Icons.person, size: 14, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    entry.authorDisplayName ?? 'Unknown',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // 🔹 Image thumbnails (supports multiple)
              if (entry.imageUrls.isNotEmpty) ...[
                _buildImageThumb(entry.imageUrls),
                const SizedBox(height: 8),
              ],

              Text(
                entry.content,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.grey[700]),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('MMM dd, yyyy').format(entry.date),
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.grey[600]),
                  ),
                  const Spacer(),
                  Icon(Icons.access_time, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('HH:mm').format(entry.date),
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.grey[600]),
                  ),
                ],
              ),

              // ✅ 评论：FutureBuilder -> StreamBuilder（实时）
              StreamBuilder<List<Comment>>(
                stream: _commentService.watchRecentCommentsForEntry(
                  diaryEntryId: entry.id,
                  limit: 2,
                ),
                builder: (context, commentSnap) {
                  if (commentSnap.connectionState == ConnectionState.waiting) {
                    return const SizedBox.shrink(); // 首帧不显示 loading，避免列表抖动
                  }
                  if (!commentSnap.hasData ||
                      (commentSnap.data ?? []).isEmpty) {
                    return const SizedBox.shrink();
                  }
                  final recentComments = commentSnap.data!; // 已按时间倒序且 limit=2

                  return Column(
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: recentComments
                              .map((c) => _buildCommentPreview(c, entry))
                              .toList(),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Image thumbnail helpers ----
  Widget _buildImageThumb(List<String> urls) {
    // show at most 4 thumbs; overlay "+N" on the last if there are more
    final show = urls.take(4).toList();
    final extra = urls.length - show.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        final availableWidth = constraints.maxWidth;

        // two columns, equal tiles
        final tileWidth = (availableWidth - spacing) / 2;
        final tileHeight = tileWidth * 9 / 16; // 16:9 tiles (tweak if you want)

        if (show.length == 1) {
          // single image = one tile with the same aspect as the grid tiles
          return SizedBox(
            height: tileHeight,
            child: _imageBox(
              child: Image.network(
                show.first,
                fit: BoxFit.cover,
                errorBuilder: _imgErr,
                loadingBuilder: _imgLoading,
              ),
            ),
          );
        }

        final rows = (show.length / 2).ceil();
        final totalHeight = rows * tileHeight + (rows - 1) * spacing;

        return SizedBox(
          height: totalHeight,
          child: GridView.builder(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: show.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: spacing,
              mainAxisSpacing: spacing,
              // match the computed tile size
              childAspectRatio: tileWidth / tileHeight,
            ),
            itemBuilder: (_, i) {
              final img = Image.network(
                show[i],
                fit: BoxFit.cover,
                errorBuilder: _imgErr,
                loadingBuilder: _imgLoading,
              );

              return Stack(
                children: [
                  _imageBox(child: img),
                  if (extra > 0 && i == show.length - 1)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '+$extra',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _imageBox({required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: child,
      ),
    );
  }

  Widget _imgErr(BuildContext _, Object __, StackTrace? ___) {
    return Container(
      color: Colors.grey[200],
      child: const Center(child: Icon(Icons.error, color: Colors.red, size: 32)),
    );
  }

  Widget _imgLoading(BuildContext _, Widget child, ImageChunkEvent? evt) {
    if (evt == null) return child;
    return Container(
      color: Colors.grey[200],
      child: const Center(child: CircularProgressIndicator()),
    );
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
      case 'calm':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  Widget _buildCommentPreview(Comment comment, DiaryEntry entry) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: Colors.grey[400]!.withOpacity(0.7),
            child: Text(
              (comment.authorDisplayName.isNotEmpty
                      ? comment.authorDisplayName[0]
                      : '?')
                  .toUpperCase(),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  comment.authorDisplayName,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                ),
                Text(
                  comment.content,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            DateFormat('HH:mm').format(comment.date),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[500],
                  fontSize: 10,
                ),
          ),
        ],
      ),
    );
  }
}
