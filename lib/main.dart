import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: const FirebaseOptions(
    apiKey: 'AIzaSyB1fkFYVbrweEZnNJfAmAShFN3fYM8jDxU',
    appId: '1:621561207728:android:062158b9a3e4ea5f71d475',
    messagingSenderId: '621561207728',
    projectId: 'myapp-e8db9',
    storageBucket: 'myapp-e8db9.firebasestorage.app',
  ));
  runApp(const MyApp());
}

Future<void> pickProfilePhoto() async {
  final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 70);
  if (picked == null) return;
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;
  final bytes = await picked.readAsBytes();
  await FirebaseFirestore.instance.collection('users').doc(user.uid).set({'photo': base64Encode(bytes)}, SetOptions(merge: true));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(backgroundColor: Colors.black, body: Center(child: CircularProgressIndicator(color: Colors.white)));
          }
          return snap.hasData ? const UsernameGate() : const LoginPage();
        },
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;
  final pages = const [ReelsPage(), SearchPage(), PublishPage(), MyProfilePage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.black,
        selectedItemColor: Colors.purpleAccent,
        unselectedItemColor: Colors.white70,
        type: BottomNavigationBarType.fixed,
        currentIndex: index,
        onTap: (i) => setState(() => index = i),
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
          const BottomNavigationBarItem(icon: Icon(Icons.search), label: 'البحث'),
          const BottomNavigationBarItem(icon: Icon(Icons.add_box_outlined), label: 'النشر'),
          BottomNavigationBarItem(
            icon: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).snapshots(),
              builder: (context, snap) {
                final data = snap.data?.data() as Map<String, dynamic>?;
                final photo = data?['photo'] as String?;
                return CircleAvatar(radius: 13, backgroundColor: Colors.purple,
                  backgroundImage: photo == null ? null : MemoryImage(base64Decode(photo)),
                  child: photo == null ? const Icon(Icons.person, color: Colors.white, size: 16) : null);
              },
            ),
            label: 'البروفيل',
          ),
        ],
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('البحث')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            style: const TextStyle(color: Colors.white),
            onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'قلب على اسم مستخدم...',
              hintStyle: const TextStyle(color: Colors.grey),
              prefixIcon: const Icon(Icons.search, color: Colors.grey),
              filled: true,
              fillColor: Colors.grey[900],
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('users').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: Colors.white));
            final myUid = FirebaseAuth.instance.currentUser!.uid;
            final users = snap.data!.docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final username = (data['username'] as String? ?? '').toLowerCase();
              return doc.id != myUid && username.isNotEmpty && (query.isEmpty || username.contains(query));
            }).toList();
            if (users.isEmpty) {
              return const Center(child: Text('ما لقينا حتى مستخدم', style: TextStyle(color: Colors.grey, fontSize: 16)));
            }
            return ListView.builder(
              itemCount: users.length,
              itemBuilder: (context, i) {
                final data = users[i].data() as Map<String, dynamic>;
                final username = data['username'] as String? ?? '';
                final photo = data['photo'] as String?;
                return ListTile(
                  leading: CircleAvatar(radius: 24, backgroundColor: Colors.purple,
                    backgroundImage: photo == null ? null : MemoryImage(base64Decode(photo)),
                    child: photo == null ? const Icon(Icons.person, color: Colors.white) : null),
                  title: Text('@$username', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => UserProfilePage(username: username, photo: photo))),
                );
              },
            );
          },
        )),
      ]),
    );
  }
}

class UserProfilePage extends StatelessWidget {
  final String username;
  final String? photo;
  const UserProfilePage({super.key, required this.username, this.photo});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text('@$username')),
      body: Column(children: [
        const SizedBox(height: 24),
        CircleAvatar(radius: 45, backgroundColor: Colors.purple,
          backgroundImage: photo == null ? null : MemoryImage(base64Decode(photo!)),
          child: photo == null ? const Icon(Icons.person, color: Colors.white, size: 45) : null),
        const SizedBox(height: 12),
        Text('@$username', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 24),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Column(children: [Text('0', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), Text('Reels', style: TextStyle(color: Colors.grey))]),
          Column(children: [Text('0', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), Text('Followers', style: TextStyle(color: Colors.grey))]),
          Column(children: [Text('0', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), Text('Following', style: TextStyle(color: Colors.grey))]),
        ]),
      ]),
    );
  }
}

