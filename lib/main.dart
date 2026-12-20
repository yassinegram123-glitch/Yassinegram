import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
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
    body: IndexedStack(index: index, children: const [
      FeedPage(), ReelsPage(), PublishPage(), SearchPage(), MyProfilePage()]),
    bottomNavigationBar: BottomNavigationBar(backgroundColor: Colors.black,
      type: BottomNavigationBarType.fixed, showSelectedLabels: false,
      showUnselectedLabels: false, selectedItemColor: Colors.white,
      unselectedItemColor: Colors.white70,
      currentIndex: index, onTap: (i) => setState(() => index = i),
      items: [
        const BottomNavigationBarItem(icon: Icon(Icons.home, size: 28), label: 'الرئيسية'),
        const BottomNavigationBarItem(icon: Icon(Icons.play_circle_outline, size: 28), label: 'الريلات'),
        const BottomNavigationBarItem(icon: Icon(Icons.add_box_outlined, size: 28), label: 'النشر'),
        const BottomNavigationBarItem(icon: Icon(Icons.search, size: 28), label: 'البحث'),
        BottomNavigationBarItem(label: 'البروفيل', icon: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).snapshots(),
          builder: (c, s) => avatar((s.data?.data() as Map<String, dynamic>?)?['photo'], 14))),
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
class ProfileStats extends StatelessWidget {
  final String uid;
  const ProfileStats({super.key, required this.uid});
  Widget stat(String n, String label) => Column(children: [
    Text(n, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
    Text(label, style: const TextStyle(color: Colors.grey))]);
  @override Widget build(BuildContext c) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
    StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('reels').where('uid', isEqualTo: uid).snapshots(),
      builder: (c, s) => stat('${s.data?.docs.length ?? 0}', 'منشور')),
    StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').where('following', arrayContains: uid).snapshots(),
      builder: (c, s) => stat('${s.data?.docs.length ?? 0}', 'متابع')),
    StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (c, s) {
        final d = s.data?.data() as Map<String, dynamic>?;
        return stat('${(d?['following'] as List?)?.length ?? 0}', 'كيتبع');
      }),
  ]);
}

class PostsGrid extends StatelessWidget {
  final String uid;
  const PostsGrid({super.key, required this.uid});
  @override Widget build(BuildContext c) => StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance.collection('reels').where('uid', isEqualTo: uid).snapshots(),
    builder: (c, s) {
      if (!s.hasData) return const Padding(padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(color: Colors.white)));
      final docs = [...s.data!.docs];
      docs.sort((a, b) => ((b.data() as Map)['createdAt'] ?? 0).compareTo((a.data() as Map)['createdAt'] ?? 0));
      if (docs.isEmpty) return const Padding(padding: EdgeInsets.all(32),
        child: Center(child: Text('باقي ما نشر حتى ريل ولا تصويرة', style: TextStyle(color: Colors.grey, fontSize: 15))));
      final mine = uid == FirebaseAuth.instance.currentUser!.uid;
      return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(2), itemCount: docs.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2, childAspectRatio: 0.7),
        itemBuilder: (c, i) {
          final d = docs[i].data() as Map<String, dynamic>;
          final type = d['type'] as String? ?? 'video';
          final reel = Reel(docs[i].id, d['username'] ?? '', d['caption'] ?? '', d['url'] ?? '', type);
          return GestureDetector(
            onTap: () => Navigator.push(c, MaterialPageRoute(
              builder: (_) => Scaffold(backgroundColor: Colors.black,
                appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white,
                  title: Text('@${reel.user}')),
                body: VideoReel(reel: reel)))),
            onLongPress: !mine ? null : () async {
              final yes = await showDialog<bool>(context: c, builder: (c) => AlertDialog(
                backgroundColor: Colors.grey[900],
                title: const Text('مسح المنشور', style: TextStyle(color: Colors.white)),
                content: const Text('متأكد بغيتي تمسح هاد المنشور؟', style: TextStyle(color: Colors.white70)),
                actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                  TextButton(onPressed: () => Navigator.pop(c, true),
                    child: const Text('مسح', style: TextStyle(color: Colors.redAccent)))]));
              if (yes == true) await FirebaseFirestore.instance.collection('reels').doc(docs[i].id).delete();
            },
            child: Stack(fit: StackFit.expand, children: [
              Image.network(thumbUrl(reel.url, type), fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: Colors.grey[900],
                  child: const Icon(Icons.broken_image, color: Colors.grey))),
              if (type == 'video') const Positioned(top: 6, right: 6,
                child: Icon(Icons.play_arrow, color: Colors.white, size: 20)),
            ]));
        });
    });
}
class UserProfilePage extends StatelessWidget {
  final String uid, username; final String? photo;
  const UserProfilePage({super.key, required this.uid, required this.username, this.photo});
  @override Widget build(BuildContext c) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text('@$username')),
      body: ListView(children: [
        const SizedBox(height: 24), Center(child: avatar(photo, 45)), const SizedBox(height: 12),
        Center(child: Text('@$username', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))),
        const SizedBox(height: 20),
        ProfileStats(uid: uid),
        const SizedBox(height: 20),
        if (uid != myUid) Padding(padding: const EdgeInsets.symmetric(horizontal: 24),
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(myUid).snapshots(),
            builder: (c, s) {
              final d = s.data?.data() as Map<String, dynamic>?;
              final following = ((d?['following'] as List?) ?? []).contains(uid);
              return SizedBox(height: 46, child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: following ? Colors.grey[800] : Colors.purple),
                onPressed: () => FirebaseFirestore.instance.collection('users').doc(myUid).set({
                  'following': following ? FieldValue.arrayRemove([uid]) : FieldValue.arrayUnion([uid])
                }, SetOptions(merge: true)),
                child: Text(following ? 'كتبعو، ضغط باش تحيد المتابعة' : 'تبعو',
                  style: const TextStyle(color: Colors.white, fontSize: 16))));
            })),
        const SizedBox(height: 24),
        PostsGrid(uid: uid),
      ]));
  }
}

