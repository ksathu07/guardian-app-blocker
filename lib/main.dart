import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:installed_apps/app_info.dart';
import 'package:usage_stats/usage_stats.dart';
import 'package:flutter_background/flutter_background.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_file_plus/open_file_plus.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const androidConfig = FlutterBackgroundAndroidConfig(
    notificationTitle: "Guardian Engine Active",
    notificationText: "Monitoring apps for your discipline.",
    notificationImportance: AndroidNotificationImportance.normal,
  );
  bool initialized = await FlutterBackground.initialize(androidConfig: androidConfig);
  if (initialized) await FlutterBackground.enableBackgroundExecution();

  runApp(const GuardianApp());
}

// --- MODELS ---
String userRole = "User"; 
bool isEmergencyModeActive = false; 
File? profileImage; 

enum AssignmentStatus { pending, underReview, completed }

class Assignment {
  String id;
  String title;
  String taskDescription;
  AssignmentStatus status;
  String? userDescription; // Required input from User
  String? proofPath;       // The "Link" to the file/image

  Assignment({
    required this.id, 
    required this.title, 
    required this.taskDescription, 
    this.status = AssignmentStatus.pending,
    this.userDescription,
    this.proofPath,
  });
}

// --- GLOBAL DATA ---
List<Assignment> assignments = [
  Assignment(id: "1", title: "SARLAYASH Project Update", taskDescription: "Submit a screenshot of your ISE-1.0 engine progress."),
];

class GuardianApp extends StatelessWidget {
  const GuardianApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const LoginPage(),
    );
  }
}

// --- LOGIN PAGE ---
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.shield_rounded, size: 80, color: Colors.indigo),
            const Text("GUARDIAN BLOCKER", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 40),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(200, 50)),
              onPressed: () { userRole = "Guide"; Navigator.pushReplacement(context, MaterialPageRoute(builder: (c)=>const MainLayout())); }, 
              child: const Text("LOGIN AS GUIDE")
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(200, 50)),
              onPressed: () { userRole = "User"; Navigator.pushReplacement(context, MaterialPageRoute(builder: (c)=>const MainLayout())); }, 
              child: const Text("LOGIN AS USER")
            ),
          ],
        ),
      ),
    );
  }
}

// --- MAIN LAYOUT ---
class MainLayout extends StatefulWidget {
  const MainLayout({super.key});
  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_currentIndex == 0 ? "Dashboard" : "Assignments")),
      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              accountName: Text("Sathursan ($userRole)"),
              accountEmail: const Text("sathursan@sarlayash.com"),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                backgroundImage: profileImage != null ? FileImage(profileImage!) : null,
                child: profileImage == null ? const Icon(Icons.person) : null,
              ),
              decoration: const BoxDecoration(color: Colors.indigo),
            ),
            ListTile(leading: const Icon(Icons.home), title: const Text("Home"), onTap: () { setState(()=>_currentIndex=0); Navigator.pop(context); }),
            ListTile(leading: const Icon(Icons.assignment), title: const Text("Assignments"), onTap: () { setState(()=>_currentIndex=1); Navigator.pop(context); }),
            const Spacer(),
            ListTile(leading: const Icon(Icons.logout), title: const Text("Logout"), onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (c)=>const LoginPage()))),
          ],
        ),
      ),
      body: _currentIndex == 0 ? _homePage() : const AssignmentPage(),
    );
  }

  Widget _homePage() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(isEmergencyModeActive ? Icons.warning : Icons.security, size: 80, color: isEmergencyModeActive ? Colors.red : Colors.green),
          const SizedBox(height: 20),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: isEmergencyModeActive ? Colors.green : Colors.red, foregroundColor: Colors.white),
            onPressed: () => setState(() => isEmergencyModeActive = !isEmergencyModeActive),
            child: Text(isEmergencyModeActive ? "NORMAL MODE" : "EMERGENCY: ENABLE COMMS"),
          ),
        ],
      ),
    );
  }
}

// --- ASSIGNMENT PAGE (SUBMIT & REVIEW LOGIC) ---
class AssignmentPage extends StatefulWidget {
  const AssignmentPage({super.key});
  @override
  State<AssignmentPage> createState() => _AssignmentPageState();
}

class _AssignmentPageState extends State<AssignmentPage> {
  final _submitDescController = TextEditingController();

  // 1. USER SUBMISSION DIALOG
  void _showSubmitDialog(Assignment task) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: Text("Submit: ${task.title}"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _submitDescController,
            decoration: const InputDecoration(labelText: "Describe your work (Required)", border: OutlineInputBorder()),
            maxLines: 3,
          ),
          const SizedBox(height: 15),
          const Text("Attach a File or Image below.", style: TextStyle(fontSize: 12, color: Colors.indigo)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
        ElevatedButton(
          onPressed: () async {
            if (_submitDescController.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Description is required!")));
              return;
            }
            FilePickerResult? result = await FilePicker.platform.pickFiles();
            if (result != null) {
              setState(() {
                task.status = AssignmentStatus.underReview;
                task.userDescription = _submitDescController.text;
                task.proofPath = result.files.single.path;
              });
              _submitDescController.clear();
              Navigator.pop(ctx);
            }
          }, 
          child: const Text("Attach & Submit")
        ),
      ],
    ));
  }

  // 2. GUIDE REVIEW DIALOG
  void _showReviewDialog(Assignment task) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Reviewing Submission"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("USER DESCRIPTION:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo)),
          const SizedBox(height: 5),
          Text(task.userDescription ?? "No description provided."),
          const SizedBox(height: 20),
          const Text("ATTACHED FILE (Click to View):", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo)),
          const SizedBox(height: 5),
          InkWell(
            onTap: () { if (task.proofPath != null) OpenFile.open(task.proofPath); },
            child: Row(
              children: [
                const Icon(Icons.file_present, color: Colors.blue, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    task.proofPath?.split('/').last ?? "No file",
                    style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () { setState(()=>task.status = AssignmentStatus.pending); Navigator.pop(ctx); }, child: const Text("Reject", style: TextStyle(color: Colors.red))),
        ElevatedButton(onPressed: () { setState(()=>task.status = AssignmentStatus.completed); Navigator.pop(ctx); }, child: const Text("Approve")),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: assignments.length,
      itemBuilder: (context, i) {
        final task = assignments[i];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          color: task.status == AssignmentStatus.completed ? Colors.green.shade50 : null,
          child: ListTile(
            title: Text(task.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("Status: ${task.status.name.toUpperCase()}"),
            trailing: _buildActionBtn(task),
          ),
        );
      },
    );
  }

  Widget _buildActionBtn(Assignment task) {
    if (task.status == AssignmentStatus.completed) return const Icon(Icons.check_circle, color: Colors.green);
    
    if (userRole == "User") {
      return task.status == AssignmentStatus.underReview 
          ? const Text("Under Review", style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold))
          : ElevatedButton(onPressed: () => _showSubmitDialog(task), child: const Text("Submit"));
    } else {
      return task.status == AssignmentStatus.underReview 
          ? ElevatedButton(onPressed: () => _showReviewDialog(task), style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white), child: const Text("Review"))
          : const Icon(Icons.hourglass_bottom, color: Colors.grey);
    }
  }
}