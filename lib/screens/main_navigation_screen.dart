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
            // The StreamBuilder in HomeScreen will automatically update
            // Navigate to home tab to show the new entry
            setState(() {
              _currentIndex = 0;
            });
          },
          onNavigateToHome: () {
            // Navigate to home tab (index 0)
            setState(() {
              _currentIndex = 0;
            });
            // The StreamBuilder will automatically show updates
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

          // The StreamBuilder in HomeScreen will automatically update
          // No manual refresh needed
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