class Reel {
  final String id, user, caption, url, type;
  const Reel(this.id, this.user, this.caption, this.url, [this.type = 'video']);
}
const sampleReels = [
  Reel('', 'Sara', 'فيديو تجريبي', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4'),
  Reel('', 'Omar', 'ريل آخر', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4'),
];

class ReelsPage extends StatelessWidget {
  const ReelsPage({super.key});
  @override Widget build(BuildContext c) => Scaffold(backgroundColor: Colors.black,
    body: Stack(children: [
      StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('reels').orderBy('createdAt', descending: true).snapshots(),
        builder: (c, s) {
          final all = <Reel>[...sampleReels];
          if (s.hasData) {
            all.insertAll(0, s.data!.docs.map((doc) {
              final d = doc.data() as Map<String, dynamic>;
              return Reel(doc.id, d['username'] ?? '', d['caption'] ?? '', d['url'] ?? '', d['type'] ?? 'video');
            }));
          }
          return PageView.builder(scrollDirection: Axis.vertical, itemCount: all.length,
            itemBuilder: (c, i) => VideoReel(reel: all[i]));
        }),
      Positioned(top: 44, left: 16, right: 16, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).snapshots(),
          builder: (c, s) {
            final d = s.data?.data() as Map<String, dynamic>?;
            return Row(mainAxisSize: MainAxisSize.min, children: [
              avatar(d?['photo'], 18), const SizedBox(width: 8),
              Text('@${d?['username'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))]);
          }),
        const SizedBox(height: 10), const StoriesRow(),
      ])),
    ]));
}
class PublishPage extends StatefulWidget {
  const PublishPage({super.key});
  @override State<PublishPage> createState() => _PublishPageState();
}
class _PublishPageState extends State<PublishPage> {
  final caption = TextEditingController();
  String? path; bool isVideo = true, uploading = false; String msg = '';
  Future<void> publish() async {
    if (path == null) { setState(() => msg = isVideo ? 'اختار فيديو أولا' : 'اختار تصويرة أولا'); return; }
    setState(() { uploading = true; msg = ''; });
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final url = await uploadToCloudinary(path!, isVideo);
      final d = await myData();
      await FirebaseFirestore.instance.collection('reels').add({'uid': uid,
        'username': d['username'] ?? '', 'caption': caption.text.trim(),
        'url': url, 'type': isVideo ? 'video' : 'image', 'likes': [],
        'createdAt': DateTime.now().millisecondsSinceEpoch});
      if (mounted) setState(() { uploading = false; path = null; caption.clear();
        msg = 'تنشر، غادي تلقاه في الرئيسية والبروفيل'; });
    } catch (e) {
      if (mounted) setState(() { uploading = false; msg = 'وقع مشكل في الرفع: $e'; });
    }
  }
  @override Widget build(BuildContext c) => Scaffold(backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('نشر')),
    body: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
      Row(children: [
        Expanded(child: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: isVideo ? Colors.purple : Colors.grey[800]),
          onPressed: uploading ? null : () => setState(() { isVideo = true; path = null; msg = ''; }),
          child: const Text('فيديو / ريل', style: TextStyle(color: Colors.white)))),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: !isVideo ? Colors.purple : Colors.grey[800]),
          onPressed: uploading ? null : () => setState(() { isVideo = false; path = null; msg = ''; }),
          child: const Text('تصويرة', style: TextStyle(color: Colors.white)))),
      ]),
      const SizedBox(height: 24),
      Icon(path == null ? (isVideo ? Icons.video_library_outlined : Icons.photo_outlined) : Icons.check_circle,
        color: path == null ? Colors.white70 : Colors.green, size: 80),
      const SizedBox(height: 16),
      Text(path == null ? (isVideo ? 'ما اخترتي حتى فيديو' : 'ما اخترتي حتى تصويرة') : 'جاهز للنشر',
        style: const TextStyle(color: Colors.white, fontSize: 16)),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[800]),
        onPressed: uploading ? null : () async {
          final p = isVideo
            ? await ImagePicker().pickVideo(source: ImageSource.gallery)
            : await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 80);
          if (p != null) setState(() { path = p.path; msg = ''; });
        },
        child: Text(isVideo ? 'اختار فيديو من الهاتف' : 'اختار تصويرة من الهاتف',
          style: const TextStyle(color: Colors.white, fontSize: 16)))),
      const SizedBox(height: 16),
      TextField(controller: caption, style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(hintText: 'اكتب وصف...', hintStyle: TextStyle(color: Colors.grey),
          enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.purple)))),
      const SizedBox(height: 24),
      if (uploading) ...[
        const LinearProgressIndicator(color: Colors.purpleAccent),
        const SizedBox(height: 8),
        const Text('كيترفع ل Cloudinary، تسنى شوية...', style: TextStyle(color: Colors.white)),
        const SizedBox(height: 16)],
      SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
        onPressed: uploading ? null : publish,
        child: const Text('انشر', style: TextStyle(color: Colors.white, fontSize: 18)))),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 20),
        child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.greenAccent, fontSize: 15))),
    ])));
}
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), pass = TextEditingController(),
      phone = TextEditingController(), code = TextEditingController();
  bool byPhone = false, isNew = false, loading = false;
  String? verificationId; String msg = '';
  Future<void> emailAuth() async {
    setState(() { loading = true; msg = ''; });
    try {
      if (isNew) { await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text.trim()); }
      else { await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.text.trim(), password: pass.text.trim()); }
    } on FirebaseAuthException catch (e) { setState(() => msg = e.message ?? 'وقع مشكل'); }
    if (mounted) setState(() => loading = false);
  }
  Future<void> sendCode() async {
    setState(() { loading = true; msg = ''; });
    await FirebaseAuth.instance.verifyPhoneNumber(phoneNumber: phone.text.trim(),
      verificationCompleted: (cred) async => await FirebaseAuth.instance.signInWithCredential(cred),
      verificationFailed: (e) { if (mounted) setState(() { loading = false; msg = e.message ?? 'رقم غير صحيح'; }); },
      codeSent: (id, _) { if (mounted) setState(() { loading = false; verificationId = id; msg = 'صيفطنا ليك كود في SMS'; }); },
      codeAutoRetrievalTimeout: (id) => verificationId = id);
  }
  InputDecoration deco(String label, String hint) => InputDecoration(labelText: label, hintText: hint,
    labelStyle: const TextStyle(color: Colors.grey), hintStyle: const TextStyle(color: Colors.grey),
    enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
    focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.purple)));
  Widget bigBtn(String text, Color color, VoidCallback? fn) => SizedBox(width: double.infinity, height: 50,
    child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: color), onPressed: fn,
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 18))));
  @override Widget build(BuildContext c) => Scaffold(backgroundColor: Colors.black,
    body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
      const SizedBox(height: 40),
      const Text('YassineGram', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
      const SizedBox(height: 30),
      Row(children: [
        Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: byPhone ? Colors.grey[800] : Colors.purple),
          onPressed: () => setState(() => byPhone = false), child: const Text('الإيميل', style: TextStyle(color: Colors.white)))),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: byPhone ? Colors.purple : Colors.grey[800]),
          onPressed: () => setState(() => byPhone = true), child: const Text('الهاتف', style: TextStyle(color: Colors.white)))),
      ]),
      const SizedBox(height: 24),
      if (!byPhone) ...[
        TextField(controller: email, keyboardType: TextInputType.emailAddress, style: const TextStyle(color: Colors.white), decoration: deco('الإيميل', 'example@gmail.com')),
        const SizedBox(height: 16),
        TextField(controller: pass, obscureText: true, style: const TextStyle(color: Colors.white), decoration: deco('كلمة السر', '6 حروف على الأقل')),
        const SizedBox(height: 24),
        bigBtn(isNew ? 'إنشاء حساب' : 'دخول', Colors.purple, loading ? null : emailAuth),
        TextButton(onPressed: () => setState(() => isNew = !isNew),
          child: Text(isNew ? 'عندك حساب؟ دخل' : 'ما عندكش حساب؟ صايب واحد', style: const TextStyle(color: Colors.purpleAccent))),
      ] else ...[
        TextField(controller: phone, keyboardType: TextInputType.phone, style: const TextStyle(color: Colors.white), decoration: deco('رقم الهاتف', '+2126XXXXXXXX')),
        const SizedBox(height: 16),
        bigBtn('صيفط الكود', Colors.purple, loading ? null : sendCode),
        if (verificationId != null) ...[
          const SizedBox(height: 16),
          TextField(controller: code, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: deco('الكود', '123456')),
          const SizedBox(height: 16),
          bigBtn('تأكيد الكود', Colors.green, loading ? null : () async {
            setState(() { loading = true; msg = ''; });
            try { await FirebaseAuth.instance.signInWithCredential(
              PhoneAuthProvider.credential(verificationId: verificationId!, smsCode: code.text.trim())); }
            on FirebaseAuthException catch (e) { setState(() => msg = e.message ?? 'الكود غلط'); }
            if (mounted) setState(() => loading = false);
          }),
        ],
      ],
      if (loading) const Padding(padding: EdgeInsets.only(top: 20), child: CircularProgressIndicator(color: Colors.white)),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 20),
        child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent, fontSize: 15))),
    ]))));
}
void showComments(BuildContext c, String postId) {
  final ctrl = TextEditingController();
  showModalBottomSheet(context: c, isScrollControlled: true, backgroundColor: Colors.grey[900],
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: SizedBox(height: 520, child: Column(children: [
        const Padding(padding: EdgeInsets.all(16),
          child: Text('التعليقات', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))),
        Expanded(child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('reels').doc(postId)
              .collection('comments').orderBy('createdAt').snapshots(),
          builder: (c, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: Colors.white));
            if (s.data!.docs.isEmpty) return const Center(
              child: Text('باقي ما كاين حتى تعليق، كن أول واحد', style: TextStyle(color: Colors.grey)));
            return ListView.builder(itemCount: s.data!.docs.length, itemBuilder: (c, i) {
              final d = s.data!.docs[i].data() as Map<String, dynamic>;
              return ListTile(leading: avatar(d['photo'], 18),
                title: Text('@${d['username'] ?? ''}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(d['text'] ?? '', style: const TextStyle(color: Colors.white70)));
            });
          })), 
        Padding(padding: const EdgeInsets.all(12), child: Row(children: [
          Expanded(child: TextField(controller: ctrl, style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(hintText: 'اكتب تعليق...', hintStyle: const TextStyle(color: Colors.grey),
              filled: true, fillColor: Colors.grey[800],
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
          IconButton(icon: const Icon(Icons.send, color: Colors.purpleAccent), onPressed: () async {
            final text = ctrl.text.trim();
            if (text.isEmpty) return;
            ctrl.clear();
            final d = await myData();
            await FirebaseFirestore.instance.collection('reels').doc(postId).collection('comments').add({
              'uid': FirebaseAuth.instance.currentUser!.uid,
              'username': d['username'] ?? '', 'photo': d['photo'], 'text': text,
              'createdAt': DateTime.now().millisecondsSinceEpoch});
          }),
        ])),
      ]))));
}
class VideoReel extends StatefulWidget {
  final Reel reel; const VideoReel({super.key, required this.reel});
  @override State<VideoReel> createState() => _VideoReelState();
}
class _VideoReelState extends State<VideoReel> {
  VideoPlayerController? controller;
  @override void initState() { super.initState();
    if (widget.reel.type == 'video') {
      controller = VideoPlayerController.networkUrl(Uri.parse(widget.reel.url));
      controller!.initialize().then((_) { controller!.setLooping(true); controller!.play(); if (mounted) setState(() {}); });
    }
  }
  @override void dispose() { controller?.dispose(); super.dispose(); }
  @override Widget build(BuildContext c) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    return Stack(fit: StackFit.expand, children: [
      if (widget.reel.type == 'image')
        Image.network(widget.reel.url, fit: BoxFit.contain)
      else if (controller != null && controller!.value.isInitialized)
        FittedBox(fit: BoxFit.contain, child: SizedBox(width: controller!.value.size.width,
          height: controller!.value.size.height, child: VideoPlayer(controller!)))
      else const Center(child: CircularProgressIndicator(color: Colors.white)),
      if (widget.reel.type == 'video') GestureDetector(onTap: () => setState(() =>
        controller!.value.isPlaying ? controller!.pause() : controller!.play())),
      Positioned(left: 16, bottom: 32, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
 Row(
  children: [
    GestureDetector(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => UserProfilePage(username: widget.reel.user)));
      },
      child: Text('@${widget.reel.user}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
    ),
    const SizedBox(width: 10),
    _FollowButton(username: widget.reel.user),
  ],
),
        const SizedBox(height: 6),
        Text(widget.reel.caption, style: const TextStyle(color: Colors.white, fontSize: 15))])),
      const SizedBox(height: 6),