class PublishPage extends StatelessWidget {
  const PublishPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('نشر ريل')),
      body: const Center(child: Text('قريبا: اختار فيديو من هاتفك وانشرو', style: TextStyle(color: Colors.white, fontSize: 18))),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final pass = TextEditingController();
  final phone = TextEditingController();
  final code = TextEditingController();
  bool byPhone = false, isNew = false, loading = false;
  String? verificationId;
  String msg = '';

  Future<void> emailAuth() async {
    setState(() { loading = true; msg = ''; });
    try {
      if (isNew) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text.trim());
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.text.trim(), password: pass.text.trim());
      }
    } on FirebaseAuthException catch (e) {
      setState(() => msg = e.message ?? 'وقع مشكل، عاود المحاولة');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> sendCode() async {
    setState(() { loading = true; msg = ''; });
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone.text.trim(),
      verificationCompleted: (cred) async => await FirebaseAuth.instance.signInWithCredential(cred),
      verificationFailed: (e) { if (mounted) setState(() { loading = false; msg = e.message ?? 'رقم غير صحيح'; }); },
      codeSent: (id, _) { if (mounted) setState(() { loading = false; verificationId = id; msg = 'صيفطنا ليك كود في SMS'; }); },
      codeAutoRetrievalTimeout: (id) => verificationId = id,
    );
  }

  Future<void> verifyCode() async {
    setState(() { loading = true; msg = ''; });
    try {
      final cred = PhoneAuthProvider.credential(verificationId: verificationId!, smsCode: code.text.trim());
      await FirebaseAuth.instance.signInWithCredential(cred);
    } on FirebaseAuthException catch (e) {
      setState(() => msg = e.message ?? 'الكود غلط');
    }
    if (mounted) setState(() => loading = false);
  }

  InputDecoration deco(String label, String hint) => InputDecoration(
    labelText: label, hintText: hint,
    labelStyle: const TextStyle(color: Colors.grey),
    hintStyle: const TextStyle(color: Colors.grey),
    enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
    focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.purple)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const SizedBox(height: 40),
          const Text('YassineGram', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
          const SizedBox(height: 30),
          Row(children: [
            Expanded(child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: byPhone ? Colors.grey[800] : Colors.purple),
              onPressed: () => setState(() => byPhone = false),
              child: const Text('الإيميل', style: TextStyle(color: Colors.white)),
            )),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: byPhone ? Colors.purple : Colors.grey[800]),
              onPressed: () => setState(() => byPhone = true),
              child: const Text('الهاتف', style: TextStyle(color: Colors.white)),
            )),
          ]),
          const SizedBox(height: 24),
          if (!byPhone) ...[
            TextField(controller: email, keyboardType: TextInputType.emailAddress, style: const TextStyle(color: Colors.white), decoration: deco('الإيميل', 'example@gmail.com')),
            const SizedBox(height: 16),
            TextField(controller: pass, obscureText: true, style: const TextStyle(color: Colors.white), decoration: deco('كلمة السر', '6 حروف على الأقل')),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
              onPressed: loading ? null : emailAuth,
              child: Text(isNew ? 'إنشاء حساب' : 'دخول', style: const TextStyle(color: Colors.white, fontSize: 18)),
            )),
            TextButton(onPressed: () => setState(() => isNew = !isNew),
              child: Text(isNew ? 'عندك حساب؟ دخل' : 'ما عندكش حساب؟ صايب واحد', style: const TextStyle(color: Colors.purpleAccent))),
          ] else ...[
            TextField(controller: phone, keyboardType: TextInputType.phone, style: const TextStyle(color: Colors.white), decoration: deco('رقم الهاتف', '+2126XXXXXXXX')),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
              onPressed: loading ? null : sendCode,
              child: const Text('صيفط الكود', style: TextStyle(color: Colors.white, fontSize: 18)),
            )),
            if (verificationId != null) ...[
              const SizedBox(height: 16),
              TextField(controller: code, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: deco('الكود', '123456')),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: loading ? null : verifyCode,
                child: const Text('تأكيد الكود', style: TextStyle(color: Colors.white, fontSize: 18)),
              )),
            ],
          ],
          if (loading) const Padding(padding: EdgeInsets.only(top: 20), child: CircularProgressIndicator(color: Colors.white)),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 20),
            child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent, fontSize: 15))),
        ]),
      )),
    );
  }
}

