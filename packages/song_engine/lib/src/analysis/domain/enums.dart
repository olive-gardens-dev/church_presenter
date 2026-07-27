enum SongSectionType {
  intro, verse, preChorus, chorus, postChorus, bridge, refrain, tag, instrumental, spoken, outro, unknown
}

enum DetectionMethod {
  explicitLabel, metadata, exactRepetition, fuzzyRepetition, structuralContext, positionalInference, compositeInference, manualOverride, unknown
}

enum ConfidenceLevel {
  certain, high, medium, low, unknown
}