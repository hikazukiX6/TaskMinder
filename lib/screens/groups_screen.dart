import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'group_details_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  String searchQuery = ''; // tracks what user types in the search bar

  Future<void> createGroup(BuildContext context) async {
    final groupNameController = TextEditingController();
    final user = FirebaseAuth.instance.currentUser;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Create Group'),
          content: TextField(
            controller: groupNameController,
            decoration: const InputDecoration(labelText: 'Group Name'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                // creates the group doc, creator is automatically a member
                final groupRef = await FirebaseFirestore.instance
                    .collection('groups')
                    .add({
                  'groupName': groupNameController.text.trim(),
                  'createdBy': user!.uid,
                  'members': [user.uid],
                  'createdAt': Timestamp.now(),
                });

                Navigator.pop(context);

                // show the group code so they can share it with friends
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Group Created! Code: ${groupRef.id}')),
                );
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  Future<void> joinGroup(BuildContext context) async {
    final groupCodeController = TextEditingController();
    final user = FirebaseAuth.instance.currentUser;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Join Group'),
          content: TextField(
            controller: groupCodeController,
            decoration: const InputDecoration(labelText: 'Enter Group Code'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final groupId = groupCodeController.text.trim();
                final groupRef = FirebaseFirestore.instance
                    .collection('groups')
                    .doc(groupId);

                final groupSnapshot = await groupRef.get();

                // check if the group code actually exists before joining
                if (!groupSnapshot.exists) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Group not found')),
                  );
                  return;
                }

                // arrayUnion adds the uid without duplicating if already a member
                await groupRef.update({
                  'members': FieldValue.arrayUnion([user!.uid]),
                });

                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Joined Group!')),
                );
              },
              child: const Text('Join'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F2FF),
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: const Text('My Groups'),
      ),
      body: Column(
        children: [
          // search bar — filters groups by name or code as you type
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                labelText: 'Search Groups',
                hintText: 'Search by group name or code',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: (value) {
                setState(() => searchQuery = value.toLowerCase());
              },
            ),
          ),

          // create/join buttons side by side
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => createGroup(context),
                    icon: const Icon(Icons.group_add),
                    label: const Text('Create'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => joinGroup(context),
                    icon: const Icon(Icons.login),
                    label: const Text('Join'),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder(
              // only fetch groups where current user is a member
              stream: FirebaseFirestore.instance
                  .collection('groups')
                  .where('members', arrayContains: user!.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                List groups = snapshot.data?.docs ?? [];

                // client-side filter for the search bar
                if (searchQuery.isNotEmpty) {
                  groups = groups.where((group) {
                    final groupName =
                        (group['groupName'] ?? '').toString().toLowerCase();
                    final groupCode = group.id.toLowerCase();
                    return groupName.contains(searchQuery) ||
                        groupCode.contains(searchQuery);
                  }).toList();
                }

                if (groups.isEmpty) {
                  return const Center(
                    child: Text(
                      'No groups yet. Create or join one!',
                      style: TextStyle(fontSize: 16),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: groups.length,
                  itemBuilder: (context, index) {
                    final group = groups[index];

                    // tapping a group card opens the group details screen
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.group),
                        title: Text(group['groupName'] ?? 'Unnamed Group'),
                        subtitle: Text('Code: ${group.id}'),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => GroupDetailsScreen(
                                groupId: group.id,
                                groupName:
                                    group['groupName'] ?? 'Unnamed Group',
                              ),
                            ),
                          );
                        },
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