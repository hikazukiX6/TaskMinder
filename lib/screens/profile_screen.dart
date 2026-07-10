import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'login_screen.dart';
import '../services/pdf_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  // same streak logic as home screen — counts consecutive days backwards from today
  int calculateStreak(List<QueryDocumentSnapshot> tasks) {
    final completedDates = tasks
        .where((task) {
          final data = task.data() as Map<String, dynamic>;
          return data['isCompleted'] == true &&
              data.containsKey('completedAt') &&
              data['completedAt'] != null;
        })
        .map((task) {
          final data = task.data() as Map<String, dynamic>;
          final timestamp = data['completedAt'] as Timestamp;
          final date = timestamp.toDate();
          return DateTime(date.year, date.month, date.day);
        })
        .toSet()
        .toList();

    int streakDays = 0;
    final today = DateTime.now();
    DateTime checkDate = DateTime(today.year, today.month, today.day);

    while (completedDates.contains(checkDate)) {
      streakDays++;
      checkDate = checkDate.subtract(const Duration(days: 1));
    }

    return streakDays;
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F2FF),
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: const Text('Profile'),
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        // outer stream: user profile data (XP, level, username etc.)
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user!.uid)
            .snapshots(),
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final userData =
              userSnapshot.data?.data() as Map<String, dynamic>? ?? {};

          // fall back chain — display name > email prefix > 'User'
          final username =
              userData['username'] ?? user.email?.split('@')[0] ?? 'User';
          final email = userData['email'] ?? user.email ?? 'No email';
          final role = userData['role'] ?? 'user';
          final xp = userData['xp'] ?? 0;
          final level = userData['level'] ?? 1;
          final photoUrl = userData['photoUrl'] ?? '';

          return StreamBuilder<QuerySnapshot>(
            // inner stream: this user's tasks for the stats section
            stream: FirebaseFirestore.instance
                .collection('tasks')
                .where('userId', isEqualTo: user.uid)
                .snapshots(),
            builder: (context, taskSnapshot) {
              final tasks = taskSnapshot.data?.docs ?? [];

              final totalTasks = tasks.length;
              final completedTasks =
                  tasks.where((task) => task['isCompleted'] == true).length;
              final pendingTasks = totalTasks - completedTasks;

              // avoid divide by zero if no tasks
              final productivity = totalTasks == 0
                  ? 0
                  : ((completedTasks / totalTasks) * 100).round();

              final streakDays = calculateStreak(tasks);

              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // profile pic — shows photo if URL exists, otherwise default icon
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: Colors.deepPurple,
                      backgroundImage: photoUrl.isNotEmpty
                          ? NetworkImage(photoUrl)
                          : null,
                      child: photoUrl.isEmpty
                          ? const Icon(Icons.person, size: 52, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(height: 14),

                    Text(
                      username,
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),

                    Text(email, style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 8),

                    // role badge — shows 'user' or 'admin'
                    Chip(
                      label: Text('Role: $role'),
                      backgroundColor: Colors.deepPurple.shade100,
                    ),
                    const SizedBox(height: 24),

                    // stat cards grid
                    Row(
                      children: [
                        Expanded(
                          child: _profileCard(
                              title: 'Level', value: '$level', icon: Icons.emoji_events),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _profileCard(
                              title: 'XP', value: '$xp', icon: Icons.bolt),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: _profileCard(
                              title: 'Total Tasks', value: '$totalTasks', icon: Icons.task),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _profileCard(
                              title: 'Completed',
                              value: '$completedTasks',
                              icon: Icons.check_circle),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: _profileCard(
                              title: 'Pending',
                              value: '$pendingTasks',
                              icon: Icons.pending_actions),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _profileCard(
                              title: 'Productivity',
                              value: '$productivity%',
                              icon: Icons.trending_up),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    _profileCard(
                      title: 'Current Streak',
                      value: '$streakDays Days',
                      icon: Icons.local_fire_department,
                    ),
                    const SizedBox(height: 24),

                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Analytics',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // tapping this generates and opens a PDF report for the week
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.deepPurple,
                          child: Icon(Icons.picture_as_pdf, color: Colors.white),
                        ),
                        title: const Text(
                          'Weekly Analytics',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Text('Generate PDF productivity report'),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () async {
                          await PdfService.generateWeeklyReport();
                        },
                      ),
                    ),

                    const SizedBox(height: 60),

                    // logout button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () async {
                          await FirebaseAuth.instance.signOut();
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (context) => LoginScreen()),
                          );
                        },
                        icon: const Icon(Icons.logout),
                        label: const Text('Logout', style: TextStyle(fontSize: 18)),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  // reusable stat card, same pattern as home screen
  Widget _profileCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.deepPurple, size: 30),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}