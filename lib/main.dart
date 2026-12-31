import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.blockmusic.audio',
    androidNotificationChannelName: 'BLOCK MUSIC',
    androidNotificationOngoing: true,
  );
  runApp(const BlockMusicApp());
}

const Color bg = Color(0xFF050609);
const Color panel = Color(0xFF101725);
const Color blue = Color(0xFF60A5FA);

class BlockMusicApp extends StatelessWidget {
  const BlockMusicApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BLOCK MUSIC',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(primary: blue, surface: panel),
      useMaterial3: true,
    ),
    home: const MusicHome(),
  );
}

class MusicHome extends StatefulWidget {
  const MusicHome({super.key});
  @override
  State<MusicHome> createState() => _MusicHomeState();
}

class _MusicHomeState extends State<MusicHome> {
  final AudioPlayer player = AudioPlayer();
  final OnAudioQuery audioQuery = OnAudioQuery();

  List<AudioModel> songs = [];
  List<AudioModel> queue = [];
  final Set<int> favorites = {};
  int currentTab = 0;
  int currentIndex = -1;
  bool loading = false;
  bool playing = false;
  bool permissionDenied = false;
  String search = '';

  AudioModel? get currentSong =>
      currentIndex >= 0 && currentIndex < queue.length ? queue[currentIndex] : null;

  @override
  void initState() {
    super.initState();
    player.currentIndexStream.listen((i) {
      if (mounted && i != null) setState(() => currentIndex = i);
    });
    player.playerStateStream.listen((s) {
      if (mounted) setState(() => playing = s.playing);
    });
    _scanLibrary();
  }

  Future<void> _scanLibrary() async {
    setState(() { loading = true; permissionDenied = false; });
    try {
      var granted = await audioQuery.permissionsStatus();
      if (!granted) granted = await audioQuery.permissionsRequest();
      if (!granted) {
        if (mounted) setState(() { permissionDenied = true; loading = false; });
        return;
      }
      final found = await audioQuery.queryAudios();
      found.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      if (mounted) setState(() { songs = found; loading = false; });
    } catch (e) {
      if (mounted) setState(() => loading = false);
      _message('No se pudo leer la biblioteca: $e');
    }
  }

  Future<Uri?> _artUri(AudioModel song) async {
    try {
      final Uint8List? bytes = await audioQuery.queryArtwork(
        song.id, ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG, size: 600, quality: 90,
      );
      if (bytes == null || bytes.isEmpty) return null;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/block_music_art_${song.id}.jpg');
      await file.writeAsBytes(bytes, flush: true);
      return file.uri;
    } catch (_) {
      return null;
    }
  }

  Future<void> _playSong(int index, {List<AudioModel>? from}) async {
    final list = from ?? visibleSongs;
    if (list.isEmpty || index < 0 || index >= list.length) return;
    try {
      queue = List<AudioModel>.from(list);
      final sources = <AudioSource>[];
      for (final item in queue) {
        final art = await _artUri(item);
        sources.add(AudioSource.uri(
          Uri.file(item.data),
          tag: MediaItem(
            id: item.id.toString(),
            title: item.title,
            artist: item.artist == '<unknown>' ? 'Artista desconocido' : item.artist,
            album: item.album,
            artUri: art,
          ),
        ));
      }
      await player.setAudioSource(
        ConcatenatingAudioSource(children: sources),
        initialIndex: index,
      );
      await player.play();
      if (mounted) setState(() => currentIndex = index);
    } catch (e) {
      _message('No se pudo reproducir esta canción: $e');
    }
  }

