import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:uuid/uuid.dart';
import '../../controllers/worship_controllers.dart';

class ReflowState {
  final WorshipContent draft;
  final List<WorshipContent> undoStack;
  final List<WorshipContent> redoStack;
  final bool isDirty;
  final int? focusedSectionIndex;
  final int structureVersion; // 🚨 FIX: Prevents text fields from wiping out your typing

  ReflowState({
    required this.draft,
    required this.undoStack,
    required this.redoStack,
    required this.isDirty,
    this.focusedSectionIndex,
    required this.structureVersion,
  });

  ReflowState copyWith({
    WorshipContent? draft,
    List<WorshipContent>? undoStack,
    List<WorshipContent>? redoStack,
    bool? isDirty,
    int? focusedSectionIndex,
    bool clearFocus = false,
    int? structureVersion,
  }) {
    return ReflowState(
      draft: draft ?? this.draft,
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
      isDirty: isDirty ?? this.isDirty,
      focusedSectionIndex: clearFocus ? null : (focusedSectionIndex ?? this.focusedSectionIndex),
      structureVersion: structureVersion ?? this.structureVersion,
    );
  }
}

class ReflowController extends Notifier<ReflowState?> {
  @override
  ReflowState? build() => null;

  void initialize(WorshipContent content) {
    state = ReflowState(
      draft: content.copyWith(),
      undoStack: [],
      redoStack: [],
      isDirty: false,
      structureVersion: 0,
    );
  }

  void _commitMutation(List<ContentSection> newSections, {int? newFocusIndex, bool isStructural = true}) {
    if (state == null) return;

    final newUndo = List<WorshipContent>.from(state!.undoStack)..add(state!.draft);
    if (newUndo.length > 50) newUndo.removeAt(0);

    final newDraft = state!.draft.copyWith(masterSections: newSections);

    state = state!.copyWith(
      draft: newDraft,
      undoStack: newUndo,
      redoStack: [],
      isDirty: true,
      focusedSectionIndex: newFocusIndex,
      structureVersion: isStructural ? state!.structureVersion + 1 : state!.structureVersion,
    );
  }

  void updateText(int sectionIndex, String newText) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    final sec = sections[sectionIndex];
    if (sec.contentRaw == newText) return;

