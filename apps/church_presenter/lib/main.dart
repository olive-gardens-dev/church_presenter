import 'package:Olive/src/screens/media_workspace_screen.dart';
import 'package:Olive/src/screens/presentatio_workspace_screen.dart';
import 'package:Olive/src/screens/worship_workspace_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:core_engine/core_engine.dart';
import 'package:observability_engine/observability_engine.dart';
import 'package:configuration_engine/configuration_engine.dart';
import 'package:bible_engine/bible_engine.dart';
import 'package:sqlite_engine/sqlite_engine.dart';
import 'package:output_engine/output_engine.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:presentation_engine/src/ui/theme_designer_screen.dart';
import 'package:window_manager/window_manager.dart';
import 'src/screens/home_workspace_screen.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:remote_protocol/remote_protocol.dart';
import 'package:remote_server/remote_server.dart';
import 'package:security_engine/security_engine.dart';

import 'src/controllers/worship_controllers.dart';
import 'src/controllers/bible_controllers.dart';

import 'src/components/global_app_bar.dart';
import 'src/screens/bible_workspace_screen.dart';
import 'src/screens/songs_workspace_screen.dart';
import 'command_center_panel.dart';
import 'ServiceTimelinePanel.dart';

import 'package:broadcast_engine/broadcast_engine.dart';

final workspaceNavigationProvider = StateProvider<int>((ref) => 0);

final bibleInitializationProvider = FutureProvider<void>((ref) async {
  const targetTranslations = [
    'ENG_KJV', 'TEL_BSI', 'MAL_BSI', 'HIN_BSI', 'TAM_BSI', 'SPA_RV'
  ];
  await ref.read(bibleRepositoryProvider).initialize(targetTranslations);
});

final deviceTrustManagerProvider = Provider<DeviceTrustManager>((ref) {
  return DeviceTrustManager();
});

final authorizationMiddlewareProvider = Provider<AuthorizationMiddleware>((ref) {
  final deviceManager = ref.read(deviceTrustManagerProvider);
  return AuthorizationMiddleware(deviceManager);
});

void _fireVerseToProjectorsFromMain(Scripture scripture, String translationId, ProviderRef ref) {
  final sanitizedText = scripture.text
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();

  final uniqueId = 'BIBLE_${translationId}_${scripture.bookNum}_${scripture.chapterNum}_${scripture.verseNum}';

  final content = WorshipContent(
    id: uniqueId,
    parentId: null,
    title: '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}',
    type: 'bible',
    language: translationId,
    createdAt: DateTime.now(),
    modifiedAt: DateTime.now(),
    metadata: const ContentMetadata(),
    masterSections: [
      ContentSection(
        id: uniqueId,
        type: 'verse',
        name: '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}',
        contentRaw: sanitizedText,
        sortOrder: 0,
        repeatCount: 1,
      )
    ],
    arrangements: [],
  );

  ref.read(livePresentationProvider.notifier).goLive(content, 0, null);
}

