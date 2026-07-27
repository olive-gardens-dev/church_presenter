library songs_engine;

// ---------------------------------------------------------------------------
// MODELS
// ---------------------------------------------------------------------------
export 'src/models/worship_content.dart';
export 'src/models/content_section.dart';
export 'src/models/content_metadata.dart';
export 'src/models/language_variant.dart';
export 'src/models/presentation_slide.dart';
export 'src/models/content_collection.dart';
export 'src/models/collection_item.dart';
export 'src/models/history_record.dart';
export 'src/models/content_insights.dart';
export 'src/models/content_media.dart';
export 'src/models/content_arrangement.dart';

// ---------------------------------------------------------------------------
// SERVICES & CONFIGURATIONS
// ---------------------------------------------------------------------------
export 'src/services/slide_generator_service.dart' show SplitMode, SlideGeneratorService;
export 'src/services/splitters/slide_splitters.dart' show SplitConfiguration;
export 'src/services/database_seeder_service.dart';

// ---------------------------------------------------------------------------
// RIVERPOD PROVIDERS
// ---------------------------------------------------------------------------
export 'src/providers/songs_engine_providers.dart';
export 'src/providers/slide_generator_provider.dart';
export 'src/providers/curation_providers.dart';
export 'src/providers/intelligence_providers.dart';
export 'src/providers/media_import_providers.dart';
