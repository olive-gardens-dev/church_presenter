import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'simple_control_screen.dart';
import 'bible_browser_screen.dart';
import 'songs_browser_screen.dart'; // 🚨 Added Song Screen

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const SimpleControlScreen(),
    const BibleBrowserScreen(),
    const SongsBrowserScreen(), // 🚨 Wired up
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: const Color(0xFF111111),
        selectedItemColor: const Color(0xFF007AFF),
        unselectedItemColor: Colors.white38,
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.play_circle_fill), label: 'Live'),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.book_fill), label: 'Bible'),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.music_note_list), label: 'Songs'),
        ],
      ),
    );
  }
}