class Reel {
  final String user, caption, url;
  const Reel(this.user, this.caption, this.url);
}

const reels = [
  Reel('Yassine', 'أول ريل ديالي', 'VID_20261120_152857_988.mp4'),
  Reel('Sara', 'فيديو تجريبي', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4'),
  Reel('Omar', 'ريل آخر', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4'),
];

class ReelsPage extends StatelessWidget {
  const ReelsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(scrollDirection: Axis.vertical, itemCount: reels.length,
          itemBuilder: (context, i) => VideoReel(reel: reels[i])),
        Positioned(top: 52, left: 16, child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).snapshots(),
          builder: (context, snap) {
            final data = snap.data?.data() as Map<String, dynamic>?;
            final username = data?['username'] as String? ?? '';
            final photo = data?['photo'] as String?;
            return Row(mainAxisSize: MainAxisSize.min, children: [
              CircleAvatar(radius: 18, backgroundColor: Colors.white24,
                backgroundImage: photo == null ? null : MemoryImage(base64Decode(photo)),
                child: photo == null ? const Icon(Icons.person, color: Colors.white, size: 20) : null),
              const SizedBox(width: 8),
              Text('@$username', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            ]);
          },
        )),
      ]),
    );
  }
}

class VideoReel extends StatefulWidget {
  final Reel reel;
  const VideoReel({super.key, required this.reel});
  @override
  State<VideoReel> createState() => _VideoReelState();
}

class _VideoReelState extends State<VideoReel> {
  late VideoPlayerController controller;
  bool liked = false;
  int likes = 0;

  @override
  void initState() {
    super.initState();
    controller = widget.reel.url.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(widget.reel.url))
        : VideoPlayerController.asset(widget.reel.url);
    controller.initialize().then((_) {
      controller.setLooping(true);
      controller.play();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      if (controller.value.isInitialized)
        FittedBox(fit: BoxFit.contain, child: SizedBox(
          width: controller.value.size.width, height: controller.value.size.height,
          child: VideoPlayer(controller)))
      else
        const Center(child: CircularProgressIndicator(color: Colors.white)),
      GestureDetector(onTap: () => setState(() {
        controller.value.isPlaying ? controller.pause() : controller.play();
      })),
      Positioned(left: 16, bottom: 32, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => ProfilePage(user: widget.reel.user, caption: widget.reel.caption))),
          child: Text(widget.reel.user, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 6),
        Text(widget.reel.caption, style: const TextStyle(color: Colors.white, fontSize: 15)),
      ])),
      Positioned(right: 16, bottom: 32, child: Column(children: [
        IconButton(
          icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? Colors.red : Colors.white, size: 36),
          onPressed: () => setState(() { liked = !liked; likes += liked ? 1 : -1; }),
        ),
        Text('$likes', style: const TextStyle(color: Colors.white)),
      ])),
    ]);
  }
}

class ProfilePage extends StatelessWidget {
  final String user, caption;
  const ProfilePage({super.key, required this.user, required this.caption});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(user)),
      body: Column(children: [
        const SizedBox(height: 24),
        CircleAvatar(radius: 45, backgroundColor: Colors.purple,
          child: Text(user[0], style: const TextStyle(color: Colors.white, fontSize: 36))),
        const SizedBox(height: 12),
        Text(user, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        Text('@${user.toLowerCase()}', style: const TextStyle(color: Colors.grey, fontSize: 16)),
        const SizedBox(height: 12),
        Text(caption, style: const TextStyle(color: Colors.white, fontSize: 16)),
        const SizedBox(height: 24),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Column(children: [Text('1', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), Text('Reels', style: TextStyle(color: Colors.grey))]),
          Column(children: [Text('0', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), Text('Followers', style: TextStyle(color: Colors.grey))]),
          Column(children: [Text('0', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)), Text('Following', style: TextStyle(color: Colors.grey))]),
        ]),
      ]),
    );
  }
}

