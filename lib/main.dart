import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  runApp(const BlockMusic());
}

class BlockMusic extends StatelessWidget {
  const BlockMusic({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const MusicHome(),
    );
  }
}

class MusicHome extends StatefulWidget {
  const MusicHome({super.key});

  @override
  State<MusicHome> createState() => _MusicHomeState();
}

class _MusicHomeState extends State<MusicHome> {
  final AudioPlayer player = AudioPlayer();
  String song = 'Selecciona tu música';
  bool playing = false;

  Future<void> selectMusic() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
    );

    if (result != null && result.files.single.path != null) {
      final path = result.files.single.path!;
      await player.setFilePath(path);
      await player.play();

      setState(() {
        song = result.files.single.name;
        playing = true;
      });
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050609),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 25),
              const Text(
                'BLOCK MUSIC',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
              const Text(
                'YOUR MUSIC. YOUR BLOCK.',
                style: TextStyle(
                  color: Colors.white38,
                  letterSpacing: 2,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              Center(
                child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(45),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF202B40),
                        Color(0xFF080B12),
                        Color(0xFF111827),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: Colors.white24,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x553B82F6),
                        blurRadius: 45,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.graphic_eq_rounded,
                    size: 110,
                    color: Color(0xFF60A5FA),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                song,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 25),
              StreamBuilder<Duration>(
                stream: player.positionStream,
                builder: (context, snapshot) {
                  final position = snapshot.data ?? Duration.zero;
                  final total = player.duration ?? Duration.zero;
                  final max = total.inMilliseconds.toDouble();
                  final value = position.inMilliseconds
                      .toDouble()
                      .clamp(0.0, max > 0 ? max : 1.0);

                  return Column(
                    children: [
                      Slider(
                        value: value,
                        max: max > 0 ? max : 1,
                        activeColor: const Color(0xFF60A5FA),
                        onChanged: (v) {
                          player.seek(
                            Duration(milliseconds: v.toInt()),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    iconSize: 35,
                    onPressed: () {},
                    icon: const Icon(Icons.shuffle),
                  ),
                  IconButton(
                    iconSize: 40,
                    onPressed: () {
                      player.seek(Duration.zero);
                    },
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF60A5FA).withOpacity(0.2),
                      border: Border.all(
                        color: const Color(0xFF60A5FA),
                      ),
                    ),
                    child: IconButton(
                      iconSize: 42,
                      onPressed: () async {
                        if (playing) {
                          await player.pause();
                        } else {
                          await player.play();
                        }
                        setState(() {
                          playing = !playing;
                        });
                      },
                      icon: Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    iconSize: 40,
                    onPressed: () {},
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  IconButton(
                    iconSize: 35,
                    onPressed: () {},
                    icon: const Icon(Icons.repeat),
                  ),
                ],
              ),
              const SizedBox(height: 35),
              SizedBox(
                width: double.infinity,
                height: 58,
                child: ElevatedButton.icon(
                  onPressed: selectMusic,
                  icon: const Icon(Icons.library_music_rounded),
                  label: const Text('ABRIR MI MÚSICA'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF17243A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(
                        color: Color(0xFF60A5FA),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