  List<AudioModel> get visibleSongs {
    var result = songs;
    if (currentTab == 3) {
      result = result.where((s) => favorites.contains(s.id)).toList();
    }
    final q = search.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where((s) =>
        s.title.toLowerCase().contains(q) ||
        s.artist.toLowerCase().contains(q) ||
        s.album.toLowerCase().contains(q)).toList();
    }
    return result;
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: const Color(0xFF17243A)),
    );
  }

  String _duration(int? ms) {
    if (ms == null || ms <= 0) return '--:--';
    final d = Duration(milliseconds: ms);
    return '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Column(children: [
      _header(),
      if (currentTab != 0) _searchBar(),
      Expanded(child: _content()),
      if (currentSong != null) _miniPlayer(currentSong!),
      _bottomNav(),
    ])),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
    child: Row(children: [
      const Expanded(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BLOCK MUSIC', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: 3)),
          SizedBox(height: 4),
          Text('YOUR MUSIC. YOUR BLOCK.', style: TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 2)),
        ],
      )),
      IconButton(onPressed: _scanLibrary, icon: const Icon(Icons.refresh_rounded, color: blue)),
    ]),
  );

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
    child: TextField(
      onChanged: (v) => setState(() => search = v),
      decoration: InputDecoration(
        hintText: 'Buscar canción, artista o álbum',
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true, fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
      ),
    ),
  );

  Widget _content() {
    if (loading) return const Center(child: CircularProgressIndicator(color: blue));
    if (permissionDenied) {
      return _empty(Icons.folder_off_outlined, 'Permiso de música necesario',
        'Permite que BLOCK MUSIC acceda a tus archivos de audio y vuelve a escanear.',
        action: 'VOLVER A PEDIR PERMISO', onAction: _scanLibrary);
    }
    if (songs.isEmpty) {
      return _empty(Icons.library_music_outlined, 'Tu biblioteca está vacía',
        'Guarda música en el teléfono y pulsa actualizar biblioteca.',
        action: 'ESCANEAR DE NUEVO', onAction: _scanLibrary);
    }
    if (currentTab == 2) return _albumsView();
    if (visibleSongs.isEmpty) return _empty(Icons.search_off, 'No encontramos resultados',
      'Prueba con otro nombre o revisa tus favoritos.');
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: visibleSongs.length,
      itemBuilder: (_, i) {
        final song = visibleSongs[i];
        return _songTile(song, i, currentSong?.id == song.id);
      },
    );
  }

  Widget _songTile(AudioModel song, int index, bool isCurrent) {
    final liked = favorites.contains(song.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: isCurrent ? const Color(0xFF17243A) : panel.withOpacity(.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isCurrent ? blue.withOpacity(.7) : Colors.white10),
      ),
      child: ListTile(
        onTap: () => _playSong(index),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: QueryArtworkWidget(
            id: song.id, type: ArtworkType.AUDIO,
            artworkWidth: 54, artworkHeight: 54, artworkFit: BoxFit.cover,
            nullArtworkWidget: _placeholder(54),
          ),
        ),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${song.artist} • ${song.album}', maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white54, fontSize: 11)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(_duration(song.duration), style: const TextStyle(color: Colors.white38, fontSize: 11)),
          IconButton(
            onPressed: () => setState(() {
              if (liked) { favorites.remove(song.id); } else { favorites.add(song.id); }
            }),
            icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
              color: liked ? Colors.redAccent : Colors.white38, size: 20),
          ),
        ]),
      ),
    );
  }

  Widget _albumsView() {
    final Map<String, List<AudioModel>> albums = {};
    for (final song in songs) {
      final name = song.album == '<unknown>' || song.album.isEmpty ? 'Álbum desconocido' : song.album;
      albums.putIfAbsent(name, () => []).add(song);
    }
    final entries = albums.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, childAspectRatio: .82, crossAxisSpacing: 13, mainAxisSpacing: 13),
      itemCount: entries.length,
      itemBuilder: (_, i) {
        final entry = entries[i];
        final first = entry.value.first;
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _showAlbumSongs(entry.key, entry.value),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Center(child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: QueryArtworkWidget(
                  id: first.id, type: ArtworkType.AUDIO,
                  artworkWidth: 150, artworkHeight: 150, artworkFit: BoxFit.cover,
                  nullArtworkWidget: _placeholder(130),
                ),
              ))),
              const SizedBox(height: 10),
              Text(entry.key, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('${entry.value.length} canciones',
                style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ]),
          ),
        );
      },
    );
  }

  void _showAlbumSongs(String album, List<AudioModel> items) {
    showModalBottomSheet(
      context: context, backgroundColor: panel, isScrollControlled: true,
      builder: (context) => SafeArea(child: SizedBox(
        height: MediaQuery.of(context).size.height * .72,
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(20),
            child: Text(album, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          Expanded(child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) => ListTile(
              leading: const Icon(Icons.music_note, color: blue),
              title: Text(items[i].title), subtitle: Text(items[i].artist),
              onTap: () { Navigator.pop(context); _playSong(i, from: items); },
            ),
          )),
        ]),
      )),
    );
  }

  Widget _miniPlayer(AudioModel song) => InkWell(
    onTap: () => Navigator.push(context, MaterialPageRoute(
      builder: (_) => NowPlayingPage(player: player, song: song))),
    child: Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8), padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFF17243A),
        borderRadius: BorderRadius.circular(18), border: Border.all(color: blue.withOpacity(.6))),
      child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10),
          child: QueryArtworkWidget(id: song.id, type: ArtworkType.AUDIO,
            artworkWidth: 44, artworkHeight: 44, nullArtworkWidget: _placeholder(44))),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ])),
        IconButton(onPressed: () => playing ? player.pause() : player.play(),
          icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30)),
        IconButton(onPressed: () => player.seekToNext(), icon: const Icon(Icons.skip_next_rounded)),
      ]),
    ),
  );

  Widget _bottomNav() => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    decoration: const BoxDecoration(color: Color(0xFF080B12),
      border: Border(top: BorderSide(color: Colors.white10))),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
      _nav(0, Icons.home_rounded, 'Inicio'),
      _nav(1, Icons.library_music_rounded, 'Canciones'),
      _nav(2, Icons.album_rounded, 'Álbumes'),
      _nav(3, Icons.favorite_rounded, 'Favoritos'),
    ]),
  );

  Widget _nav(int index, IconData icon, String label) {
    final selected = currentTab == index;
    return InkWell(
      onTap: () => setState(() { currentTab = index; search = ''; }),
      borderRadius: BorderRadius.circular(15),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: selected ? blue : Colors.white38),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(color: selected ? blue : Colors.white38,
            fontSize: 10, fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
        ])),
    );
  }

  Widget _empty(IconData icon, String title, String body,
      {String? action, VoidCallback? onAction}) => Center(
    child: Padding(padding: const EdgeInsets.all(30),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 58, color: blue.withOpacity(.8)),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white54, height: 1.5)),
        if (action != null) ...[
          const SizedBox(height: 18),
          OutlinedButton(onPressed: onAction, child: Text(action)),
        ],
      ]),
    ),
  );

  Widget _placeholder(double size) => Container(
    width: size, height: size, color: const Color(0xFF1B2940),
    child: const Icon(Icons.graphic_eq_rounded, color: blue, size: 30),
  );
}

