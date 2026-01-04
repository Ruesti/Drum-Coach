import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'domain/exercises.dart';
import 'session/planner.dart';
import 'ui/notation_webview.dart';
import 'audio/metronome.dart';

void main() {
  runApp(const ProviderScope(child: App()));
}

final exercisesProvider = Provider<List<Exercise>>((ref) => sampleExercises());

final plannerProvider = Provider<SessionPlanner>((ref) {
  return SessionPlanner(cfg: const PlannerConfig(
    blockSeconds: 60,
    cooldownBlocks: 3,
    maxSameCategoryRun: 2,
    bpmStepEveryBlocks: 3,
    bpmStep: 5,
  ));
});

class SessionState {
  final SessionPlan plan;
  final int index;
  final int totalRemaining;
  final int blockRemaining;

  const SessionState({
    required this.plan,
    required this.index,
    required this.totalRemaining,
    required this.blockRemaining,
  });

  BlockPlan get current => plan.blocks[index];

  SessionState copyWith({
    int? index,
    int? totalRemaining,
    int? blockRemaining,
  }) => SessionState(
    plan: plan,
    index: index ?? this.index,
    totalRemaining: totalRemaining ?? this.totalRemaining,
    blockRemaining: blockRemaining ?? this.blockRemaining,
  );
}

class SessionController extends StateNotifier<SessionState?> {
  SessionController(this.ref) : super(null);
  final Ref ref;

  Timer? _timer;
  final Metronome _metro = Metronome();

  Future<void> start(int totalSeconds) async {
    final pool = ref.read(exercisesProvider);
    final planner = ref.read(plannerProvider);

    final plan = planner.build(
      totalSeconds: totalSeconds,
      pool: pool,
      seedBpm: 70,
    );

    await _metro.init();

    state = SessionState(
      plan: plan,
      index: 0,
      totalRemaining: totalSeconds,
      blockRemaining: plan.blocks.first.seconds,
    );

    _applyCurrentBlock();
    _startTicking();
  }

  void _applyCurrentBlock() {
    final s = state!;
    _metro.bpm = s.current.bpm;
    _metro.beatsPerBar = s.current.ex.beatsPerBar;
    _metro.subdivision = Subdivision.sixteenth;
    _metro.start();
  }

  void _startTicking() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = state;
      if (s == null) return;

      final tr = s.totalRemaining - 1;
      final br = s.blockRemaining - 1;

      if (tr <= 0) {
        stop();
        return;
      }

      if (br <= 0) {
        _nextBlock();
        return;
      }

      state = s.copyWith(totalRemaining: tr, blockRemaining: br);
    });
  }

  void _nextBlock() {
    final s = state!;
    final nextIndex = s.index + 1;
    if (nextIndex >= s.plan.blocks.length) {
      stop();
      return;
    }

    // BPM monotonicity is handled in the plan already.
    state = SessionState(
      plan: s.plan,
      index: nextIndex,
      totalRemaining: s.totalRemaining,
      blockRemaining: s.plan.blocks[nextIndex].seconds,
    );
    _applyCurrentBlock();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _metro.stop();
    state = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _metro.dispose();
    super.dispose();
  }
}

final sessionProvider = StateNotifierProvider<SessionController, SessionState?>(
  (ref) => SessionController(ref),
);

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Pad Practice",
      theme: ThemeData.dark(useMaterial3: true),
      home: const StartScreen(),
    );
  }
}

class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  final _options = const [10, 15, 20, 30, 45];
  int _minutes = 15;

  @override
  Widget build(BuildContext context) {
    final running = ref.watch(sessionProvider) != null;

    return Scaffold(
      appBar: AppBar(title: const Text("Pad Practice (MVP)")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text("Gesamt-Übungsdauer", style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: _options.map((m) {
                final selected = m == _minutes;
                return ChoiceChip(
                  label: Text("$m min"),
                  selected: selected,
                  onSelected: running ? null : (_) => setState(() => _minutes = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: running
                  ? null
                  : () async {
                      final totalSeconds = _minutes * 60;
                      await ref.read(sessionProvider.notifier).start(totalSeconds);
                      if (mounted) {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SessionScreen()),
                        );
                      }
                    },
              child: const Text("Start"),
            ),
          ],
        ),
      ),
    );
  }
}

class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key});

  String _fmt(int s) {
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return "$mm:$ss";
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Session")),
        body: const Center(child: Text("nicht aktiv")),
      );
    }

    final ex = s.current.ex;
    final bpm = s.current.bpm;

    return Scaffold(
      appBar: AppBar(
        title: Text("${ex.title}  •  $bpm BPM"),
        actions: [
          IconButton(
            onPressed: () {
              ref.read(sessionProvider.notifier).stop();
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.stop),
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text("Gesamt: ${_fmt(s.totalRemaining)}")),
                Expanded(child: Text("Block: ${_fmt(s.blockRemaining)}", textAlign: TextAlign.end)),
              ],
            ),
            const SizedBox(height: 12),
            NotationWebView(exercise: ex),
            const SizedBox(height: 12),
            Text(
              "Block ${s.index + 1} / ${s.plan.blocks.length}",
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            // Rating optional: MVP-Button (manuell), später automatisch am Block-Ende
            OutlinedButton(
              onPressed: () async {
                // Für MVP: nur UI. Adaptivität/Stats später.
                final rating = await showModalBottomSheet<int>(
                  context: context,
                  builder: (_) => _RatingSheet(),
                );
                // rating wird noch nicht verwendet (Logik kommt später)
              },
              child: const Text("Rating (optional)"),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          runSpacing: 10,
          children: [
            const Text("Wie fühlte es sich an?", style: TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(5, (i) {
                final v = i + 1;
                return FilledButton.tonal(
                  onPressed: () => Navigator.of(context).pop(v),
                  child: Text("$v"),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
