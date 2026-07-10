import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'task_list_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'groups_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // converts priority text into a number so we can sort/compare them later
  // High = 3, Medium = 2, Low = 1 — bigger number = more important, makes sense right
  int priorityValue(String priority) {
    if (priority == 'High') return 3;
    if (priority == 'Medium') return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    // grab the currently logged in user, null if somehow not logged in
    final user = FirebaseAuth.instance.currentUser;

    // show display name first, fall back to the part before @ in email, then just 'User'
    final username = user?.displayName ?? user?.email?.split('@')[0] ?? 'User';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F2FF), // soft lavender background, pretty lowkey because eddy love purple
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: const Text('Taskminder'),
        centerTitle: true,

        actions: [
          // tapping this goes to the profile screen
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ProfileScreen(),
                ),
              );
            },
          ),

          // logout button signs out from firebase then kicks user back to login
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();

              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => LoginScreen(),
                ),
              );
            },
          ),
        ],
      ),

      // StreamBuilder listens to Firestore in real-time
      // so whenever tasks change, the UI auto-updates — no manual refresh needed
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection('tasks')
            .where('userId', isEqualTo: user!.uid) // only fetch THIS user's tasks, not everyone's
            .snapshots(),
        builder: (context, snapshot) {

          // still waiting for data to load, show a spinner
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // if no data yet just use an empty list so nothing crashes
          final tasks = snapshot.data?.docs ?? [];

          // basic task counts — pretty straightforward math
          final totalTasks = tasks.length;
          final completedTasks =
              tasks.where((task) => task['isCompleted'] == true).length;
          final pendingTasks = totalTasks - completedTasks;

          // percentage of tasks done, avoid dividing by zero when no tasks exist
          final completedPercentage = totalTasks == 0
              ? 0
              : ((completedTasks / totalTasks) * 100).round();

          final productivityPercentage = completedPercentage;

          // grab the dates where at least one task was completed
          // used to calculate the streak below
          final completedDates = tasks
              .where((task) {
                final data = task.data() as Map<String, dynamic>;
                // only include tasks that are done AND have a completedAt timestamp
                return data['isCompleted'] == true &&
                    data.containsKey('completedAt') &&
                    data['completedAt'] != null;
              })
              .map((task) {
                final data = task.data() as Map<String, dynamic>;
                final timestamp = data['completedAt'] as Timestamp;
                final date = timestamp.toDate();
                // strip the time part, we only care about the date
                return DateTime(date.year, date.month, date.day);
              })
              .toSet()
              .toList();

          // streak logic — counts how many consecutive days going backwards from today
          // stops as soon as a day is missing, like a Duolingo streak basically
          int streakDays = 0;
          final today = DateTime.now();
          DateTime checkDate = DateTime(today.year, today.month, today.day);

          while (completedDates.contains(checkDate)) {
            streakDays++;
            checkDate = checkDate.subtract(const Duration(days: 1));
          }

          // filter tasks that are not done and are High priority
          final pendingHighPriorityTasks = tasks.where((task) {
            return task['isCompleted'] == false && task['priority'] == 'High';
          }).toList();

          // just grab the first high priority task to show on the card
          // null if there are none (means user is on top of things)
          QueryDocumentSnapshot? highPriorityTask;
          if (pendingHighPriorityTasks.isNotEmpty) {
            highPriorityTask = pendingHighPriorityTasks.first;
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // greeting at the top, uses the username we grabbed earlier
                Text(
                  'Welcome back, $username 👋',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Here is your real productivity overview today.',
                  style: TextStyle(fontSize: 15, color: Colors.black54),
                ),

                const SizedBox(height: 24),

                // big purple card showing how many tasks are still pending
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pending Tasks',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$pendingTasks Tasks',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Don\'t forget to complete your important tasks.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'High Priority Task',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                // card that shows the most urgent pending task
                // if nothing is high priority, it shows a lil celebration message
                Container(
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
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Colors.deepPurple,
                        child: Icon(Icons.priority_high, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: highPriorityTask == null
                            // no urgent tasks? let's go!
                            ? const Text(
                                'No high priority pending task 🎉',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              )
                            // otherwise show the subject name + topic
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    highPriorityTask['subjectName'] ?? 'No Subject',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${highPriorityTask['subjectTopic'] ?? 'No Topic'} • High Priority',
                                    style: const TextStyle(color: Colors.black54),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                const Text(
                  'Overview Statistics',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                // first row of stat cards — completion % and productivity %
                // (they show the same value rn but can be made different later)
                Row(
                  children: [
                    Expanded(
                      child: _statCard(
                        title: 'Completed',
                        value: '$completedPercentage%',
                        icon: Icons.check_circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _statCard(
                        title: 'Productivity',
                        value: '$productivityPercentage%',
                        icon: Icons.trending_up,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // second row — streak days and total completed tasks count
                Row(
                  children: [
                    Expanded(
                      child: _statCard(
                        title: 'Streak',
                        value: '$streakDays Days',
                        icon: Icons.local_fire_department,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _statCard(
                        title: 'Completed',
                        value: '$completedTasks Tasks',
                        icon: Icons.task_alt,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 26),

                // navigates to task list where user can see + add tasks
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const TaskListScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.list),
                    label: const Text(
                      'Add New Task and View Tasks List',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // navigates to group tasks screen — for collaborative stuff
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const GroupsScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.group),
                    label: const Text(
                      'Group Tasks',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // reusable card widget for the stats section
  // pass in a title, value, and icon and it handles the rest
  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Container(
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