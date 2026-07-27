import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/slide_generator_service.dart';

/// Provides a stateless instance of the SlideGeneratorService.
/// The Presentation UI layer will watch this provider to format content dynamically.
final slideGeneratorServiceProvider = Provider<SlideGeneratorService>((ref) {
  return SlideGeneratorService();
});