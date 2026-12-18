import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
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
    ['Yassine', 'أول ريل ديالي', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4'],
    ['Sara', 'مرحبا بكم في YassineGram', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4'],
    ['Omar', 'تطبيق مغربي جديد', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4'],
    ['Yassine', 'الريل الثاني ديالي', 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4'],
  ];

  final chats = ['Sara', 'Omar', 'Khadija', 'Mehdi'];

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (page == 0) {
      body = PageView.builder(
        scrollDirection: Axis.vertical,
        itemCount: reels.length,
        itemBuilder: (c, i) => Stack(
          fit: StackFit.expand,
          children: [
            VideoReel(url: reels[i][2]),
            Positioned(
              left: 16,
              bottom: 30,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('@${reels[i][0]}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  Text(reels[i][1], style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
            Positioned(
              right: 12,
              bottom: 30,
              child: Column(
                children: [
                  IconButton(
                    icon: Icon(Icons.favorite, size: 40, color: liked ? Colors.red : Colors.white),
                    onPressed: () => setState(() {
                      liked = !liked;
                      likes += liked ? 1 : -1;
                    }),
                  ),
                  Text('$likes likes'),
                ],
              ),
            ),
          ],
        ),
      );
    } else if (page == 1) {
      body = ListView.builder(
        itemCount: chats.length,
        itemBuilder: (c, i) => ListTile(
          leading: CircleAvatar(child: Text(chats[i][0])),
          title: Text(chats[i]),
          subtitle: const Text('سلام! كيف داير؟'),
        ),
      );
    } else {
      body = const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(radius: 50, child: Icon(Icons.person, size: 50)),
            SizedBox(height: 16),
            Text('@Yassine', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            Text('صانع YassineGram'),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('YassineGram')),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: page,
        onDestinationSelected: (i) => setState(() => page = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.play_circle), label: 'Reels'),
          NavigationDestination(icon: Icon(Icons.chat), label: 'Chats'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class VideoReel extends StatefulWidget {
  final String url;
  const VideoReel({super.key, required this.url});
  @override
  State<VideoReel> createState() => _VideoReelState();
}

class _VideoReelState extends State<VideoReel> {
  late VideoPlayerController controller;

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        controller.setLooping(true);
        controller.play();
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return GestureDetector(
      onTap: () => setState(() {
        controller.value.isPlaying ? controller.pause() : controller.play();
      }),
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
