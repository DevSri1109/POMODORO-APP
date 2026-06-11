import 'package:flutter/material.dart';
import 'package:vibration/vibration.dart';
import 'package:just_audio/just_audio.dart';
import 'dart:async';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pomodoro Timer',
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.red),
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.red,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: PomodoroScreen(onThemeToggle: _toggleTheme),
    );
  }
}

class PomodoroScreen extends StatefulWidget {
  final VoidCallback onThemeToggle;

  const PomodoroScreen({super.key, required this.onThemeToggle});

  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen> {
  // Timer settings
  int _workDuration = 25 * 60;
  int _breakDuration = 5 * 60;
  int _longBreakDuration = 15 * 60;

  // Timer variables
  late Timer _timer;
  int _remainingSeconds = 1500; // 25 minutes
  bool _isRunning = false;
  bool _isWorkSession = true;
  int _sessionsCompleted = 0;
  int _totalFocusTime = 0;

  // Statistics
  List<PomodoroSession> _sessionHistory = [];

  // Audio player
  late AudioPlayer _audioPlayer;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _remainingSeconds = _workDuration;
  }

  @override
  void dispose() {
    _timer.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _startTimer() {
    if (!_isRunning) {
      setState(() {
        _isRunning = true;
      });

      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() {
          if (_remainingSeconds > 0) {
            _remainingSeconds--;
            _totalFocusTime++;
          } else {
            _switchSession();
          }
        });
      });
    }
  }

  void _pauseTimer() {
    _timer.cancel();
    setState(() {
      _isRunning = false;
    });
  }

  void _resetTimer() {
    _timer.cancel();
    setState(() {
      _isRunning = false;
      _remainingSeconds = _isWorkSession ? _workDuration : _breakDuration;
    });
  }

  void _switchSession() {
    _timer.cancel();
    _playNotification();
    _vibrate();

    setState(() {
      if (_isWorkSession) {
        // Switch to break
        final newSession = PomodoroSession(
          type: 'Work',
          duration: _workDuration,
          completedAt: DateTime.now(),
        );
        _sessionHistory.add(newSession);

        _isWorkSession = false;
        _remainingSeconds = _breakDuration;
        _sessionsCompleted++;

        // Long break after every 4 sessions
        if (_sessionsCompleted % 4 == 0) {
          _remainingSeconds = _longBreakDuration;
        }
      } else {
        _isWorkSession = true;
        _remainingSeconds = _workDuration;
      }
      _isRunning = false;
    });

    _showSessionNotification();
  }

  Future<void> _playNotification() async {
    try {
      // Create a simple beep sound using just_audio with a generated tone
      // For now, we'll use system sounds if available
      await _audioPlayer.setAsset('packages/just_audio/assets/beep.wav').then(
            (_) => _audioPlayer.play(),
            onError: (_) {
              // Fallback: just vibrate if audio fails
            },
          );
    } catch (e) {
      // Silent fail
    }
  }

  Future<void> _vibrate() async {
    if (await Vibration.hasVibrator() ?? false) {
      await Vibration.vibrate(duration: 500);
    }
  }

  void _showSessionNotification() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isWorkSession
              ? 'Break finished! Ready to focus?'
              : 'Great work! Time to rest.',
        ),
        duration: const Duration(seconds: 3),
        backgroundColor: _isWorkSession ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  void _openSettings() {
    showDialog(
      context: context,
      builder: (context) => SettingsDialog(
        workDuration: _workDuration,
        breakDuration: _breakDuration,
        longBreakDuration: _longBreakDuration,
        onSave: (work, breakTime, longBreak) {
          setState(() {
            _workDuration = work;
            _breakDuration = breakTime;
            _longBreakDuration = longBreak;
            if (_isWorkSession) {
              _remainingSeconds = _workDuration;
            } else {
              _remainingSeconds = _breakDuration;
            }
            _isRunning = false;
            _timer.cancel();
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openStatistics() {
    showDialog(
      context: context,
      builder: (context) => StatisticsDialog(
        sessionsCompleted: _sessionsCompleted,
        totalFocusTime: _totalFocusTime,
        sessionHistory: _sessionHistory,
        onClear: () {
          setState(() {
            _sessionHistory.clear();
            _sessionsCompleted = 0;
            _totalFocusTime = 0;
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentDuration = _isWorkSession ? _workDuration : _breakDuration;
    final progress = _remainingSeconds / currentDuration;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pomodoro Timer'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.brightness_4),
            onPressed: widget.onThemeToggle,
            tooltip: 'Toggle dark mode',
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
            tooltip: 'Settings',
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart),
            onPressed: _openStatistics,
            tooltip: 'Statistics',
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Session type indicator
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: _isWorkSession ? Colors.red : Colors.green,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _isWorkSession ? 'Focus Time' : 'Break Time',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 40),

            // Timer display with circular progress
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 280,
                  height: 280,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 8,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _isWorkSession ? Colors.red : Colors.green,
                    ),
                    backgroundColor: Colors.grey[300],
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _formatTime(_remainingSeconds),
                      style: const TextStyle(
                        fontSize: 80,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Sessions: $_sessionsCompleted',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 60),

            // Control buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Start/Pause button
                ElevatedButton.icon(
                  onPressed: _isRunning ? _pauseTimer : _startTimer,
                  icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
                  label: Text(_isRunning ? 'Pause' : 'Start'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    backgroundColor:
                        _isWorkSession ? Colors.red : Colors.green,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 18),
                  ),
                ),
                const SizedBox(width: 24),

                // Reset button
                ElevatedButton.icon(
                  onPressed: _resetTimer,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reset'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    backgroundColor: Colors.grey[400],
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),

            // Skip button
            TextButton(
              onPressed: _switchSession,
              child: const Text(
                'Skip to next session',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsDialog extends StatefulWidget {
  final int workDuration;
  final int breakDuration;
  final int longBreakDuration;
  final Function(int, int, int) onSave;

  const SettingsDialog({
    super.key,
    required this.workDuration,
    required this.breakDuration,
    required this.longBreakDuration,
    required this.onSave,
  });

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late int _workMin;
  late int _breakMin;
  late int _longBreakMin;

  @override
  void initState() {
    super.initState();
    _workMin = widget.workDuration ~/ 60;
    _breakMin = widget.breakDuration ~/ 60;
    _longBreakMin = widget.longBreakDuration ~/ 60;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Settings'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDurationSetting(
              'Focus Session (minutes)',
              _workMin,
              (value) => setState(() => _workMin = value),
            ),
            const SizedBox(height: 16),
            _buildDurationSetting(
              'Short Break (minutes)',
              _breakMin,
              (value) => setState(() => _breakMin = value),
            ),
            const SizedBox(height: 16),
            _buildDurationSetting(
              'Long Break (minutes)',
              _longBreakMin,
              (value) => setState(() => _longBreakMin = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            widget.onSave(
              _workMin * 60,
              _breakMin * 60,
              _longBreakMin * 60,
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }

  Widget _buildDurationSetting(
    String label,
    int value,
    Function(int) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.remove),
              onPressed: value > 1 ? () => onChanged(value - 1) : null,
            ),
            Expanded(
              child: Center(
                child: Text(
                  '$value',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: value < 60 ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
      ],
    );
  }
}

class StatisticsDialog extends StatelessWidget {
  final int sessionsCompleted;
  final int totalFocusTime;
  final List<PomodoroSession> sessionHistory;
  final VoidCallback onClear;

  const StatisticsDialog({
    super.key,
    required this.sessionsCompleted,
    required this.totalFocusTime,
    required this.sessionHistory,
    required this.onClear,
  });

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Statistics'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatItem('Sessions Completed', '$sessionsCompleted'),
            const SizedBox(height: 16),
            _buildStatItem('Total Focus Time', _formatDuration(totalFocusTime)),
            const SizedBox(height: 24),
            if (sessionHistory.isNotEmpty) ...[
              const Text(
                'Recent Sessions:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                width: double.maxFinite,
                child: ListView.builder(
                  itemCount: sessionHistory.length,
                  itemBuilder: (context, index) {
                    final session = sessionHistory[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(session.type),
                          Text(
                            '${session.duration ~/ 60}m',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ] else
              const Center(
                child: Text('No sessions completed yet'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: onClear,
          child: const Text('Clear History', style: TextStyle(color: Colors.red)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class PomodoroSession {
  final String type;
  final int duration;
  final DateTime completedAt;

  PomodoroSession({
    required this.type,
    required this.duration,
    required this.completedAt,
  });
}
