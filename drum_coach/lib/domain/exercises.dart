import 'dart:math';

enum Category { singles, doubles, paradiddle, accents, timing }

class NoteEvent {
  final String duration; // "16", "8", "4", "8t" (Triplets optional später)
  final bool accent;
  final bool ghost;
  final bool flam;
  final String sticking; // "R" / "L" / ""

  const NoteEvent({
    required this.duration,
    this.accent = false,
    this.ghost = false,
    this.flam = false,
    this.sticking = "",
  });

  Map<String, dynamic> toJson() => {
        "duration": duration,
        "accent": accent,
        "ghost": ghost,
        "flam": flam,
        "sticking": sticking,
      };
}

class Exercise {
  final String id;
  final String title;
  final Category category;

  final int beatsPerBar; // 4
  final List<NoteEvent> notes; // one bar for MVP

  final int baseBpm;
  final int minBpm;
  final int maxBpm;

  const Exercise({
    required this.id,
    required this.title,
    required this.category,
    required this.beatsPerBar,
    required this.notes,
    required this.baseBpm,
    required this.minBpm,
    required this.maxBpm,
  });

  Map<String, dynamic> toNotationPayload({required double width}) => {
        "beatsPerBar": beatsPerBar,
        "notes": notes.map((n) => n.toJson()).toList(),
        "width": width.floor(),
        "height": 220,
      };
}

List<Exercise> sampleExercises() {
  // 4/4, 16tel: 16 notes per bar => duration "16"
  List<NoteEvent> sixteen(String stickingPattern, {Set<int> accents = const {}}) {
    final chars = stickingPattern.split("");
    return List.generate(16, (i) {
      final s = chars[i % chars.length].toUpperCase();
      return NoteEvent(
        duration: "16",
        accent: accents.contains(i),
        sticking: s,
      );
    });
  }

  return [
    Exercise(
      id: "singles_16",
      title: "Singles (16th)",
      category: Category.singles,
      beatsPerBar: 4,
      notes: sixteen("RLRL"),
      baseBpm: 70,
      minBpm: 40,
      maxBpm: 140,
    ),
    Exercise(
      id: "doubles_16",
      title: "Doubles (16th)",
      category: Category.doubles,
      beatsPerBar: 4,
      notes: sixteen("RRLL"),
      baseBpm: 60,
      minBpm: 35,
      maxBpm: 130,
    ),
    Exercise(
      id: "paradiddle_16",
      title: "Paradiddle (16th)",
      category: Category.paradiddle,
      beatsPerBar: 4,
      notes: sixteen("RLRRLRLL"),
      baseBpm: 60,
      minBpm: 35,
      maxBpm: 120,
    ),
    Exercise(
      id: "accents_4",
      title: "Accent grid (1 e & a)",
      category: Category.accents,
      beatsPerBar: 4,
      notes: sixteen("RLRL", accents: {0, 4, 8, 12}),
      baseBpm: 65,
      minBpm: 40,
      maxBpm: 120,
    ),
  ];
}

int clampInt(int v, int minV, int maxV) => max(minV, min(maxV, v));