// Global Riverpod Provider for the Remote Server
final remoteServerProvider = Provider<RemoteControlServer>((ref) {
  final server = RemoteControlServer();

  // Bind the state listener directly to the Server Engine so it is immune to UI lifecycles!
  ref.listen(livePresentationProvider, (previous, next) {
    String? activeText;
    String? nextText;

    if (next.content?.type == 'bible' && next.content!.masterSections.isNotEmpty) {
      activeText = next.content!.masterSections.first.contentRaw;
    } else {
      final slides = ref.read(liveGeneratedSlidesProvider);
      if (slides.isNotEmpty && next.slideIndex >= 0 && next.slideIndex < slides.length) {
        activeText = slides[next.slideIndex].content;
        if (next.slideIndex + 1 < slides.length) {
          nextText = slides[next.slideIndex + 1].content;
        }
      }
    }

    final snapshot = PresentationStateSnapshot(
      currentContentId: next.content?.id,
      currentContentTitle: next.content?.title,
      currentContentType: next.content?.type,
      currentSlideIndex: next.slideIndex,
      totalSlides: next.content?.type == 'bible' ? 1 : ref.read(liveGeneratedSlidesProvider).length,
      activeSlideText: activeText,
      nextSlideText: nextText,
      isBlack: next.isBlack,
      isClear: next.content == null && !next.isBlack,
    );

    server.broadcast(RemoteStateEvent.presentationStateChanged(snapshot));
  });

  server.onCommandReceived = (command, session) async {
    try {
      if (command.command == 'presentation.next') {
        final currentLive = ref.read(livePresentationProvider);
        bool handledBible = false;

        if (currentLive.content?.type == 'bible') {
          final idMatch = RegExp(r'BIBLE_(.+)_(\d+)_(\d+)_(\d+)').firstMatch(currentLive.content!.id);
          if (idMatch != null) {
            final transId = idMatch.group(1)!;
            final book = int.parse(idMatch.group(2)!);
            final chapter = int.parse(idMatch.group(3)!);
            final verse = int.parse(idMatch.group(4)!);

            final repo = ref.read(bibleRepositoryProvider);
            final chapVerses = await repo.getChapter(translationId: transId, bookNum: book, chapterNum: chapter);
            final currentIndex = chapVerses.indexWhere((v) => v.verseNum == verse);

            if (currentIndex != -1 && currentIndex + 1 < chapVerses.length) {
              _fireVerseToProjectorsFromMain(chapVerses[currentIndex + 1], transId, ref);
              handledBible = true;
            }
          }
        }

        if (!handledBible) {
          final slides = ref.read(liveGeneratedSlidesProvider);
          ref.read(livePresentationProvider.notifier).nextSlide(slides.length);
        }
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'presentation.previous') {
        final currentLive = ref.read(livePresentationProvider);
        bool handledBible = false;

        if (currentLive.content?.type == 'bible') {
          final idMatch = RegExp(r'BIBLE_(.+)_(\d+)_(\d+)_(\d+)').firstMatch(currentLive.content!.id);
          if (idMatch != null) {
            final transId = idMatch.group(1)!;
            final book = int.parse(idMatch.group(2)!);
            final chapter = int.parse(idMatch.group(3)!);
            final verse = int.parse(idMatch.group(4)!);

            final repo = ref.read(bibleRepositoryProvider);
            final chapVerses = await repo.getChapter(translationId: transId, bookNum: book, chapterNum: chapter);
            final currentIndex = chapVerses.indexWhere((v) => v.verseNum == verse);

            if (currentIndex > 0) {
              _fireVerseToProjectorsFromMain(chapVerses[currentIndex - 1], transId, ref);
              handledBible = true;
            }
          }
        }

        if (!handledBible) {
          ref.read(livePresentationProvider.notifier).previousSlide();
        }
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'presentation.clear') {
        ref.read(livePresentationProvider.notifier).clearAudience();
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'bible.search') {
        final query = command.payload['query'] as String;
        final navLanguage = ref.read(navigationLanguageProvider);
        final activeLanguage = ref.read(activeTranslationProvider);
        final repo = ref.read(bibleRepositoryProvider);

        List<dynamic> resultsList = [];

        try {
          final navMetadata = await repo.getTranslationMetadata(navLanguage);
          final bookNames = navMetadata.bookNames;
          final regex = RegExp(r'^(\d?\s*[a-zA-Z\s]+?)\s+(\d+)(?:[\s:]+(\d+))?$');
          final match = regex.firstMatch(query.trim());

          if (match != null) {
            String rawBook = match.group(1)!.trim();
            int chapter = int.parse(match.group(2)!);
            int verse = match.group(3) != null ? int.parse(match.group(3)!) : 1;
            String normalizedQueryBook = rawBook.toLowerCase().replaceAll(RegExp(r'\s+'), '');

            int foundBookNum = -1;
            for (int i = 0; i < bookNames.length; i++) {
              if (bookNames[i].toLowerCase().replaceAll(RegExp(r'\s+'), '').startsWith(normalizedQueryBook)) {
                foundBookNum = i + 1;
                break;
              }
            }

            if (foundBookNum != -1) {
              final scripture = await repo.getVerse(
                translationId: activeLanguage,
                bookNum: foundBookNum,
                chapterNum: chapter,
                verseNum: verse,
              );

              if (scripture != null) {
                resultsList.add({
                  'reference': '${scripture.bookName} ${scripture.chapterNum}:${scripture.verseNum}',
                  'text': scripture.text,
                  'bookNum': scripture.bookNum,
                  'chapterNum': scripture.chapterNum,
                  'verseNum': scripture.verseNum,
                });
              }
            }
          }

          if (resultsList.isEmpty) {
            final rawResults = await repo.search(
              translationId: activeLanguage,
              query: query,
              limit: 25,
              offset: 0,
            );
            resultsList = rawResults.map((v) => {
              'reference': '${v.bookName} ${v.chapterNum}:${v.verseNum}',
              'text': v.text,
              'bookNum': v.bookNum,
              'chapterNum': v.chapterNum,
              'verseNum': v.verseNum,
            }).toList();
          }

          session.sendMessage(RemoteResponse(
            protocolVersion: 1,
            messageId: 'res_${DateTime.now().millisecondsSinceEpoch}',
            timestamp: DateTime.now(),
            requestId: command.messageId,
            success: true,
            payload: {'results': resultsList},
          ));
        } catch (e) {
          _sendError(session, command.messageId, 'SEARCH_FAILED', e.toString());
        }

      } else if (command.command == 'bible.presentVerse') {
        final activeLanguage = ref.read(activeTranslationProvider);
        final bookNum = command.payload['bookNum'] as int;
        final chapterNum = command.payload['chapterNum'] as int;
        final verseNum = command.payload['verseNum'] as int;

        final repo = ref.read(bibleRepositoryProvider);

        final scripture = await repo.getVerse(
          translationId: activeLanguage,
          bookNum: bookNum,
          chapterNum: chapterNum,
          verseNum: verseNum,
        );

        if (scripture != null) {
          _fireVerseToProjectorsFromMain(scripture, activeLanguage, ref);
        }

        _sendSuccess(session, command.messageId);

      } else if (command.command == 'song.search') {
        final query = command.payload['query'] as String;
        try {
          final repo = ref.read(worshipContentRepositoryProvider);
          final rawResults = await repo.searchContent(query);

          final resultsList = rawResults.map((s) => {
            'id': s.id,
            'title': s.title,
            'preview': s.masterSections.isNotEmpty
                ? s.masterSections.first.contentRaw.toString().split('\n').take(2).join('\n')
                : 'No lyrics',
          }).toList();

          session.sendMessage(RemoteResponse(
            protocolVersion: 1, messageId: 'res_${DateTime.now().millisecondsSinceEpoch}', timestamp: DateTime.now(),
            requestId: command.messageId, success: true, payload: {'results': resultsList},
          ));
        } catch (e) {
          _sendError(session, command.messageId, 'SONG_SEARCH_FAILED', e.toString());
        }

      } else if (command.command == 'song.present') {
        final songId = command.payload['songId'] as String;
        try {
          final repo = ref.read(worshipContentRepositoryProvider);
          final song = await repo.getContentById(songId);
          if (song != null) {
            ref.read(livePresentationProvider.notifier).goLive(song, 0, null);
          }
        } catch (e) {
          print('⚠️ Could not trigger live song: $e');
        }
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'media.fetch') {
        try {
          final repo = ref.read(mediaRepositoryProvider) as dynamic;
          final rawMedia = await repo.getAllMedia();
          final resultsList = rawMedia.map((m) => {
            'id': m.id,
            'name': m.filePath.split('/').last,
            'path': m.filePath,
            'isVideo': m.mediaType == MediaType.video,
          }).toList();

          session.sendMessage(RemoteResponse(
            protocolVersion: 1, messageId: 'res_${DateTime.now().millisecondsSinceEpoch}', timestamp: DateTime.now(),
            requestId: command.messageId, success: true, payload: {'results': resultsList},
          ));
        } catch (e) {
          final mockResults = [
            {'id': 'm1', 'name': 'Ocean_Waves_Loop.mp4', 'path': '/media/ocean.mp4', 'isVideo': true},
            {'id': 'm2', 'name': 'Abstract_Particles.mp4', 'path': '/media/particles.mp4', 'isVideo': true},
          ];
          session.sendMessage(RemoteResponse(
            protocolVersion: 1, messageId: 'res_${DateTime.now().millisecondsSinceEpoch}', timestamp: DateTime.now(),
            requestId: command.messageId, success: true, payload: {'results': mockResults},
          ));
        }

      } else if (command.command == 'media.play') {
        final path = command.payload['mediaPath'] as String;
        ref.read(globalBibleBgProvider.notifier).setBackground(path);
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'media.stop') {
        ref.read(globalBibleBgProvider.notifier).clearBackground();
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'output.toggle') {
        final displayType = command.payload['displayType'] as String;
        final isOn = command.payload['isOn'] as bool;

        final currentRouting = ref.read(scriptureRoutingProvider);
        ref.read(scriptureRoutingProvider.notifier).state = {
          ...currentRouting,
          displayType: isOn,
        };

        print('📺 Toggled $displayType routing to $isOn');
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'obs.action') {
        final action = command.payload['action'] as String;
        try {
          final obsEngine = ref.read(broadcastServerProvider) as dynamic;

          if (action == 'startStream') {
            await obsEngine.startStream();
            ref.read(isBroadcastActiveProvider.notifier).state = true;
          } else if (action == 'stopStream') {
            await obsEngine.stopStream();
            ref.read(isBroadcastActiveProvider.notifier).state = false;
          } else if (action == 'startRecord') {
            await obsEngine.startRecord();
          } else if (action == 'stopRecord') {
            await obsEngine.stopRecord();
          }
        } catch (e) {
          print('⚠️ OBS Command failed: $e');
        }
        _sendSuccess(session, command.messageId);

      } else if (command.command == 'obs.fetchScenes') {
        try {
          final obsEngine = ref.read(broadcastServerProvider) as dynamic;
          final rawScenes = await obsEngine.getScenes();
          session.sendMessage(RemoteResponse(
            protocolVersion: 1, messageId: 'res_${DateTime.now().millisecondsSinceEpoch}', timestamp: DateTime.now(),
            requestId: command.messageId, success: true, payload: {'results': rawScenes},
          ));
        } catch (e) {
          final mockScenes = [{'name': 'Main Camera'}, {'name': 'Pastor Close-up'}];
          session.sendMessage(RemoteResponse(
            protocolVersion: 1, messageId: 'res_${DateTime.now().millisecondsSinceEpoch}', timestamp: DateTime.now(),
            requestId: command.messageId, success: true, payload: {'results': mockScenes},
          ));
        }

      } else if (command.command == 'obs.changeScene') {
        final sceneName = command.payload['sceneName'] as String;
        try {
          final obsEngine = ref.read(broadcastServerProvider) as dynamic;
          await obsEngine.setCurrentScene(sceneName);
        } catch (e) {
          print('⚠️ OBS Scene switch bypassed: $e');
        }
        _sendSuccess(session, command.messageId);

      } else {
        _sendError(session, command.messageId, 'UNKNOWN_COMMAND', 'Command not supported.');
      }
    } catch (e) {
      _sendError(session, command.messageId, 'EXECUTION_FAILED', e.toString());
    }
  };

  return server;
});

