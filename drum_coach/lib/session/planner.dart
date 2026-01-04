import 'dart:math';
import '../domain/exercises.dart';

class BlockPlan {
  final Exercise ex;
  final int seconds;
  final int bpm;

  const BlockPlan({required this.ex, required this.seconds, required this.bpm});
}

class SessionPlan {
  final int totalSeconds;
  final List<BlockPlan> blocks;

  const SessionPlan({required this.totalSeconds, required this.blocks});
}

class PlannerConfig {
  final int blockSeconds;      // e.g. 60
  final int cooldownBlocks;    // e.g. 3
  final int maxSameCategoryRun; // e.g. 2
  final int bpmStepEveryBlocks; // e.g. 3
  final int bpmStep;           // e.g. 5

  const PlannerConfig({
    this.blockSeconds = 60,
    this.cooldownBlocks = 3,
    this.maxSameCategoryRun = 2,
    this.bpmStepEveryBlocks = 3,
    this.bpmStep = 5,
  });
}

class SessionPlanner {
  final Random _rng = Random();
  final PlannerConfig cfg;

  SessionPlanner({required this.cfg});

  SessionPlan build({
    required int totalSeconds,
    required List<Exercise> pool,
    required int seedBpm, // starting bpm baseline for session
  }) {
    final blocksCount = max(1, totalSeconds ~/ cfg.blockSeconds);
    final secondsPerBlock = (totalSeconds / blocksCount).round();

    final List<BlockPlan> blocks = [];
    final List<String> recentIds = []; // cooldown queue
    final List<Category> recentCats = [];

    int currentBpm = seedBpm;

    for (int i = 0; i < blocksCount; i++) {
      // progressive BPM: every N blocks + step (never down within session)
      if (i > 0 && (i % cfg.bpmStepEveryBlocks) == 0) {
        currentBpm += cfg.bpmStep;
      }

      final ex = _pickExercise(
        pool: pool,
        recentIds: recentIds,
        recentCats: recentCats,
      );

      // clamp bpm to exercise range, but never decrease within session:
      // if clamp would lower it, keep previous bpm (or clamp upward only).
      final clamped = clampInt(currentBpm, ex.minBpm, ex.maxBpm);
      final effectiveBpm = max(currentBpm, clamped);

      blocks.add(BlockPlan(ex: ex, seconds: secondsPerBlock, bpm: effectiveBpm));

      // update cooldown
      recentIds.insert(0, ex.id);
      if (recentIds.length > cfg.cooldownBlocks) recentIds.removeLast();

      recentCats.insert(0, ex.category);
      if (recentCats.length > cfg.maxSameCategoryRun) recentCats.removeLast();
    }

    return SessionPlan(totalSeconds: totalSeconds, blocks: blocks);
  }

  Exercise _pickExercise({
    required List<Exercise> pool,
    required List<String> recentIds,
    required List<Category> recentCats,
  }) {
    final lastId = recentIds.isNotEmpty ? recentIds.first : null;
    final lastCatRun = _countLeadingSameCategory(recentCats);

    final candidates = pool.where((e) {
      if (lastId != null && e.id == lastId) return false; // never immediate repeat
      if (recentIds.contains(e.id)) return false;         // cooldown
      if (lastCatRun >= cfg.maxSameCategoryRun && recentCats.isNotEmpty && e.category == recentCats.first) {
        return false; // prevent too many same category in a row
      }
      return true;
    }).toList();

    if (candidates.isEmpty) {
      // fallback: allow cooldown but still forbid immediate repeat
      final fallback = pool.where((e) => e.id != lastId).toList();
      return fallback[_rng.nextInt(fallback.length)];
    }

    // basic balancing: prefer categories not recently used
    candidates.sort((a, b) {
      final sa = _categoryPenalty(a.category, recentCats);
      final sb = _categoryPenalty(b.category, recentCats);
      return sa.compareTo(sb);
    });

    final topK = candidates.take(min(3, candidates.length)).toList();
    return topK[_rng.nextInt(topK.length)];
  }

  int _categoryPenalty(Category c, List<Category> recentCats) {
    // lower is better
    if (recentCats.isEmpty) return 0;
    final idx = recentCats.indexOf(c);
    return idx == -1 ? 0 : (idx + 1) * 10; // used recently => penalty
  }

  int _countLeadingSameCategory(List<Category> recentCats) {
    if (recentCats.isEmpty) return 0;
    final first = recentCats.first;
    int count = 0;
    for (final c in recentCats) {
      if (c == first) count++;
      else break;
    }
    return count;
  }
}
