import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: const FirebaseOptions(
    apiKey: 'AIzaSyB1fkFYVbrweEZnNJfAmAShFN3fYM8jDxU',
    appId: '1:621561207728:android:062158b9a3e4ea5f71d475',
    messagingSenderId: '621561207728', projectId: 'myapp-e8db9',
    storageBucket: 'myapp-e8db9.firebasestorage.app'));
  runApp(const MyApp());
}

Future<String> uploadToCloudinary(String path, bool isVideo) async {
  const cloudName = 'u5edjjxu';
  const uploadPreset = 'app_uploads';
  final boundary = '----dart${DateTime.now().millisecondsSinceEpoch}';
  final req = await HttpClient().postUrl(Uri.parse(
    'https://api.cloudinary.com/v1_1/$cloudName/${isVideo ? 'video' : 'image'}/upload'));
  req.headers.set('Content-Type', 'multipart/form-data; boundary=$boundary');
  req.write('--$boundary\r\nContent-Disposition: form-data; name="upload_preset"\r\n\r\n$uploadPreset\r\n');
  req.write('--$boundary\r\nContent-Disposition: form-data; name="file"; filename="${isVideo ? 'reel.mp4' : 'photo.jpg'}"\r\nContent-Type: ${isVideo ? 'video/mp4' : 'image/jpeg'}\r\n\r\n');
  await req.addStream(File(path).openRead());
  req.write('\r\n--$boundary--\r\n');
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  final data = jsonDecode(body) as Map<String, dynamic>;
  if (res.statusCode != 200 || data['secure_url'] == null) {
    throw Exception(data['error']?['message'] ?? body);
  }
  return data['secure_url'] as String;
}

String thumbUrl(String url, String type) {
  if (type == 'image') return url.replaceFirst('/image/upload/', '/image/upload/w_400,h_600,c_fill,q_auto/');
  return url.replaceFirst('/video/upload/', '/video/upload/so_0,w_400,h_600,c_fill,q_auto/')
      .replaceAll(RegExp(r'\.(mp4|mov|webm)$'), '.jpg');
}

Future<void> pickProfilePhoto() async {
  final p = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 70);
  final u = FirebaseAuth.instance.currentUser;
  if (p == null || u == null) return;
  await FirebaseFirestore.instance.collection('users').doc(u.uid)
      .set({'photo': base64Encode(await p.readAsBytes())}, SetOptions(merge: true));
}

Future<Map<String, dynamic>> myData() async {
  final d = await FirebaseFirestore.instance.collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid).get();
  return d.data() ?? {};
}