void _sendSuccess(ClientSession session, String requestId) {
  session.sendMessage(RemoteResponse(
    protocolVersion: 1, messageId: 'res_${DateTime.now().millisecondsSinceEpoch}',
    timestamp: DateTime.now(), requestId: requestId, success: true,
  ));
}

void _sendError(ClientSession session, String requestId, String code, String message) {
  session.sendMessage(RemoteResponse(
    protocolVersion: 1, messageId: 'err_${DateTime.now().millisecondsSinceEpoch}',
    timestamp: DateTime.now(), requestId: requestId, success: false,
    errorCode: code, errorMessage: message,
  ));
}

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  SqliteRuntime.ensureInitialized();

  if (args.isNotEmpty && args.first == 'multi_window') {
    final argument = args[2];
    if (argument.startsWith('projector_')) {
      final parts = argument.split('_');
      final displayType = parts[1];

      final displayId = parts.length > 2 ? int.tryParse(parts[2]) : null;

      runApp(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ProjectorWindow(displayType: displayType, displayId: displayId),
      ));
      return;
    }
  }

  await windowManager.ensureInitialized();
  WindowOptions windowOptions = const WindowOptions(
    title: 'Olive Presentation',
    center: true,
    skipTaskbar: false,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
    await windowManager.maximize();
  });

  runApp(
    const ProviderScope(
      child: ChurchPresenterApp(),
    ),
  );
}

