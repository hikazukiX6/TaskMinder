import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  String selectedUserId = 'All'; // filter state, 'All' means show everyone's tasks

  // color coded priority badges
  Color priorityColor(String priority) {
    if (priority == 'High') return Colors.red;
    if (priority == 'Medium') return Colors.orange;
    return Colors.green;
  }

  // admin can edit any user's task
  Future<void> editTask(BuildContext context, QueryDocumentSnapshot task) async {
    final subjectController = TextEditingController(text: task['subjectName'] ?? '');
    final topicController = TextEditingController(text: task['subjectTopic'] ?? '');
    final descriptionController = TextEditingController(text: task['description'] ?? '');
    String selectedPriority = task['priority'] ?? 'Medium';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit User Task'),
              content: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(
                      controller: subjectController,
                      decoration: const InputDecoration(labelText: 'Subject Name'),
                    ),
                    TextField(
                      controller: topicController,
                      decoration: const InputDecoration(labelText: 'Subject Topic'),
                    ),
                    TextField(
                      controller: descriptionController,
                      decoration: const InputDecoration(labelText: 'Description'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedPriority,
                      items: const [
                        DropdownMenuItem(value: 'Low', child: Text('Low')),
                        DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'High', child: Text('High')),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => selectedPriority = value!),
                      decoration: const InputDecoration(labelText: 'Priority'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    await FirebaseFirestore.instance
                        .collection('tasks')
                        .doc(task.id)
                        .update({
                      'subjectName': subjectController.text.trim(),
                      'subjectTopic': topicController.text.trim(),
                      'description': descriptionController.text.trim(),
                      'priority': selectedPriority,
                    });

                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Task updated by admin!')),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // asks for confirmation before actually deleting — safety net so no accidental deletes
  Future<void> confirmDeleteTask(
      BuildContext context, QueryDocumentSnapshot task) async {
    final confirmDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Task?'),
          content: const Text(
            'Are you sure you want to delete this user task? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmDelete == true) {
      await FirebaseFirestore.instance.collection('tasks').doc(task.id).delete();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task deleted by admin!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F2FF),
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ProfileScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => LoginScreen()),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        // outer stream: all users
        stream: FirebaseFirestore.instance.collection('users').snapshots(),
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final users = userSnapshot.data?.docs ?? [];

          // map of userId -> user data so we can look up task owners quickly
          final userMap = {
            for (final userDoc in users)
              userDoc.id: userDoc.data() as Map<String, dynamic>
          };

          return StreamBuilder<QuerySnapshot>(
            // inner stream: all tasks across every user
            stream: FirebaseFirestore.instance.collection('tasks').snapshots(),
            builder: (context, taskSnapshot) {
              if (taskSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              List tasks = taskSnapshot.data?.docs ?? [];

              // filter by selected user if not showing all
              if (selectedUserId != 'All') {
                tasks = tasks
                    .where((task) => task['userId'] == selectedUserId)
                    .toList();
              }

              final completedTasks =
                  tasks.where((task) => task['isCompleted'] == true).length;
              final pendingTasks = tasks.length - completedTasks;

              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'System Overview',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),

                    // stat cards row 1
                    Row(
                      children: [
                        Expanded(
                          child: _adminCard(
                            title: 'Total Tasks',
                            value: '${tasks.length}',
                            icon: Icons.task,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _adminCard(
                            title: 'Pending',
                            value: '$pendingTasks',
                            icon: Icons.pending_actions,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // stat cards row 2
                    Row(
                      children: [
                        Expanded(
                          child: _adminCard(
                            title: 'Completed',
                            value: '$completedTasks',
                            icon: Icons.check_circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _adminCard(
                            title: 'High Priority',
                            value:
                                '${tasks.where((t) => t['priority'] == 'High').length}',
                            icon: Icons.priority_high,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // user filter dropdown — admin picks a user to scope the task list
                    DropdownButtonFormField<String>(
                      value: selectedUserId,
                      decoration: InputDecoration(
                        labelText: 'Filter Tasks by User',
                        prefixIcon: const Icon(Icons.person_search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'All',
                          child: Text('All Users'),
                        ),
                        ...users.map((userDoc) {
                          final data = userDoc.data() as Map<String, dynamic>;
                          final username = data['username'] ?? 'Unknown User';
                          return DropdownMenuItem<String>(
                            value: userDoc.id,
                            child: SizedBox(
                              width: 180,
                              child: Text(
                                username,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          );
                        }),
                      ],
                      onChanged: (value) =>
                          setState(() => selectedUserId = value!),
                    ),
                    const SizedBox(height: 24),

                    const Text(
                      'All Tasks',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),

                    Expanded(
                      child: tasks.isEmpty
                          ? const Center(child: Text('No tasks found'))
                          : ListView.builder(
                              itemCount: tasks.length,
                              itemBuilder: (context, index) {
                                final task = tasks[index];

                                // look up who owns this task using the prebuilt userMap
                                final ownerData = userMap[task['userId']] ?? {};
                                final ownerName = ownerData['username'] ?? 'Unknown User';
                                final ownerEmail = ownerData['email'] ?? 'No email';
                                final isCompleted = task['isCompleted'] ?? false;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.06),
                                        blurRadius: 6,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          // admin can toggle completion status too
                                          Checkbox(
                                            value: isCompleted,
                                            onChanged: (value) async {
                                              await FirebaseFirestore.instance
                                                  .collection('tasks')
                                                  .doc(task.id)
                                                  .update({
                                                'isCompleted': value,
                                                'completedAt': value == true
                                                    ? Timestamp.now()
                                                    : null,
                                              });
                                            },
                                          ),
                                          Expanded(
                                            child: Text(
                                              task['subjectName'] ?? 'No Subject',
                                              style: TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.bold,
                                                decoration: isCompleted
                                                    ? TextDecoration.lineThrough
                                                    : TextDecoration.none,
                                              ),
                                            ),
                                          ),
                                          // priority badge
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: priorityColor(
                                                  task['priority'] ?? 'Low'),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              task['priority'] ?? 'Low',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        '${task['subjectTopic'] ?? 'No Topic'} • ${task['description'] ?? 'No Description'}',
                                      ),
                                      const SizedBox(height: 8),
                                      // shows who this task belongs to
                                      Text(
                                        'Owner: $ownerName ($ownerEmail)',
                                        style: const TextStyle(
                                            color: Colors.black54, fontSize: 13),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          TextButton.icon(
                                            onPressed: () =>
                                                editTask(context, task),
                                            icon: const Icon(Icons.edit),
                                            label: const Text('Edit'),
                                          ),
                                          TextButton.icon(
                                            onPressed: () =>
                                                confirmDeleteTask(context, task),
                                            icon: const Icon(Icons.delete,
                                                color: Colors.red),
                                            label: const Text('Delete',
                                                style: TextStyle(
                                                    color: Colors.red)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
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

  // compact stat card used in the overview grid
  Widget _adminCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.deepPurple, size: 24),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              Text(
                title,
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}