Row(
  children: [
    const Icon(Icons.music_note, color: Colors.white, size: 16),
    const SizedBox(width: 4),
    Text(widget.reel['musicName'] ?? 'Original audio', style: const TextStyle(color: Colors.white, fontSize: 13)),
  ],
),
      Positioned(right: 16, bottom: 32, child: Column(children: [
        if (widget.reel.id.isEmpty) ...[
          const Icon(Icons.favorite_border, color: Colors.white, size: 36),
          const Text('0', style: TextStyle(color: Colors.white)),
        ] else ...[
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('reels').doc(widget.reel.id).snapshots(),
            builder: (c, s) {
              final d = s.data?.data() as Map<String, dynamic>?;
              final likes = ((d?['likes'] as List?) ?? []);
              final liked = likes.contains(myUid);
              return Column(children: [
                IconButton(icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                  color: liked ? Colors.red : Colors.white, size: 36),
                  onPressed: () => FirebaseFirestore.instance.collection('reels').doc(widget.reel.id).set({
                    'likes': liked ? FieldValue.arrayRemove([myUid]) : FieldValue.arrayUnion([myUid])
                  }, SetOptions(merge: true))),
                Text('${likes.length}', style: const TextStyle(color: Colors.white)),
              ]);
            }),
          const SizedBox(height: 14),
          IconButton(icon: const Icon(Icons.mode_comment_outlined, color: Colors.white, size: 34),
            onPressed: () => showComments(c, widget.reel.id)),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('reels').doc(widget.reel.id)
                .collection('comments').snapshots(),
            builder: (c, s) => Text('${s.data?.docs.length ?? 0}',
              style: const TextStyle(color: Colors.white))),
        ],
        _SaveButton(reelId: widget.reel.id),
        _ShareButton(reelId: widget.reel.id, videoUrl: widget.reel['videoUrl'] ?? ''),
      ])),
    ]);
  }
}
class MyProfilePage extends StatelessWidget {
  const MyProfilePage({super.key});
  Future<void> editUsername(BuildContext c, String current) async {
    final ctrl = TextEditingController(text: current);
    final name = await showDialog<String>(context: c, builder: (c) => AlertDialog(
      backgroundColor: Colors.grey[900],
      title: const Text('تبديل اسم المستخدم', style: TextStyle(color: Colors.white)),
      content: TextField(controller: ctrl, style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(hintText: 'username', hintStyle: TextStyle(color: Colors.grey))),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        TextButton(onPressed: () => Navigator.pop(c, ctrl.text.trim().toLowerCase()), child: const Text('حفظ'))]));
    if (name == null || name.length < 3) return;
    await FirebaseFirestore.instance.collection('users')
        .doc(FirebaseAuth.instance.currentUser!.uid).set({'username': name}, SetOptions(merge: true));
  }
  @override Widget build(BuildContext c) {
    final user = FirebaseAuth.instance.currentUser!;
    return Scaffold(backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('البروفيل والإعدادات')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (c, s) {
          final d = s.data?.data() as Map<String, dynamic>?;
          final username = d?['username'] as String? ?? '';
          return ListView(children: [
            const SizedBox(height: 24),
            Center(child: GestureDetector(onTap: pickProfilePhoto, child: avatar(d?['photo'], 50))),
            const SizedBox(height: 12),
            Center(child: Text('@$username', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))),
            Center(child: Text(user.email ?? user.phoneNumber ?? '', style: const TextStyle(color: Colors.grey))),
            const SizedBox(height: 16),
            ProfileStats(uid: user.uid),
            const SizedBox(height: 20),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('الريلات والتصاور ديالي، ضغط مطولا على أي واحد باش تمسحو',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))),
            const SizedBox(height: 10),
            PostsGrid(uid: user.uid),
            const SizedBox(height: 24),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('الإعدادات', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
            ListTile(leading: const Icon(Icons.photo_camera, color: Colors.white),
              title: const Text('تبديل تصويرة البروفيل', style: TextStyle(color: Colors.white)), onTap: pickProfilePhoto),
            ListTile(leading: const Icon(Icons.alternate_email, color: Colors.white),
              title: const Text('تبديل اسم المستخدم', style: TextStyle(color: Colors.white)),
              onTap: () => editUsername(c, username)),
            const ListTile(leading: Icon(Icons.info_outline, color: Colors.white),
              title: Text('حول التطبيق', style: TextStyle(color: Colors.white)),
              subtitle: Text('YassineGram - النسخة 1.0', style: TextStyle(color: Colors.grey))),
            const Divider(color: Colors.white24),
            ListTile(leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              onTap: () async {
                final yes = await showDialog<bool>(context: c, builder: (c) => AlertDialog(
                  backgroundColor: Colors.grey[900],
                  title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.white)),
                  content: const Text('متأكد بغيتي تخرج من الحساب؟', style: TextStyle(color: Colors.white70)),
                  actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    TextButton(onPressed: () => Navigator.pop(c, true),
                      child: const Text('خروج', style: TextStyle(color: Colors.redAccent)))]));
                if (yes == true) await FirebaseAuth.instance.signOut();
              }),
          ]);
        }));
  }
}
class UsernameGate extends StatelessWidget {
  const UsernameGate({super.key});
  @override Widget build(BuildContext c) => StreamBuilder<DocumentSnapshot>(
    stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).snapshots(),
    builder: (c, s) {
      if (!s.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      final name = (s.data!.data() as Map<String, dynamic>?)?['username'] as String?;
      return (name == null || name.isEmpty) ? const UsernameSetupPage() : const HomeShell();
    });
}

