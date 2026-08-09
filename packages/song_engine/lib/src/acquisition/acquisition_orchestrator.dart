import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'content_provider.dart';
import 'providers/clipboard_provider.dart';
import 'providers/local_file_provider.dart';
import 'providers/web_search_provider.dart';
import '../models/worship_content.dart';

final acquisitionOrchestratorProvider = Provider<AcquisitionOrchestrator>((ref) {
  return AcquisitionOrchestrator([
    ClipboardProvider(),
    LocalFileProvider(),
    WebSearchProvider(),
  ]);
});

class AcquisitionOrchestrator {
  final List<ContentProvider> _providers;

  AcquisitionOrchestrator(this._providers);

  ContentProvider getProvider(ProviderSourceType type) {
    return _providers.firstWhere(
            (p) => p.sourceType == type,
        orElse: () => throw Exception('Provider for $type not found.')
    );
  }

  Future<WorshipContent?> acquireContent(ProviderSourceType type, AcquisitionQuery query) async {
    final provider = getProvider(type);

    final results = await provider.search(query);
    if (results.isEmpty) return null;

    final targetResult = results.first;
    final content = await provider.analyze(targetResult);

    return content;
  }
}