    sections[sectionIndex] = ContentSection(
        id: sec.id, type: sec.type, name: sec.name,
        contentRaw: newText, sortOrder: sec.sortOrder, repeatCount: sec.repeatCount
    );
    // 🚨 isStructural: false -> text fields won't refresh and kill the cursor
    _commitMutation(sections, newFocusIndex: sectionIndex, isStructural: false);
  }

  void splitSlide(int sectionIndex, int cursorPosition) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    final sec = sections[sectionIndex];

    final text = sec.contentRaw;
    final safeCursor = cursorPosition.clamp(0, text.length);

    final part1 = text.substring(0, safeCursor).trim();
    final part2 = text.substring(safeCursor).trim();

    sections[sectionIndex] = ContentSection(
        id: sec.id, type: sec.type, name: sec.name,
        contentRaw: part1, sortOrder: sec.sortOrder, repeatCount: sec.repeatCount
    );

    sections.insert(sectionIndex + 1, ContentSection(
        id: const Uuid().v4(), type: sec.type, name: sec.name,
        contentRaw: part2, sortOrder: sec.sortOrder + 1, repeatCount: sec.repeatCount
    ));

    _commitMutation(sections, newFocusIndex: sectionIndex + 1, isStructural: true);
  }

  void mergeWithPrevious(int sectionIndex) {
    if (state == null || sectionIndex <= 0) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);

    final prev = sections[sectionIndex - 1];
    final curr = sections[sectionIndex];

    final mergedText = '${prev.contentRaw}\n${curr.contentRaw}'.trim();

    sections[sectionIndex - 1] = ContentSection(
        id: prev.id, type: prev.type, name: prev.name,
        contentRaw: mergedText, sortOrder: prev.sortOrder, repeatCount: prev.repeatCount
    );

    sections.removeAt(sectionIndex);
    _commitMutation(sections, newFocusIndex: sectionIndex - 1, isStructural: true);
  }

  void changeGroup(int sectionIndex, String newGroupName) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);

    final currentGroupName = sections[sectionIndex].name;
    int startIndex = sectionIndex;
    while (startIndex > 0 && sections[startIndex - 1].name == currentGroupName) startIndex--;
    int endIndex = sectionIndex;
    while (endIndex < sections.length - 1 && sections[endIndex + 1].name == currentGroupName) endIndex++;

    for (int i = startIndex; i <= endIndex; i++) {
      final sec = sections[i];
      sections[i] = ContentSection(
          id: sec.id, type: sec.type, name: newGroupName,
          contentRaw: sec.contentRaw, sortOrder: sec.sortOrder, repeatCount: sec.repeatCount
      );
    }

    _commitMutation(sections, newFocusIndex: sectionIndex, isStructural: true);
  }

  void deleteSlide(int sectionIndex) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    sections.removeAt(sectionIndex);
    _commitMutation(sections, isStructural: true);
  }

  void duplicateSlide(int sectionIndex) {
    if (state == null) return;
    final sections = List<ContentSection>.from(state!.draft.masterSections);
    final sec = sections[sectionIndex];

    sections.insert(sectionIndex + 1, ContentSection(
        id: const Uuid().v4(), type: sec.type, name: sec.name,
        contentRaw: sec.contentRaw, sortOrder: sec.sortOrder + 1, repeatCount: sec.repeatCount
    ));
    _commitMutation(sections, newFocusIndex: sectionIndex + 1, isStructural: true);
  }

  void undo() {
    if (state == null || state!.undoStack.isEmpty) return;
    final newUndo = List<WorshipContent>.from(state!.undoStack);
    final prevDraft = newUndo.removeLast();
    final newRedo = List<WorshipContent>.from(state!.redoStack)..add(state!.draft);
    state = state!.copyWith(draft: prevDraft, undoStack: newUndo, redoStack: newRedo, structureVersion: state!.structureVersion + 1);
  }

  void redo() {
    if (state == null || state!.redoStack.isEmpty) return;
    final newRedo = List<WorshipContent>.from(state!.redoStack);
    final nextDraft = newRedo.removeLast();
    final newUndo = List<WorshipContent>.from(state!.undoStack)..add(state!.draft);
    state = state!.copyWith(draft: nextDraft, undoStack: newUndo, redoStack: newRedo, structureVersion: state!.structureVersion + 1);
  }

  Future<void> save() async {
    if (state == null) return;
    final repo = ref.read(worshipContentRepositoryProvider);
    final finalContent = state!.draft.copyWith(isTransient: false);
    await repo.saveContent(finalContent);
    state = state!.copyWith(isDirty: false);
  }
}

final reflowControllerProvider = NotifierProvider<ReflowController, ReflowState?>(ReflowController.new);

// 🚨 EXACT PROPRESENTER COLORS
Color getReflowSemanticColor(String sectionName) {
  final lower = sectionName.toLowerCase();
  if (lower.contains('verse') || lower.contains('v') && lower.contains(RegExp(r'\d'))) return const Color(0xFF007AFF); // Blue
  if (lower.contains('chorus')) return const Color(0xFFE5405E); // Pink
  if (lower.contains('bridge')) return const Color(0xFF7A22B4); // Purple
  if (lower.contains('pre')) return const Color(0xFFB42267); // Magenta
  if (lower.contains('tag')) return const Color(0xFFE58B22); // Orange
  if (lower.contains('intro') || lower.contains('outro') || lower.contains('ending')) return const Color(0xFFA4A62A); // Olive
  if (lower.contains('interlude') || lower.contains('vamp') || lower.contains('turnaround')) return const Color(0xFF22B455); // Green
  if (lower.contains('blank')) return const Color(0xFF000000); // Black
  return const Color(0xFF606060); // Grey
}