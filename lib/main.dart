import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wallpaper_manager_flutter/wallpaper_manager_flutter.dart';
import 'package:workmanager/workmanager.dart';
import 'dart:io';

// this runs in the background, outside the normal app context
// it must be a top-level function (not inside a class)
@pragma('vm:keep')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    // same logic as applyTodaysWallpaper but runs silently in background
    final List<String> days = [
      'Monday', 'Tuesday', 'Wednesday',
      'Thursday', 'Friday', 'Saturday', 'Sunday'
    ];

    final today = days[DateTime.now().weekday - 1];
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(today);

    if (path != null) {
      final file = File(path);
      final wallpaper = WallpaperManagerFlutter();
      await wallpaper.setWallpaper(file, WallpaperManagerFlutter.homeScreen);
    }

    return Future.value(true); // tells WorkManager the task succeeded
  });
}

void main() async {
  // required before calling any Flutter plugins in main()
  WidgetsFlutterBinding.ensureInitialized();

  // register the background task once when the app starts
  await Workmanager().initialize(
    callbackDispatcher,
    isInDebugMode: false,
  );

  // schedule it to run every 24 hours
  await Workmanager().registerPeriodicTask(
    'dailyWallpaper',         // unique task ID
    'applyDailyWallpaper',    // task name passed to callbackDispatcher
    frequency: const Duration(hours: 24),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep, // don't reschedule if already registered
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WP Carousel',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<String> days = [
    'Monday', 'Tuesday', 'Wednesday',
    'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  final Map<String, String?> dayImages = {};
  final ImagePicker picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    loadSavedImages();
  }

  Future<void> loadSavedImages() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      for (String day in days) {
        dayImages[day] = prefs.getString(day);
      }
    });
  }

  Future<void> saveImage(String day, String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(day, path);
  }

  Future<void> pickImage(String day) async {
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;

    setState(() {
      dayImages[day] = image.path;
    });

    await saveImage(day, image.path);
  }

  Future<void> applyTodaysWallpaper() async {
    final today = days[DateTime.now().weekday - 1];
    final path = dayImages[today];

    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No image set for $today yet!')),
      );
      return;
    }

    final file = File(path);
    final wallpaper = WallpaperManagerFlutter();
    await wallpaper.setWallpaper(file, WallpaperManagerFlutter.homeScreen);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Wallpaper set for $today!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WP Carousel')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: applyTodaysWallpaper,
        label: const Text('Apply Today'),
        icon: const Icon(Icons.wallpaper),
      ),
      body: ListView.builder(
        itemCount: days.length,
        itemBuilder: (context, index) {
          final day = days[index];
          final imagePath = dayImages[day];

          return ListTile(
            leading: imagePath != null
                ? Image.file(File(imagePath), width: 50, height: 50, fit: BoxFit.cover)
                : const Icon(Icons.image_outlined, size: 50),
            title: Text(day),
            subtitle: Text(imagePath != null ? 'Image set' : 'No image set'),
            onTap: () => pickImage(day),
          );
        },
      ),
    );
  }
}