Widget avatar(String? photo, double r) => CircleAvatar(radius: r, backgroundColor: Colors.purple,
  backgroundImage: photo == null ? null : MemoryImage(base64Decode(photo)),
  child: photo == null ? Icon(Icons.person, color: Colors.white, size: r) : null);

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override Widget build(BuildContext c) => MaterialApp(debugShowCheckedModeBanner: false,
    home: StreamBuilder<User?>(stream: FirebaseAuth.instance.authStateChanges(),
      builder: (c, s) => s.connectionState == ConnectionState.waiting
        ? const Scaffold(backgroundColor: Colors.black, body: Center(child: CircularProgressIndicator(color: Colors.white)))
        : s.hasData ? const UsernameGate() : const LoginPage()));
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override State<HomeShell> createState() => _HomeShellState();
}
class _HomeShellState extends State<HomeShell> {
  int index = 0;
  @override Widget build(BuildContext c) => Scaffold(backgroundColor: Colors.black,
    body: IndexedStack(index: index, children: const [ReelsPage(), SearchPage(), PublishPage(), MyProfilePage()]),
    bottomNavigationBar: BottomNavigationBar(backgroundColor: Colors.black, type: BottomNavigationBarType.fixed,
      selectedItemColor: Colors.purpleAccent, unselectedItemColor: Colors.white70,
      currentIndex: index, onTap: (i) => setState(() => index = i),
      items: [
        const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
        const BottomNavigationBarItem(icon: Icon(Icons.search), label: 'البحث'),
        const BottomNavigationBarItem(icon: Icon(Icons.add_box_outlined), label: 'النشر'),
        BottomNavigationBarItem(label: 'البروفيل', icon: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).snapshots(),
          builder: (c, s) => avatar((s.data?.data() as Map<String, dynamic>?)?['photo'], 13))),
      ]));
}
class StoriesRow extends StatelessWidget {
  const StoriesRow({super.key});
  Future<void> addStory(BuildContext c) async {
    final p = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 540, maxHeight: 960, imageQuality: 50);
    if (p == null) return;
    final d = await myData();
    await FirebaseFirestore.instance.collection('stories').add({
      'uid': FirebaseAuth.instance.currentUser!.uid, 'username': d['username'] ?? '',
      'photo': d['photo'], 'image': base64Encode(await p.readAsBytes()),
      'createdAt': DateTime.now().millisecondsSinceEpoch});
    if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('تنشرات الستوري')));
  }
  @override Widget build(BuildContext c) {
    final dayAgo = DateTime.now().millisecondsSinceEpoch - 86400000;
    return SizedBox(height: 82, child: StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('stories').where('createdAt', isGreaterThan: dayAgo).snapshots(),
      builder: (c, s) {
        final docs = s.hasData ? s.data!.docs : [];
        return ListView.builder(scrollDirection: Axis.horizontal, itemCount: docs.length + 1,
          itemBuilder: (c, i) {
            if (i == 0) return GestureDetector(onTap: () => addStory(c),
              child: const Padding(padding: EdgeInsets.only(right: 12), child: Column(children: [
                CircleAvatar(radius: 26, backgroundColor: Colors.purple, child: Icon(Icons.add, color: Colors.white, size: 28)),
                SizedBox(height: 4), Text('ستوري', style: TextStyle(color: Colors.white, fontSize: 11))])));
            final d = docs[i - 1].data() as Map<String, dynamic>;
            return GestureDetector(
              onTap: () => showDialog(context: c, builder: (c) => Dialog(backgroundColor: Colors.black,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(padding: const EdgeInsets.all(12), child: Text('@${d['username']}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))),
                  Image.memory(base64Decode(d['image'] ?? ''), fit: BoxFit.contain),
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('سد'))]))),
              child: Padding(padding: const EdgeInsets.only(right: 12), child: Column(children: [
                Container(padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.purpleAccent, width: 2)),
                  child: avatar(d['photo'], 24)),
                const SizedBox(height: 4),
                Text(d['username'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 11))])));
          });
      }));
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override State<SearchPage> createState() => _SearchPageState();
}
class _SearchPageState extends State<SearchPage> {
  String q = '';
  @override Widget build(BuildContext c) => Scaffold(backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('البحث')),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(16), child: TextField(
        style: const TextStyle(color: Colors.white),
        onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
        decoration: InputDecoration(hintText: 'قلب على اسم مستخدم...', hintStyle: const TextStyle(color: Colors.grey),
          prefixIcon: const Icon(Icons.search, color: Colors.grey), filled: true, fillColor: Colors.grey[900],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
      Expanded(child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator(color: Colors.white));
          final myUid = FirebaseAuth.instance.currentUser!.uid;
          final users = s.data!.docs.where((doc) {
            final name = ((doc.data() as Map<String, dynamic>)['username'] as String? ?? '').toLowerCase();
            return doc.id != myUid && name.isNotEmpty && (q.isEmpty || name.contains(q));
          }).toList();
          if (users.isEmpty) return const Center(child: Text('ما لقينا حتى مستخدم', style: TextStyle(color: Colors.grey, fontSize: 16)));
          return ListView.builder(itemCount: users.length, itemBuilder: (c, i) {
            final d = users[i].data() as Map<String, dynamic>;
            return ListTile(leading: avatar(d['photo'], 24),
              title: Text('@${d['username']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              onTap: () => Navigator.push(c, MaterialPageRoute(
                builder: (_) => UserProfilePage(uid: users[i].id, username: d['username'] ?? '', photo: d['photo']))));
          });
        })),
    ]));
}
