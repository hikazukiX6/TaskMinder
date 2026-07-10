import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'add_task_screen.dart';

class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  String sortBy = 'Deadline';
  String filterBy = 'All';
  String searchQuery = '';

  // converts priority to a number for sorting — High wins
  int priorityValue(String priority) {
    if (priority == 'High') return 3;
    if (priority == 'Medium') return 2;
    return 1;
  }

  // formats deadline + reminder time into a readable string
  String formatDeadline(dynamic deadline, dynamic hour, dynamic minute) {
    if (deadline == null || deadline.toString().isEmpty) return 'No deadline';

    final date = DateTime.tryParse(deadline.toString());
    if (date == null) return 'Invalid deadline';

    final reminderHour = hour ?? 9;
    final reminderMinute = minute ?? 0;
    final period = reminderHour >= 12 ? 'PM' : 'AM';
    final displayHour = reminderHour % 12 == 0 ? 12 : reminderHour % 12;
    final displayMinute = reminderMinute.toString().padLeft(2, '0');

    return '${date.day}/${date.month}/${date.year} • Reminder: $displayHour:$displayMinute $period';
  }

  // parses deadline string to DateTime, falls back to far future if missing
  DateTime parseDeadline(dynamic deadline) {
    if (deadline == null || deadline.toString().isEmpty) return DateTime(2100);
    return DateTime.tryParse(deadline.toString()) ?? DateTime(2100);
  }

  Future<void> deleteTask(String taskId) async {
    await FirebaseFirestore.instance.collection('tasks').doc(taskId).delete();
  }

  // handles task completion + XP reward system
  Future<void> updateCompletion(String taskId, bool value) async {
    final user = FirebaseAuth.instance.currentUser;
    final taskRef = FirebaseFirestore.instance.collection('tasks').doc(taskId);

    final taskSnapshot = await taskRef.get();
    final taskData = taskSnapshot.data() as Map<String, dynamic>;

    final priority = taskData['priority'] ?? 'Low';
    final xpClaimed = taskData['xpClaimed'] ?? false;

    // XP scales with priority — harder task = more XP
    int xpReward = 10;
    if (priority == 'Medium') xpReward = 20;
    else if (priority == 'High') xpReward = 40;

    await taskRef.update({
      'isCompleted': value,
      'completedAt': value ? Timestamp.now() : null,
    });

    if (value == true && xpClaimed == false) {
      // first time completing — give XP and level up if needed
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(user!.uid);

      final userSnapshot = await userRef.get();
      final userData = userSnapshot.data() as Map<String, dynamic>;

      final currentXp = userData['xp'] ?? 0;
      final newXp = currentXp + xpReward;
      final newLevel = (newXp ~/ 100) + 1; // level up every 100 XP

      await userRef.update({'xp': newXp, 'level': newLevel});
      await taskRef.update({'xpClaimed': true});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('+$xpReward XP gained! 🔥')),
      );
    } else if (value == true && xpClaimed == true) {
      // already claimed XP for this task, no farming allowed lol
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bro stop tryna XP farm 💀')),
      );
    }
  }

  void showEditTaskDialog(QueryDocumentSnapshot task) {
    final subjectController =
        TextEditingController(text: task['subjectName'] ?? '');
    final topicController =
        TextEditingController(text: task['subjectTopic'] ?? '');
    final descriptionController =
        TextEditingController(text: task['description'] ?? '');
    String selectedPriority = task['priority'] ?? 'Medium';

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Task'),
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
                  decoration:
                      const InputDecoration(labelText: 'Task Description'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedPriority,
                  items: const [
                    DropdownMenuItem(value: 'Low', child: Text('Low')),
                    DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'High', child: Text('High')),
                  ],
                  onChanged: (value) => selectedPriority = value!,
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
                  const SnackBar(content: Text('Task Updated!')),
                );
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  // color coded priority badge
  Color priorityColor(String priority) {
    if (priority == 'High') return Colors.red;
    if (priority == 'Medium') return Colors.orange;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F2FF),
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: const Text('My Tasks'),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AddTaskScreen()),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // search bar — filters tasks by subject, topic, or description
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                labelText: 'Search Tasks',
                hintText: 'Search by subject, topic, or description',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: (value) => setState(() => searchQuery = value.toLowerCase()),
            ),
          ),

          // sort dropdown — Deadline or Priority
          Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<String>(
              value: sortBy,
              decoration: InputDecoration(
                labelText: 'Sort Tasks By',
                prefixIcon: const Icon(Icons.sort),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                filled: true,
                fillColor: Colors.white,
              ),
              items: const [
                DropdownMenuItem(value: 'Deadline', child: Text('Deadline')),
                DropdownMenuItem(value: 'Priority', child: Text('Priority')),
              ],
              onChanged: (value) => setState(() => sortBy = value!),
            ),
          ),

          // filter dropdown — All, High Priority, Completed, Pending
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: DropdownButtonFormField<String>(
              value: filterBy,
              decoration: InputDecoration(
                labelText: 'Filter Tasks',
                prefixIcon: const Icon(Icons.filter_list),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                filled: true,
                fillColor: Colors.white,
              ),
              items: const [
                DropdownMenuItem(value: 'All', child: Text('All Tasks')),
                DropdownMenuItem(value: 'High', child: Text('High Priority')),
                DropdownMenuItem(value: 'Completed', child: Text('Completed')),
                DropdownMenuItem(value: 'Pending', child: Text('Pending')),
              ],
              onChanged: (value) => setState(() => filterBy = value!),
            ),
          ),

          Expanded(
            child: StreamBuilder(
              // only this user's tasks
              stream: FirebaseFirestore.instance
                  .collection('tasks')
                  .where('userId', isEqualTo: user!.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text('No tasks found 😔', style: TextStyle(fontSize: 18)),
                  );
                }

                List tasks = snapshot.data!.docs.toList();

                // apply filter
                if (filterBy == 'High') {
                  tasks = tasks.where((task) => task['priority'] == 'High').toList();
                } else if (filterBy == 'Completed') {
                  tasks = tasks.where((task) => task['isCompleted'] == true).toList();
                } else if (filterBy == 'Pending') {
                  tasks = tasks.where((task) => task['isCompleted'] == false).toList();
                }

                // apply search — checks subject, topic, and description
                if (searchQuery.isNotEmpty) {
                  tasks = tasks.where((task) {
                    final subject = (task['subjectName'] ?? '').toString().toLowerCase();
                    final topic = (task['subjectTopic'] ?? '').toString().toLowerCase();
                    final description = (task['description'] ?? '').toString().toLowerCase();
                    return subject.contains(searchQuery) ||
                        topic.contains(searchQuery) ||
                        description.contains(searchQuery);
                  }).toList();
                }

                // sort earliest deadline first, or highest priority first
                if (sortBy == 'Deadline') {
                  tasks.sort((a, b) =>
                      parseDeadline(a['deadline']).compareTo(parseDeadline(b['deadline'])));
                } else {
                  tasks.sort((a, b) =>
                      priorityValue(b['priority']).compareTo(priorityValue(a['priority'])));
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                  itemCount: tasks.length,
                  itemBuilder: (context, index) {
                    final task = tasks[index];
                    final isCompleted = task['isCompleted'] ?? false;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(18),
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              // checking this triggers the XP system
                              Checkbox(
                                value: isCompleted,
                                onChanged: (value) =>
                                    updateCompletion(task.id, value!),
                              ),
                              Expanded(
                                child: Text(
                                  task['subjectName'] ?? 'No Subject',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    decoration: isCompleted
                                        ? TextDecoration.lineThrough
                                        : TextDecoration.none,
                                  ),
                                ),
                              ),
                              // priority badge thing
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: priorityColor(task['priority'] ?? 'Low'),
                                  borderRadius: BorderRadius.circular(12),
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
                          const SizedBox(height: 10),
                          Text(
                            task['subjectTopic'] ?? 'No Topic',
                            style: const TextStyle(fontSize: 16, color: Colors.black54),
                          ),
                          const SizedBox(height: 8),
                          Text(task['description'] ?? 'No Description'),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(Icons.calendar_month,
                                  size: 18, color: Colors.deepPurple),
                              const SizedBox(width: 6),
                              Expanded(
                                // safely check key exists before accessing to avoid errors
                                child: Text(
                                  formatDeadline(
                                    task.data().containsKey('deadline')
                                        ? task['deadline']
                                        : null,
                                    task.data().containsKey('reminderHour')
                                        ? task['reminderHour']
                                        : null,
                                    task.data().containsKey('reminderMinute')
                                        ? task['reminderMinute']
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () => showEditTaskDialog(task),
                                icon: const Icon(Icons.edit),
                                label: const Text('Edit'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  // confirm before deleting, cant undo this
                                  final confirmDelete = await showDialog<bool>(
                                    context: context,
                                    builder: (context) {
                                      return AlertDialog(
                                        title: const Text('Delete Task?'),
                                        content: const Text(
                                          'Are you sure you want to delete this task? This action cannot be undone.',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text('Cancel'),
                                          ),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.red,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('Delete'),
                                          ),
                                        ],
                                      );
                                    },
                                  );

                                  if (confirmDelete == true) {
                                    await deleteTask(task.id);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Task Deleted!')),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.delete, color: Colors.red),
                                label: const Text('Delete',
                                    style: TextStyle(color: Colors.red)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}