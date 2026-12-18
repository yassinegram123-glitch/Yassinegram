import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ReelsPage(),
    );
  }
}

class Reel {
  final String user;
  final String caption;
  final String url;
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
      body: PageView.builder(
        scrollDirection: Axis.vertical,
        itemCount: reels.length,
        itemBuilder: (context, i) => VideoReel(reel: reels[i]),
      ),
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
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (controller.value.isInitialized)
          FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: controller.value.size.width,
              height: controller.value.size.height,
              child: VideoPlayer(controller),
            ),
          )
        else
          const Center(child: CircularProgressIndicator(color: Colors.white)),
        GestureDetector(
          onTap: () => setState(() {
            controller.value.isPlaying ? controller.pause() : controller.play();
          }),
        ),
        Positioned(
          left: 16,
          bottom: 32,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.reel.user,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(widget.reel.caption,
                  style: const TextStyle(color: Colors.white, fontSize: 15)),
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 32,
          child: Column(
            children: [
              IconButton(
                icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                    color: liked ? Colors.red : Colors.white, size: 36),
                onPressed: () => setState(() {
                  liked = !liked;
                  likes += liked ? 1 : -1;
                }),
              ),
              Text('$likes', style: const TextStyle(color: Colors.white)),
            ],
          ),
        ),
      ],
    );
  }
}
