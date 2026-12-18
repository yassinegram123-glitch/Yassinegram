import 'package:flutter/material.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'YassineGram',
      theme: ThemeData.dark(),
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int page = 0;
  int likes = 0;
  bool liked = false;
  final reels = [
    ['Yassine', 'أول ريل ديالي', Colors.purple],
    ['Sara', 'مرحبا بكم في YassineGram', Colors.pink],
    ['Omar', 'تطبيق مغربي جديد', Colors.orange],
    ['Yassine', 'الريل الثاني ديالي', Colors.green],
  ];
  final chats = ['Sara', 'Omar', 'Khadija', 'Mehdi'];

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (page == 0) {
      body = PageView.builder(
        scrollDirection: Axis.vertical,
        itemCount: reels.length,
        itemBuilder: (c, i) => Container(
decoration: BoxDecoration(
  image: DecorationImage(
    image: NetworkImage('https://picsum.photos/seed/yassine$i/600/900'),
    fit: BoxFit.cover,
  ),
),
          child: Center(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.play_circle, size: 90),
              Text('@${reels[i][0]}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              Text('${reels[i][1]}', style: const TextStyle(fontSize: 20)),
              const SizedBox(height: 20),
              IconButton(
                icon: Icon(Icons.favorite, size: 40, color: liked ? Colors.red : Colors.white),
                onPressed: () => setState(() { liked = !liked; likes += liked ? 1 : -1; }),
              ),
              Text('$likes likes'),
            ],
          )),
        ),
      );
    } else if (page == 1) {
      body = ListView.builder(
        itemCount: chats.length,
        itemBuilder: (c, i) => ListTile(
          leading: CircleAvatar(child: Text(chats[i][0])),
          title: Text(chats[i]),
          subtitle: const Text('سلام، شنو خبارك؟'),
          onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => Chat(name: chats[i]))),
        ),
      );
    } else {
      body = Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircleAvatar(radius: 50, backgroundColor: Colors.purple, child: Text('Y', style: TextStyle(fontSize: 40))),
          const SizedBox(height: 16),
          const Text('Yassine', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const Text('@yassine • صاحب YassineGram'),
          const SizedBox(height: 20),
          Text('الريلات: 2    المتابعين: 100    اللايكات: $likes', style: const TextStyle(fontSize: 18)),
        ],
      ));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('YassineGram')),
      body: body,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: page,
        onTap: (i) => setState(() => page = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.video_library), label: 'Reels'),
          BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'Chats'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class Chat extends StatefulWidget {
  final String name;
  const Chat({super.key, required this.name});
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  final msgs = ['سلام ياسين', 'مرحبا، هادا التطبيق ديالي'];
  final ctrl = TextEditingController();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Column(children: [
        Expanded(child: ListView.builder(
          itemCount: msgs.length,
          itemBuilder: (c, i) => Align(
            alignment: i.isEven ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: i.isEven ? Colors.grey[800] : Colors.purple, borderRadius: BorderRadius.circular(16)),
              child: Text(msgs[i]),
            ),
          ),
        )),
        Row(children: [
          Expanded(child: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'كتب رسالة...'))),
          IconButton(icon: const Icon(Icons.send), onPressed: () {
            if (ctrl.text.isNotEmpty) setState(() { msgs.add(ctrl.text); ctrl.clear(); });
          }),
        ]),
      ]),
    );
  }
}
