/// Branching dialogue entry owned by an NPC.
class NpcDialogue {
  const NpcDialogue({
    required this.dialogueId,
    required this.requiredFlags,
    required this.forbiddenFlags,
    required this.text,
    required this.setFlags,
  });

  factory NpcDialogue.fromJson(Map<String, dynamic> json) {
    final rawRequired =
        json['required_flags'] as List<dynamic>? ?? const <dynamic>[];
    final rawForbidden =
        json['forbidden_flags'] as List<dynamic>? ?? const <dynamic>[];
    final rawSet = json['set_flags'] as List<dynamic>? ?? const <dynamic>[];
    return NpcDialogue(
      dialogueId: json['dialogue_id'] as String,
      requiredFlags: rawRequired.map((dynamic e) => e as String).toList(),
      forbiddenFlags: rawForbidden.map((dynamic e) => e as String).toList(),
      text: json['text'] as String,
      setFlags: rawSet.map((dynamic e) => e as String).toList(),
    );
  }

  final String dialogueId;
  final List<String> requiredFlags;
  final List<String> forbiddenFlags;
  final String text;
  final List<String> setFlags;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'dialogue_id': dialogueId,
      'required_flags': requiredFlags,
      'forbidden_flags': forbiddenFlags,
      'text': text,
      'set_flags': setFlags,
    };
  }
}

/// Static NPC definition loaded from `assets/data/npcs.json`.
class NpcDefinition {
  const NpcDefinition({
    required this.npcId,
    required this.name,
    required this.nodeId,
    required this.dialogues,
    this.requiredFlags = const <String>[],
    this.forbiddenFlags = const <String>[],
  });

  factory NpcDefinition.fromJson(Map<String, dynamic> json) {
    final rawDialogues =
        json['dialogues'] as List<dynamic>? ?? const <dynamic>[];
    final rawRequired =
        json['required_flags'] as List<dynamic>? ?? const <dynamic>[];
    final rawForbidden =
        json['forbidden_flags'] as List<dynamic>? ?? const <dynamic>[];
    return NpcDefinition(
      npcId: json['npc_id'] as String,
      name: json['name'] as String,
      nodeId: json['node_id'] as String,
      requiredFlags: rawRequired.map((dynamic e) => e as String).toList(),
      forbiddenFlags: rawForbidden.map((dynamic e) => e as String).toList(),
      dialogues: rawDialogues
          .map((dynamic e) => NpcDialogue.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final String npcId;
  final String name;
  final String nodeId;
  final List<String> requiredFlags;
  final List<String> forbiddenFlags;
  final List<NpcDialogue> dialogues;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'npc_id': npcId,
      'name': name,
      'node_id': nodeId,
      'required_flags': requiredFlags,
      'forbidden_flags': forbiddenFlags,
      'dialogues': dialogues.map((NpcDialogue e) => e.toJson()).toList(),
    };
  }
}