class ChurchPresenterApp extends ConsumerStatefulWidget {
  const ChurchPresenterApp({super.key});

  @override
  ConsumerState<ChurchPresenterApp> createState() => _ChurchPresenterAppState();
}

class _ChurchPresenterAppState extends ConsumerState<ChurchPresenterApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(remoteServerProvider).start(port: 8081);
      try {
        final obsServer = ref.read(broadcastServerProvider) as dynamic;
        obsServer.start();
      } catch (e) {
        print('OBS Engine Init Bypassed: $e');
      }
    });
  }

  @override
  void dispose() {
    ref.read(remoteServerProvider).stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Olive Presentation',
      debugShowCheckedModeBanner: false,
      theme: LumenTheme.darkTheme,
      home: const EngineInitializationScreen(),
    );
  }
}

class EngineInitializationScreen extends ConsumerWidget {
  const EngineInitializationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initStatus = ref.watch(bibleInitializationProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0F2027),
      body: initStatus.when(
        data: (_) => const PresenterDashboardScreen(),
        loading: () => const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: LumenColors.primary),
              SizedBox(height: 24),
              Text(
                'Mounting Church Platform Databases...',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
            ],
          ),
        ),
        error: (error, stack) => Center(
          child: Text(
            'Initialization Failed: $error',
            style: const TextStyle(color: LumenColors.error),
          ),
        ),
      ),
    );
  }
}

class PresenterDashboardScreen extends ConsumerWidget {
  const PresenterDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(loggingManagerProvider);
    ref.read(metricsManagerProvider);

    final currentNavIndex = ref.watch(workspaceNavigationProvider);

    return Scaffold(
      backgroundColor: LumenColors.backgroundDark,
      body: Column(
        children: [
          const GlobalAppBar(),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _buildActiveWorkspace(currentNavIndex),
                ),
                const CommandCenterPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveWorkspace(int index) {
    switch (index) {
      case 0:
        return const HomeWorkspaceScreen();
      case 1:
        return const BibleWorkspaceScreen();
      case 2:
        return const WorshipWorkspaceScreen();
      case 3:
        return const MediaWorkspaceScreen();
      case 4:
        return const PresentationWorkspaceScreen();
      default:
        return const SizedBox.shrink();
    }
  }
}
