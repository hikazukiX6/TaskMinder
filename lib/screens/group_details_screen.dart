import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GroupDetailsScreen extends StatelessWidget {
  final String groupId;
  final String groupName;

  const GroupDetailsScreen({

    super.key,
    required this.groupId,
    required this.groupName,
  });

  DateTime? parseDeadline(dynamic deadline) {
    if (deadline == null || deadline.toString().isEmpty) return null;
    return DateTime.tryParse(deadline.toString());
  }

  String formatDate(DateTime? date) {
    if (date == null) return 'No deadline';
    return '${date.day}/${date.month}/${date.year}';
  }

  Color priorityColor(String priority) {
    if (priority == 'High') return Colors.red;
    if (priority == 'Medium') return Colors.orange;
    return Colors.green;
  }

  Future<void> showGroupControls(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;

    final groupDoc = await FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .get();

    final groupData = groupDoc.data() as Map<String, dynamic>;
    final createdBy = groupData['createdBy'];

    final isOwner = user!.uid == createdBy;

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isOwner ? 'Owner Controls' : 'Group Options',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 16),

              if (isOwner)
                ListTile(
                  leading: const Icon(Icons.edit, color: Colors.deepPurple),
                  title: const Text('Rename Group'),
                  onTap: () async {
                    Navigator.pop(context);
                    await renameGroup(context);
                  },
                ),

              if (isOwner)
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text('Delete Group'),
                  onTap: () async {
                    Navigator.pop(context);
                    await deleteGroup(context);
                  },
                ),

              if (!isOwner)
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Leave Group'),
                  onTap: () async {
                    Navigator.pop(context);
                    await leaveGroup(context);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> renameGroup(BuildContext context) async {
    final nameController = TextEditingController(text: groupName);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Rename Group'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(labelText: 'New Group Name'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('groups')
                    .doc(groupId)
                    .update({
                  'groupName': nameController.text.trim(),
                });

                Navigator.pop(context);

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Group renamed!')),
                );
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  Future<void> leaveGroup(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;

    await FirebaseFirestore.instance.collection('groups').doc(groupId).update({
      'members': FieldValue.arrayRemove([user!.uid]),
    });

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('You left the group')),
    );
  }

  Future<void> deleteGroup(BuildContext context) async {
    final groupTasks = await FirebaseFirestore.instance
        .collection('groupTasks')
        .where('groupId', isEqualTo: groupId)
        .get();

    for (final task in groupTasks.docs) {
      await task.reference.delete();
    }

    await FirebaseFirestore.instance.collection('groups').doc(groupId).delete();

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Group deleted')),
    );
  }

  Future<void> addGroupTask(BuildContext context) async {
    final subjectController = TextEditingController();
    final topicController = TextEditingController();
    final descriptionController = TextEditingController();

    String selectedPriority = 'Medium';
    DateTime? selectedDeadline;
    String? selectedAssigneeId;
    String selectedAssigneeName = 'Unassigned'; //assign task to9 a member

    final groupDoc = await FirebaseFirestore.instance //fetch group member
        .collection('groups')
        .doc(groupId)
        .get();

    final groupData = groupDoc.data() as Map<String, dynamic>;
    final members = List<String>.from(groupData['members'] ?? []);

    final memberDocs = await Future.wait(
      members.map(
            (uid) => FirebaseFirestore.instance.collection('users').doc(uid).get(),
      ),
    );

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Group Task'),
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
                      decoration: const InputDecoration(labelText: 'Task Description'),
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: selectedPriority,
                      items: const [
                        DropdownMenuItem(value: 'Low', child: Text('Low')),
                        DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'High', child: Text('High')),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          selectedPriority = value!;
                        });
                      },
                      decoration: const InputDecoration(labelText: 'Priority'),
                    ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: selectedAssigneeId,
                      items: memberDocs.map((doc) {
                        final data = doc.data() as Map<String, dynamic>?;
                        final username = data?['username'] ?? 'Unknown User';
                        final email = data?['email'] ?? '';

                        return DropdownMenuItem<String>(
                          value: doc.id,
                          child: Text(
                            username,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setDialogState(() {
                          selectedAssigneeId = value;

                          final selectedDoc =
                          memberDocs.firstWhere((doc) => doc.id == value);
                          final selectedData =
                          selectedDoc.data() as Map<String, dynamic>?;

                          selectedAssigneeName =
                              selectedData?['username'] ?? 'Unknown User';
                        });
                      },
                      decoration: const InputDecoration(labelText: 'Assign To'),
                    ),

                    const SizedBox(height: 12),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_month),
                      title: Text(formatDate(selectedDeadline)),
                      trailing: const Icon(Icons.edit_calendar),
                      onTap: () async {
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: selectedDeadline ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2100),
                        );

                        if (pickedDate != null) {
                          setDialogState(() {
                            selectedDeadline = pickedDate;
                          });
                        }
                      },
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
                    await FirebaseFirestore.instance.collection('groupTasks').add({
                      'groupId': groupId,
                      'subjectName': subjectController.text.trim(),
                      'subjectTopic': topicController.text.trim(),
                      'description': descriptionController.text.trim(),
                      'priority': selectedPriority,
                      'deadline': selectedDeadline?.toString(),
                      'assignedTo': selectedAssigneeId,
                      'assignedToName': selectedAssigneeName,
                      'isCompleted': false,
                      'createdAt': Timestamp.now(),
                    });

                    Navigator.pop(context);

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Group Task Added! 🔥')),
                    );
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  //COMMENT FUNCTION
  Future<void> showCommentsDialog(BuildContext context, String taskId) async {
    final commentController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Task Comments'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: Column(
              children: [
                Expanded(
                  child: StreamBuilder(
                    stream: FirebaseFirestore.instance
                        .collection('groupTasks')
                        .doc(taskId)
                        .collection('comments')
                        .orderBy('createdAt', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      final comments = snapshot.data?.docs ?? [];

                      if (comments.isEmpty) {
                        return const Center(
                          child: Text('No comments yet'),
                        );
                      }

                      return ListView.builder(
                        reverse: true,
                        itemCount: comments.length,
                        itemBuilder: (context, index) {
                          final comment = comments[index];

                          return ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Colors.deepPurple,
                              child: Icon(Icons.person, color: Colors.white),
                            ),
                            title: Text(comment['username'] ?? 'Unknown User'),
                            subtitle: Text(comment['message'] ?? ''),
                          );
                        },
                      );
                    },
                  ),
                ),

                TextField(
                  controller: commentController,
                  decoration: const InputDecoration(
                    hintText: 'Write a comment...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () async {
                final user = FirebaseAuth.instance.currentUser;

                final userDoc = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user!.uid)
                    .get();

                final userData = userDoc.data() as Map<String, dynamic>?;
                final username = userData?['username'] ?? user.email ?? 'User';

                if (commentController.text.trim().isEmpty) return;

                await FirebaseFirestore.instance
                    .collection('groupTasks')
                    .doc(taskId)
                    .collection('comments')
                    .add({
                  'userId': user.uid,
                  'username': username,
                  'message': commentController.text.trim(),
                  'createdAt': Timestamp.now(),
                });

                commentController.clear();
              },
              child: const Text('Send'),
            ),
          ],
        );
      },
    );
  }

  Future<void> editGroupTask(BuildContext context, QueryDocumentSnapshot task) async {
    final subjectController =
    TextEditingController(text: task['subjectName'] ?? '');
    final topicController =
    TextEditingController(text: task['subjectTopic'] ?? '');
    final descriptionController =
    TextEditingController(text: task['description'] ?? '');

    String selectedPriority = task['priority'] ?? 'Medium';
    DateTime? selectedDeadline = parseDeadline(task['deadline']);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Group Task'),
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
                      decoration: const InputDecoration(labelText: 'Task Description'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedPriority,
                      items: const [
                        DropdownMenuItem(value: 'Low', child: Text('Low')),
                        DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'High', child: Text('High')),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          selectedPriority = value!;
                        });
                      },
                      decoration: const InputDecoration(labelText: 'Priority'),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_month),
                      title: Text(formatDate(selectedDeadline)),
                      trailing: const Icon(Icons.edit_calendar),
                      onTap: () async {
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: selectedDeadline ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2100),
                        );

                        if (pickedDate != null) {
                          setDialogState(() {
                            selectedDeadline = pickedDate;
                          });
                        }
                      },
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
                        .collection('groupTasks')
                        .doc(task.id)
                        .update({
                      'subjectName': subjectController.text.trim(),
                      'subjectTopic': topicController.text.trim(),
                      'description': descriptionController.text.trim(),
                      'priority': selectedPriority,
                      'deadline': selectedDeadline?.toString(),
                    });

                    Navigator.pop(context);

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Group Task Updated!')),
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

  Future<void> deleteGroupTask(BuildContext context, String taskId) async {
    await FirebaseFirestore.instance.collection('groupTasks').doc(taskId).delete();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Group Task Deleted!')),
    );
  }

  Future<void> showGroupInfo(BuildContext context) async {
    final groupDoc =
    await FirebaseFirestore.instance.collection('groups').doc(groupId).get();

    final groupData = groupDoc.data() as Map<String, dynamic>;
    final members = List<String>.from(groupData['members'] ?? []);
    final createdAt = groupData['createdAt'] as Timestamp?;
    final currentUser = FirebaseAuth.instance.currentUser;
    final isOwner = currentUser!.uid == groupData['createdBy'];

    final memberDocs = await Future.wait(
      members.map(
            (uid) => FirebaseFirestore.instance.collection('users').doc(uid).get(),
      ),
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(groupData['groupName'] ?? 'Group Info'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Group Code: $groupId')),
                    IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: groupId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Group code copied!')),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Members: ${members.length}'),
                const SizedBox(height: 8),
                Text(
                  'Created At: ${createdAt == null ? 'Unknown' : createdAt.toDate().toString()}',
                ),
                const SizedBox(height: 16),
                const Text(
                  'Group Members:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...memberDocs.map((doc) {
                  final data = doc.data() as Map<String, dynamic>?;
                  final username = data?['username'] ?? 'Unknown User';
                  final email = data?['email'] ?? 'No email';

                  final memberId = doc.id;
                  final isCurrentUser = memberId == currentUser.uid;
                  final isGroupOwner = memberId == groupData['createdBy'];

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Colors.deepPurple,
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text(
                      isGroupOwner ? '$username (Owner)' : username,
                    ),
                    subtitle: Text(email),
                    trailing: isOwner && !isCurrentUser && !isGroupOwner
                        ? IconButton(
                      icon: const Icon(Icons.person_remove, color: Colors.red),
                      onPressed: () async {
                        final confirmKick = await showDialog<bool>(
                          context: context,
                          builder: (context) {
                            return AlertDialog(
                              title: const Text('Kick Member?'),
                              content: Text(
                                'Remove $username from this group?',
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
                                  child: const Text('Kick'),
                                ),
                              ],
                            );
                          },
                        );

                        if (confirmKick == true) {
                          await FirebaseFirestore.instance
                              .collection('groups')
                              .doc(groupId)
                              .update({
                            'members': FieldValue.arrayRemove([memberId]),
                          });

                          Navigator.pop(context);

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('$username removed from group'),
                            ),
                          );
                        }
                      },
                    )
                        : null,
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F2FF),
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: Text(groupName),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => showGroupInfo(context),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () => showGroupControls(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        onPressed: () => addGroupTask(context),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection('groupTasks')
            .where('groupId', isEqualTo: groupId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final tasks = snapshot.data?.docs ?? [];
          final totalTasks = tasks.length;
          final completedTasks =
              tasks.where((task) => task['isCompleted'] == true).length;
          final progress =
          totalTasks == 0 ? 0 : ((completedTasks / totalTasks) * 100).round();

          if (tasks.isEmpty) {
            return Column(
              children: [
                _progressCard(progress, completedTasks, totalTasks),
                const Expanded(
                  child: Center(
                    child: Text(
                      'No group tasks yet 🔥',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              _progressCard(progress, completedTasks, totalTasks),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                  itemCount: tasks.length,
                  itemBuilder: (context, index) {
                    final task = tasks[index];
                    final isCompleted = task['isCompleted'] ?? false;
                    final deadline = parseDeadline(task.data().containsKey('deadline')
                        ? task['deadline']
                        : null);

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
                              Checkbox(
                                value: isCompleted,
                                onChanged: (value) async {
                                  await FirebaseFirestore.instance
                                      .collection('groupTasks')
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
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    decoration: isCompleted
                                        ? TextDecoration.lineThrough
                                        : TextDecoration.none,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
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
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(task['description'] ?? 'No Description'),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_month,
                                size: 18,
                                color: Colors.deepPurple,
                              ),
                              const SizedBox(width: 6),
                              Text(formatDate(deadline)),
                            ],
                          ),
                          const SizedBox(height: 8),

                          Row(
                            children: [
                              const Icon(
                                Icons.person,
                                size: 18,
                                color: Colors.deepPurple,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Assigned to: ${task.data().containsKey('assignedToName') ? task['assignedToName'] : 'Unassigned'}',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () => editGroupTask(context, task),
                                icon: const Icon(Icons.edit),
                                label: const Text('Edit'),
                              ),
                              TextButton.icon(
                                onPressed: () => deleteGroupTask(context, task.id),
                                icon: const Icon(Icons.delete, color: Colors.red),
                                label: const Text(
                                  'Delete',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => showCommentsDialog(context, task.id),
                                icon: const Icon(Icons.comment),
                                label: const Text('Comments'),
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
          );
        },
      ),
    );
  }

  Widget _progressCard(int progress, int completedTasks, int totalTasks) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.deepPurple,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Group Progress',
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            '$progress%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: totalTasks == 0 ? 0 : completedTasks / totalTasks,
            backgroundColor: Colors.white24,
            color: Colors.white,
          ),
          const SizedBox(height: 8),
          Text(
            '$completedTasks of $totalTasks tasks completed',
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}