class UsernameSetupPage extends StatefulWidget {
  const UsernameSetupPage({super.key});
  @override State<UsernameSetupPage> createState() => _UsernameSetupPageState();
}
class _UsernameSetupPageState extends State<UsernameSetupPage> {
  final ctrl = TextEditingController(); bool saving = false; String? error;
  Future<void> save() async {
    final name = ctrl.text.trim().toLowerCase();
    if (name.length < 3) { setState(() => error = 'الاسم خاصو يكون 3 حروف على الأقل'); return; }
    setState(() { saving = true; error = null; });
    await FirebaseFirestore.instance.collection('users')
        .doc(FirebaseAuth.instance.currentUser!.uid).set({'username': name}, SetOptions(merge: true));
  }
  @override Widget build(BuildContext c) => Scaffold(body: Padding(padding: const EdgeInsets.all(24),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Text('اختار اسم المستخدم', style: TextStyle(fontSize: 24)),
      const SizedBox(height: 20),
      TextField(controller: ctrl, decoration: InputDecoration(
        labelText: 'Username', errorText: error, border: const OutlineInputBorder())),
      const SizedBox(height: 20),
      ElevatedButton(onPressed: saving ? null : save, child: Text(saving ? 'كيتحفظ...' : 'حفظ')),
    ])));
}
class FeedPage extends StatelessWidget {
  const FeedPage({super.key});
  @override Widget build(BuildContext c) => Scaffold(backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, elevation: 0,
      leading: IconButton(icon: const Icon(Icons.add, color: Colors.white, size: 30),
        onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const PublishPage()))),
      title: const Text('YassineGram', style: TextStyle(color: Colors.white,
        fontSize: 26, fontWeight: FontWeight.bold, fontStyle: FontStyle.italic)),
      actions: [IconButton(icon: const Icon(Icons.favorite_border, color: Colors.white, size: 28),
        onPressed: () => ScaffoldMessenger.of(c).showSnackBar(
          const SnackBar(content: Text('الإشعارات غادي نزيدوها من بعد'))))]),
    body: StreamBuilder<DocumentSnapshot>(
  stream: FirebaseFirestore.instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid)
      .snapshots(),
  builder: (c, userSnap) {
    if (userSnap.hasError) return Center(child: Text('Error: ${userSnap.error}'));
    if (!userSnap.hasData) return const Center(child: CircularProgressIndicator());

    final userData = userSnap.data!.data() as Map<String, dynamic>? ?? {};
    final following = List<String>.from(userData['following'] ?? []);
    final me = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('posts')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (c, s) {
        if (s.hasError) return Center(child: Text('Error: ${s.error}'));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());

        final docs = s.data!.docs.where((doc) {
          final d = doc.data() as Map<String, dynamic>;
          final owner = d['ownerUid'] as String? ?? '';
          return owner == me || following.contains(owner);
        }).toList();

        return ListView(children: [
          const StoriesRow(),
          const Divider(color: Colors.white24, height: 1),
          if (docs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('ماكاين حتى منشور دابا، نشر أول واحد من عندك',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white)),
            ),
          ...docs.map((d) => PostCard(doc: d)),
        ]);
      },
    );
  },
),
);
}
String timeAgo(Timestamp? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t.toDate());
  if (d.inMinutes < 1) return 'دابا';
  if (d.inMinutes < 60) return 'قبل ${d.inMinutes} دقيقة';
  if (d.inHours < 24) return 'قبل ${d.inHours} ساعة';
  return 'قبل ${d.inDays} يوم';
}