class MyProfilePage extends StatelessWidget {
  const MyProfilePage({super.key});

  Future<void> editUsername(BuildContext context, String current) async {
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('تبديل اسم المستخدم', style: TextStyle(color: Colors.white)),
        content: TextField(controller: controller, style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintText: 'username', hintStyle: TextStyle(color: Colors.grey))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, controller.text.trim().toLowerCase()), child: const Text('حفظ')),
        ],
      ),
    );
    if (name == null || name.length < 3) return;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await FirebaseFirestore.instance.collection('users').doc(uid).set({'username': name}, SetOptions(merge: true));
  }

  Future<void> confirmLogout(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.white)),
        content: const Text('متأكد بغيتي تخرج من الحساب؟', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, true),
            child: const Text('خروج', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (yes != true) return;
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('البروفيل والإعدادات')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snap) {
          final data = snap.data?.data() as Map<String, dynamic>?;
          final username = data?['username'] as String? ?? '';
          final photo = data?['photo'] as String?;
          return ListView(children: [
            const SizedBox(height: 24),
            Center(child: GestureDetector(
              onTap: pickProfilePhoto,
              child: CircleAvatar(radius: 50, backgroundColor: Colors.purple,
                backgroundImage: photo == null ? null : MemoryImage(base64Decode(photo)),
                child: photo == null ? const Icon(Icons.person, color: Colors.white, size: 50) : null),
            )),
            const SizedBox(height: 12),
            Center(child: Text('@$username', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))),
            Center(child: Text(user.email ?? user.phoneNumber ?? '', style: const TextStyle(color: Colors.grey))),
            const SizedBox(height: 8),
            const Center(child: Text('ضغط على التصويرة باش تبدلها', style: TextStyle(color: Colors.grey, fontSize: 13))),
            const SizedBox(height: 24),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('الإعدادات', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
            ListTile(leading: const Icon(Icons.photo_camera, color: Colors.white),
              title: const Text('تبديل تصويرة البروفيل', style: TextStyle(color: Colors.white)), onTap: pickProfilePhoto),
            ListTile(leading: const Icon(Icons.alternate_email, color: Colors.white),
              title: const Text('تبديل اسم المستخدم', style: TextStyle(color: Colors.white)),
              onTap: () => editUsername(context, username)),
            const ListTile(leading: Icon(Icons.info_outline, color: Colors.white),
              title: Text('حول التطبيق', style: TextStyle(color: Colors.white)),
              subtitle: Text('YassineGram - النسخة 1.0', style: TextStyle(color: Colors.grey))),
            const Divider(color: Colors.white24),
            ListTile(leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              onTap: () => confirmLogout(context)),
          ]);
        },
      ),
    );
  }
}

class UsernameGate extends StatelessWidget {
  const UsernameGate({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final data = snap.data!.data() as Map<String, dynamic>?;
        final username = data?['username'] as String?;
        if (username == null || username.isEmpty) return const UsernameSetupPage();
        return const HomeShell();
      },
    );
  }
}

class UsernameSetupPage extends StatefulWidget {
  const UsernameSetupPage({super.key});
  @override
  State<UsernameSetupPage> createState() => _UsernameSetupPageState();
}

class _UsernameSetupPageState extends State<UsernameSetupPage> {
  final _controller = TextEditingController();
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final username = _controller.text.trim().toLowerCase();
    if (username.length < 3) { setState(() => _error = 'الاسم خاصو يكون 3 حروف على الأقل'); return; }
    setState(() { _saving = true; _error = null; });
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await FirebaseFirestore.instance.collection('users').doc(uid).set({'username': username}, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('اختار اسم المستخدم', style: TextStyle(fontSize: 24)),
        const SizedBox(height: 20),
        TextField(controller: _controller, decoration: InputDecoration(
          labelText: 'Username', errorText: _error, border: const OutlineInputBorder())),
        const SizedBox(height: 20),
        ElevatedButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'كيتحفظ...' : 'حفظ')),
      ]),
    ));
  }
}