class NowPlayingPage extends StatelessWidget {
  const NowPlayingPage({super.key, required this.player, required this.song});
  final AudioPlayer player;
  final AudioModel song;

  String _time(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    appBar: AppBar(backgroundColor: bg, centerTitle: true,
      title: const Text('REPRODUCIENDO AHORA', style: TextStyle(fontSize: 12, letterSpacing: 2))),
    body: SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 30),
      child: Column(children: [
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(32), color: panel,
            border: Border.all(color: Colors.white24),
            boxShadow: const [BoxShadow(color: Color(0x553B82F6), blurRadius: 40)]),
          child: ClipRRect(borderRadius: BorderRadius.circular(22),
            child: QueryArtworkWidget(
              id: song.id, type: ArtworkType.AUDIO,
              artworkWidth: 280, artworkHeight: 280, artworkFit: BoxFit.cover,
              nullArtworkWidget: Container(width: 280, height: 280, color: panel,
                child: const Icon(Icons.graphic_eq_rounded, color: blue, size: 100)),
            )),
        ),
        const Spacer(),
        Text(song.title, maxLines: 2, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 7),
        Text(song.artist, style: const TextStyle(color: Colors.white54)),
        const SizedBox(height: 20),
        StreamBuilder<Duration>(
          stream: player.positionStream,
          builder: (_, snap) {
            final pos = snap.data ?? Duration.zero;
            final total = player.duration ?? Duration.zero;
            final max = total.inMilliseconds.toDouble();
            final value = pos.inMilliseconds.toDouble().clamp(0.0, max > 0 ? max : 1.0);
            return Column(children: [
              Slider(value: value, max: max > 0 ? max : 1, activeColor: blue,
                onChanged: max <= 0 ? null : (v) => player.seek(Duration(milliseconds: v.toInt()))),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_time(pos), style: const TextStyle(color: Colors.white38, fontSize: 11)),
                Text(_time(total), style: const TextStyle(color: Colors.white38, fontSize: 11)),
              ]),
            ]);
          },
        ),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          IconButton(iconSize: 32, onPressed: () => player.seekToPrevious(),
            icon: const Icon(Icons.skip_previous_rounded)),
          StreamBuilder<PlayerState>(
            stream: player.playerStateStream,
            builder: (_, snap) {
              final isPlaying = snap.data?.playing ?? false;
              return Container(
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF17243A),
                  border: Border.all(color: blue),
                  boxShadow: const [BoxShadow(color: Color(0x553B82F6), blurRadius: 20)]),
                child: IconButton(iconSize: 42,
                  onPressed: () => isPlaying ? player.pause() : player.play(),
                  icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded)),
              );
            },
          ),
          IconButton(iconSize: 32, onPressed: () => player.seekToNext(),
            icon: const Icon(Icons.skip_next_rounded)),
        ]),
        const Spacer(),
      ]),
    )),
  );
}