class PostCard extends StatelessWidget {
  final QueryDocumentSnapshot doc;
  const PostCard({super.key, required this.doc});
  @override Widget build(BuildContext c) {
    final d = doc.data() as Map<String, dynamic>;
    final me = FirebaseAuth.instance.currentUser!.uid;
    final owner = d['ownerUid'] as String? ?? '';
    final likes = List<String>.from(d['likes'] ?? []);
    final liked = likes.contains(me);
    final isVideo = d['type'] == 'video';
    final img = isVideo ? d['thumb'] : d['url'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          avatar(d['ownerPhoto'], 18), const SizedBox(width: 10),
          Expanded(child: Text(d['username'] ?? '', style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))),
                    if (owner != me) StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(me).snapshots(),
            builder: (c, s) {
              final following = List<String>.from(
                (s.data?.data() as Map<String, dynamic>?)?['following'] ?? []);
              final isF = following.contains(owner);
              return TextButton(
                style: TextButton.styleFrom(backgroundColor: isF ? Colors.white24 : Colors.blue,
                  foregroundColor: Colors.white, minimumSize: const Size(80, 32),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: () {
                  final users = FirebaseFirestore.instance.collection('users');
                  users.doc(me).update({'following': isF
                    ? FieldValue.arrayRemove([owner]) : FieldValue.arrayUnion([owner])});
                  users.doc(owner).update({'followers': isF
                    ? FieldValue.arrayRemove([me]) : FieldValue.arrayUnion([me])});
                },
                child: Text(isF ? 'Suivi' : 'Suivre'));
            }),
          const Icon(Icons.more_vert, color: Colors.white),
        ])),
      GestureDetector(
        onTap: isVideo ? () => Navigator.push(c,
          MaterialPageRoute(builder: (_) => const ReelsPage())) : null,
        onDoubleTap: () { if (!liked) doc.reference.update(
          {'likes': FieldValue.arrayUnion([me])}); },
        child: Stack(alignment: Alignment.center, children: [
          AspectRatio(aspectRatio: 4 / 5, child: img == null
            ? Container(color: Colors.white12)
            : Image.network(img, fit: BoxFit.cover, width: double.infinity)),
          if (isVideo) const Icon(Icons.play_circle_fill, color: Colors.white70, size: 70),
        ])),
            Row(children: [
        IconButton(icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
            color: liked ? Colors.red : Colors.white, size: 28),
          onPressed: () => doc.reference.update({'likes': liked
            ? FieldValue.arrayRemove([me]) : FieldValue.arrayUnion([me])})),
        IconButton(icon: const Icon(Icons.mode_comment_outlined, color: Colors.white, size: 26),
          onPressed: () => showPostComments(c, doc.id)),
        IconButton(icon: const Icon(Icons.send_outlined, color: Colors.white, size: 26),
          onPressed: () => ScaffoldMessenger.of(c).showSnackBar(
            const SnackBar(content: Text('المشاركة غادي نزيدوها من بعد')))),
        const Spacer(),
        IconButton(icon: const Icon(Icons.bookmark_border, color: Colors.white, size: 28),
          onPressed: () {}),
      ]),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${likes.length} J\'aime', style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold)),
          if ((d['caption'] ?? '').toString().isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 4),
            child: RichText(text: TextSpan(children: [
              TextSpan(text: '${d['username']}  ', style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
              TextSpan(text: d['caption'], style: const TextStyle(color: Colors.white)),
            ]))),
          Padding(padding: const EdgeInsets.only(top: 4, bottom: 14),
            child: Text(timeAgo(d['createdAt'] as Timestamp?),
              style: const TextStyle(color: Colors.white54, fontSize: 12))),
        ])),
    ]);
  }
}
void showPostComments(BuildContext c, String postId) {
  final ctrl = TextEditingController();
  final me = FirebaseAuth.instance.currentUser!.uid;
  final ref = FirebaseFirestore.instance.collection('posts').doc(postId).collection('comments');
  showModalBottomSheet(context: c, isScrollControlled: true,
    backgroundColor: const Color(0xFF1C1C1C),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: SizedBox(height: MediaQuery.of(c).size.height * 0.7,
        child: Column(children: [
          const Padding(padding: EdgeInsets.all(14),
            child: Text('التعليقات', style: TextStyle(color: Colors.white,
              fontWeight: FontWeight.bold, fontSize: 16))),
          Expanded(child: StreamBuilder<QuerySnapshot>(
            stream: ref.orderBy('createdAt').snapshots(),
            builder: (c, s) {
              if (!s.hasData) return const Center(
                child: CircularProgressIndicator(color: Colors.white));
              if (s.data!.docs.isEmpty) return const Center(child: Text(
                'ما كاين حتى تعليق، كون أول واحد',
                style: TextStyle(color: Colors.white54)));
              return ListView(children: s.data!.docs.map((doc) {
                final d = doc.data() as Map<String, dynamic>;
                return ListTile(leading: avatar(d['photo'], 16),
                  title: Text(d['username'] ?? '', style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text(d['text'] ?? '',
                    style: const TextStyle(color: Colors.white)));
              }).toList());
            })),
          Padding(padding: const EdgeInsets.all(10), child: Row(children: [
            Expanded(child: TextField(controller: ctrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(hintText: 'زيد تعليق...',
                hintStyle: TextStyle(color: Colors.white54),
                border: InputBorder.none))),
            IconButton(icon: const Icon(Icons.send, color: Colors.blue),
              onPressed: () async {
                final text = ctrl.text.trim();
                if (text.isEmpty) return;
                ctrl.clear();
                final my = await FirebaseFirestore.instance
                  .collection('users').doc(me).get();
                final md = my.data() ?? {};
                await ref.add({'uid': me, 'username': md['username'] ?? '',
                  'photo': md['photo'], 'text': text,
                  'createdAt': FieldValue.serverTimestamp()});
              }),
          ])),
        ]))));
}
class UserProfilePage extends StatelessWidget {
  final String username;
  const UserProfilePage({super.key, required this.username});

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, title: Text(username, style: const TextStyle(color: Colors.white))),
      body: FutureBuilder<QuerySnapshot>(
        future: FirebaseFirestore.instance.collection('users').where('username', isEqualTo: username).limit(1).get(),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.docs.isEmpty) return const Center(child: Text('User not found', style: TextStyle(color: Colors.white)));
          final doc = snap.data!.docs.first;
          final data = doc.data() as Map<String, dynamic>;
          final targetUid = doc.id;
          final followers = (data['followers'] ?? []) as List;
          final isFollowing = followers.contains(myUid);
          final isMe = targetUid == myUid;
          return Column(
            children: [
              const SizedBox(height: 20),
              CircleAvatar(radius: 45, backgroundImage: (data['photo'] ?? '') != '' ? NetworkImage(data['photo']) : null, child: (data['photo'] ?? '') == '' ? const Icon(Icons.person, size: 45) : null),
              const SizedBox(height: 10),
              Text('@$username', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              Text(data['bio'] ?? '', style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 12),
              Text('${followers.length} followers', style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 12),
              if (!isMe)
                ElevatedButton(
                  onPressed: () async {
                    if (isFollowing) {
                      await FirebaseFirestore.instance.collection('users').doc(targetUid).update({'followers': FieldValue.arrayRemove([myUid])});
                      await FirebaseFirestore.instance.collection('users').doc(myUid).update({'following': FieldValue.arrayRemove([targetUid])});
                    } else {
                      await FirebaseFirestore.instance.collection('users').doc(targetUid).update({'followers': FieldValue.arrayUnion([myUid])});
                      await FirebaseFirestore.instance.collection('users').doc(myUid).update({'following': FieldValue.arrayUnion([targetUid])});
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: isFollowing ? Colors.grey[800] : Colors.blue),
                  child: Text(isFollowing ? 'Following' : 'Suivre', style: const TextStyle(color: Colors.white)),
                ),
            ],
          );
        },
      ),
    );
  }
}
class _FollowButton extends StatelessWidget {
  final String username;
  const _FollowButton({required this.username});
  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance.collection('users').where('username', isEqualTo: username).limit(1).get(),
      builder: (c, snap) {
        if (!snap.hasData || snap.data!.docs.isEmpty) return const SizedBox();
        final doc = snap.data!.docs.first;
        final targetUid = doc.id;
        if (targetUid == myUid) return const SizedBox();
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(targetUid).snapshots(),
          builder: (c2, s2) {
            if (!s2.hasData) return const SizedBox();
            final followers = ((s2.data!.data() as Map<String, dynamic>)['followers'] ?? []) as List;
            final isFollowing = followers.contains(myUid);
            return GestureDetector(
              onTap: () async {
                if (isFollowing) {
                  await FirebaseFirestore.instance.collection('users').doc(targetUid).update({'followers': FieldValue.arrayRemove([myUid])});
                  await FirebaseFirestore.instance.collection('users').doc(myUid).update({'following': FieldValue.arrayRemove([targetUid])});
                } else {
                  await FirebaseFirestore.instance.collection('users').doc(targetUid).update({'followers': FieldValue.arrayUnion([myUid])});
                  await FirebaseFirestore.instance.collection('users').doc(myUid).update({'following': FieldValue.arrayUnion([targetUid])});
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: isFollowing ? Colors.grey[800] : Colors.blue, borderRadius: BorderRadius.circular(20)),
                child: Text(isFollowing ? 'Following' : 'Suivre', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              ),
            );
          },
        );
      },
    );
  }
}
class _SaveButton extends StatelessWidget {
  final String reelId;
  const _SaveButton({required this.reelId});
  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(myUid).snapshots(),
      builder: (c, s) {
        if (!s.hasData) return const Icon(Icons.bookmark_border, color: Colors.white, size: 30);
        final data = s.data!.data() as Map<String, dynamic>;
        final saved = ((data['savedReels'] ?? []) as List).contains(reelId);
        return Column(
          children: [
            IconButton(
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? Colors.yellow : Colors.white, size: 30),
              onPressed: () async {
                if (saved) {
                  await FirebaseFirestore.instance.collection('users').doc(myUid).update({'savedReels': FieldValue.arrayRemove([reelId])});
                } else {
                  await FirebaseFirestore.instance.collection('users').doc(myUid).update({'savedReels': FieldValue.arrayUnion([reelId])});
                }
              },
            ),
            const Text('Save', style: TextStyle(color: Colors.white, fontSize: 12)),
          ],
        );
      },
    );
  }
}
class _ShareButton extends StatelessWidget {
  final String reelId;
  final String videoUrl;
  const _ShareButton({required this.reelId, required this.videoUrl});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('reels').doc(reelId).snapshots(),
      builder: (c, s) {
        final count = (s.data?.data() as Map<String, dynamic>?)?['shares'] ?? 0;
        return Column(
          children: [
            IconButton(
              icon: const Icon(Icons.send, color: Colors.white, size: 30),
              onPressed: () async {
                await FirebaseFirestore.instance.collection('reels').doc(reelId).update({'shares': FieldValue.increment(1)});
                await Share.share('شوف هاد الريل 🔥\n$videoUrl');
              },
            ),
            Text('$count', style: const TextStyle(color: Colors.white, fontSize: 12)),
          ],
        );
      },
    );
  }
}
