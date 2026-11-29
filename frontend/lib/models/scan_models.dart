class ScanResult {
  const ScanResult({
    required this.id,
    required this.status,
    required this.mode,
    required this.objectLabel,
    this.materialCode,
    this.stream,
    this.needsSeparation = false,
    this.confidenceBand,
    this.explanation = '',
    this.disposalSteps = const [],
    this.recyclability,
    this.recyclingNote,
    this.separationSteps = const [],
    this.clarificationQuestion,
    this.clarificationOptions = const [],
  });

  final String id;
  final String status; // ok | needs_clarification
  final String mode; // mock = sample mode
  final String objectLabel;
  final String? materialCode;
  final String? stream; // wet | dry | sanitary | special_care
  final bool needsSeparation;
  final String? confidenceBand; // high | medium | low
  final String explanation;
  final List<String> disposalSteps;
  final String? recyclability; // yes | conditional | no
  final String? recyclingNote;
  final List<String> separationSteps;
  final String? clarificationQuestion;
  final List<String> clarificationOptions;

  bool get needsClarification => status == 'needs_clarification';
  bool get isSampleMode => mode == 'mock';

  static List<String> _strings(dynamic v) => [for (final s in (v as List? ?? const [])) '$s'];

  factory ScanResult.fromJson(Map<String, dynamic> j) => ScanResult(
        id: j['id'] as String,
        status: j['status'] as String? ?? 'needs_clarification',
        mode: j['mode'] as String? ?? 'unknown',
        objectLabel: j['object_label'] as String? ?? '',
        materialCode: j['material_code'] as String?,
        stream: j['stream'] as String?,
        needsSeparation: j['needs_separation'] as bool? ?? false,
        confidenceBand: j['confidence_band'] as String?,
        explanation: j['explanation'] as String? ?? '',
        disposalSteps: _strings(j['disposal_steps']),
        recyclability: j['recyclability'] as String?,
        recyclingNote: j['recycling_note'] as String?,
        separationSteps: _strings(j['separation_steps']),
        clarificationQuestion: j['clarification_question'] as String?,
        clarificationOptions: _strings(j['clarification_options']),
      );
}
