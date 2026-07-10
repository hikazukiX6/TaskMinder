import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/notification_service.dart';

class AddTaskScreen extends StatefulWidget {
  const AddTaskScreen({super.key});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {

  final subjectController = TextEditingController();
  final topicController = TextEditingController();
  final descriptionController = TextEditingController();

  String selectedPriority = 'Medium';

  DateTime? selectedDeadline;
  TimeOfDay selectedReminderTime = const TimeOfDay(hour: 9, minute: 0);

  Future<void> pickDeadline(BuildContext context) async {

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );

    if (pickedDate != null) {
      setState(() {
        selectedDeadline = pickedDate;
      });
    }
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: const Color(0xFFF8F2FF),

      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: const Text('Add Task'),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),

        child: Column(
          children: [

            //sUBJECT NAME
            TextField(
              controller: subjectController,
              decoration: InputDecoration(
                labelText: 'Subject Name',
                prefixIcon: const Icon(Icons.book),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),

            const SizedBox(height: 16),

            //SUBJECT TOPIC
            TextField(
              controller: topicController,
              decoration: InputDecoration(
                labelText: 'Subject Topic',
                prefixIcon: const Icon(Icons.menu_book),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),

            const SizedBox(height: 16),

            //DESCRIPTION
            TextField(
              controller: descriptionController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Task Description',
                prefixIcon: const Icon(Icons.description),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),

            const SizedBox(height: 16),

            //PRIORITY
            DropdownButtonFormField(
              value: selectedPriority,

              items: ['Low', 'Medium', 'High']
                  .map(
                    (priority) => DropdownMenuItem(
                  value: priority,
                  child: Text(priority),
                ),
              )
                  .toList(),

              onChanged: (value) {
                setState(() {
                  selectedPriority = value!;
                });
              },

              decoration: InputDecoration(
                labelText: 'Task Priority',
                prefixIcon: const Icon(Icons.flag),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),

            const SizedBox(height: 16),

            //DEADLINE
            GestureDetector(
              onTap: () => pickDeadline(context),

              child: Container(
                width: double.infinity,

                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),

                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white,
                ),

                child: Row(
                  children: [

                    const Icon(Icons.calendar_month),

                    const SizedBox(width: 12),

                    Text(
                      selectedDeadline == null
                          ? 'Select Deadline Reminder'
                          : '${selectedDeadline!.day}/${selectedDeadline!.month}/${selectedDeadline!.year}',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16), //TIME PICKER

            GestureDetector(
              onTap: () async {
                final pickedTime = await showTimePicker(
                  context: context,
                  initialTime: selectedReminderTime,
                );

                if (pickedTime != null) {
                  setState(() {
                    selectedReminderTime = pickedTime;
                  });
                }
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.access_time),
                    const SizedBox(width: 12),
                    Text(
                      'Reminder Time: ${selectedReminderTime.format(context)}',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 28),

            //SAVEBUTTON
            SizedBox(
              width: double.infinity,
              height: 55,

              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                ),

                onPressed: () async {

                  try {

                    final user =
                        FirebaseAuth.instance.currentUser;

                    await FirebaseFirestore.instance
                        .collection('tasks')
                        .add({
                      'subjectName':
                      subjectController.text.trim(),
                      'subjectTopic':
                      topicController.text.trim(),
                      'description':
                      descriptionController.text.trim(),
                      'priority': selectedPriority,
                      'deadline':
                      selectedDeadline?.toString(),
                      'userId': user!.uid,
                      'createdAt': Timestamp.now(),
                      'isCompleted': false,
                      'xpClaimed': false,
                      'reminderHour': selectedReminderTime.hour,
                      'reminderMinute': selectedReminderTime.minute,

                    });
                    if (selectedDeadline != null) {
                      await NotificationService.scheduleTaskReminder(
                        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
                        title: subjectController.text.trim(),
                        deadline: selectedDeadline!,
                        reminderTime: selectedReminderTime,
                      );
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                        Text('Task Saved Successfully!'),
                      ),
                    );

                    Navigator.pop(context);

                  } catch (e) {

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error: $e'),
                      ),
                    );
                  }
                },

                child: const Text(
                  'Save Task',
                  style: TextStyle(fontSize: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}