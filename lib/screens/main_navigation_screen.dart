import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_screen.dart';
import 'write_diary_screen.dart';
import 'profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  final GlobalKey<State<HomeScreen>> _homeScreenKey =
      GlobalKey<State<HomeScreen>>();
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    // 使用 Firebase Auth 获取当前用户
    final user = FirebaseAuth.instance.currentUser;
    setState(() {
      _currentUserId = user?.uid;
    });
  }

  List<Widget> get _screens => [
        HomeScreen(key: _homeScreenKey),
        WriteDiaryScreen(
          userId: _currentUserId,
          onEntrySaved: () {
            // Refresh the home screen when an entry is saved
            (_homeScreenKey.currentState as dynamic)?.loadEntries();
            // 同时刷新评论
            (_homeScreenKey.currentState as dynamic)?.loadRecentComments();
          },
          onNavigateToHome: () {
            // Navigate to home tab (index 0)
            setState(() {
              _currentIndex = 0;
            });
            // 刷新日记列表和评论
            (_homeScreenKey.currentState as dynamic)?.loadEntries();
          },
        ),
        const ProfileScreen(),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });

          // 如果切换到主页，刷新评论
          if (index == 0) {
            (_homeScreenKey.currentState as dynamic)?.loadRecentComments();
          }
        },
        selectedItemColor: Theme.of(context).primaryColor,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.edit),
            label: 'Write',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
