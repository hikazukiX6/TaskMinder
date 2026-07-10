import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

class PdfService {
  static Future<void> generateWeeklyReport() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return; // not logged in, bail out

    final now = DateTime.now();

    // figure out monday of the current week, then set end to sunday
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final startDate = DateTime(
      startOfWeek.year,
      startOfWeek.month,
      startOfWeek.day,
    );
    final endDate = startDate.add(const Duration(days: 6));

    // grab all tasks for this user from firestore
    final taskSnapshot = await FirebaseFirestore.instance
        .collection('tasks')
        .where('userId', isEqualTo: user.uid)
        .get();

    // filter to only tasks created this week
    final tasks = taskSnapshot.docs.where((task) {
      final data = task.data();
      final createdAt = data['createdAt'];

      if (createdAt is! Timestamp) return false;

      final taskDate = createdAt.toDate();
      return taskDate.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
          taskDate.isBefore(endDate.add(const Duration(days: 1)));
    }).toList();

    // split tasks into groups for the report sections
    final completedTasks =
        tasks.where((task) => task['isCompleted'] == true).toList();
    final pendingTasks =
        tasks.where((task) => task['isCompleted'] == false).toList();
    final highPriorityTasks =
        tasks.where((task) => task['priority'] == 'High').toList();

    // productivity % — avoid dividing by zero if no tasks this week
    final productivity = tasks.isEmpty
        ? 0
        : ((completedTasks.length / tasks.length) * 100).round();

    // fetch user profile data for the report header
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    final userData = userDoc.data() ?? {};
    final username = userData['username'] ?? user.email ?? 'User';
    final level = userData['level'] ?? 1;
    final xp = userData['xp'] ?? 0;
    final streak = userData['streak'] ?? 0;

    final pdf = pw.Document();
    final dateFormat = DateFormat('dd MMM yyyy');

    // build the actual pdf page content
    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Text(
            'Taskminder',
            style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Weekly Productivity Report',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 20),

          // user info section
          pw.Text('User: $username'),
          pw.Text('Email: ${user.email ?? 'No email'}'),
          pw.Text('Level: $level'),
          pw.Text('XP: $xp'),
          pw.Text('Current Streak: $streak days'),
          pw.Text('Week: ${dateFormat.format(startDate)} - ${dateFormat.format(endDate)}'),
          pw.Text('Generated: ${dateFormat.format(now)}'),

          pw.SizedBox(height: 20),
          pw.Divider(),

          pw.Text(
            'Weekly Summary',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),

          // quick stats in bullet form
          pw.Bullet(text: 'Total Tasks: ${tasks.length}'),
          pw.Bullet(text: 'Completed Tasks: ${completedTasks.length}'),
          pw.Bullet(text: 'Pending Tasks: ${pendingTasks.length}'),
          pw.Bullet(text: 'High Priority Tasks: ${highPriorityTasks.length}'),
          pw.Bullet(text: 'Productivity: $productivity%'),

          pw.SizedBox(height: 20),

          pw.Text(
            'Completed Tasks',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),

          // list completed tasks or show empty message
          if (completedTasks.isEmpty)
            pw.Text('No completed tasks this week.')
          else
            ...completedTasks.map((task) {
              return pw.Bullet(
                text: '${task['subjectName'] ?? 'No Subject'} - ${task['subjectTopic'] ?? 'No Topic'}',
              );
            }),

          pw.SizedBox(height: 20),

          pw.Text(
            'Pending Tasks',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),

          // same deal for pending
          if (pendingTasks.isEmpty)
            pw.Text('No pending tasks this week.')
          else
            ...pendingTasks.map((task) {
              return pw.Bullet(
                text: '${task['subjectName'] ?? 'No Subject'} - ${task['subjectTopic'] ?? 'No Topic'}',
              );
            }),

          pw.SizedBox(height: 30),
          pw.Divider(),
          pw.Text('Generated by Taskminder', style: const pw.TextStyle(fontSize: 10)),
        ],
      ),
    );

    // open the print/save dialog for the user
    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
    );
  }
}