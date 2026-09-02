import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../main.dart';
import '../providers/content_providers.dart';

class ContentManagerScreen extends ConsumerWidget {
  const ContentManagerScreen({super.key});

  void _showUploadDialog(BuildContext context, WidgetRef ref) {
    String title = ''; String speaker = ''; String tags = ''; String language = 'English';

    showDialog(
        context: context,
        barrierColor: Colors.black87, // 🚨 FIX: Changed 'backgroundColor' to 'barrierColor'
        builder: (context) => StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: Material(
                  color: Colors.transparent,
                  child: SizedBox(
                    width: 500,
                    child: GlassCard(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Upload Sermon Metadata', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 24),
                          CupertinoTextField(
                            placeholder: 'Sermon Title', style: const TextStyle(color: Colors.white), padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                            onChanged: (val) => title = val,
                          ),
                          const SizedBox(height: 16),
                          CupertinoTextField(
                            placeholder: 'Speaker Name', style: const TextStyle(color: Colors.white), padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                            onChanged: (val) => speaker = val,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: CupertinoTextField(
                                  placeholder: 'Tags (comma separated)', style: const TextStyle(color: Colors.white), padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                                  onChanged: (val) => tags = val,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: CupertinoTextField(
                                  placeholder: 'Language (e.g., ENG, TEL)', style: const TextStyle(color: Colors.white), padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                                  onChanged: (val) => language = val,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              CupertinoButton(child: const Text('Cancel', style: TextStyle(color: Colors.white54)), onPressed: () => Navigator.pop(context)),
                              const SizedBox(width: 16),
                              CupertinoButton(
                                color: Colors.blueAccent,
                                child: const Text('Save to Database', style: TextStyle(fontWeight: FontWeight.bold)),
                                onPressed: () {
                                  if (title.isNotEmpty && speaker.isNotEmpty) {
                                    ref.read(sermonProvider.notifier).createSermon(title, speaker, tags, language);
                                    Navigator.pop(context);
                                  }
                                },
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
        )
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sermonsAsync = ref.watch(sermonProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Content & Media', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w200, letterSpacing: -1.0)),
                SizedBox(height: 8),
                Text('Manage sermons, speakers, PDFs, and rich media assets.', style: TextStyle(color: Colors.white60, fontSize: 16)),
              ],
            ),
            Container(
              decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.blueAccent.withOpacity(0.3), blurRadius: 16)], borderRadius: BorderRadius.circular(14)),
              child: CupertinoButton(
                color: const Color(0xFF2563EB), borderRadius: BorderRadius.circular(14), padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                onPressed: () => _showUploadDialog(context, ref),
                child: const Row(children: [Icon(CupertinoIcons.cloud_upload_fill, size: 20), SizedBox(width: 10), Text('Upload Sermon', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15))]),
              ),
            ),
          ],
        ),
        const SizedBox(height: 40),

        Expanded(
          child: GlassCard(
            padding: EdgeInsets.zero,
            child: sermonsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.redAccent))),
                data: (sermons) {
                  if (sermons.isEmpty) return const Center(child: Text('No sermons uploaded yet.', style: TextStyle(color: Colors.white54)));

                  return ListView.separated(
                    itemCount: sermons.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                    itemBuilder: (context, index) {
                      final sermon = sermons[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                        leading: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
                          child: const Icon(CupertinoIcons.play_rectangle_fill, color: Colors.blueAccent, size: 24),
                        ),
                        title: Text(sermon.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Text('${sermon.speaker}  •  [${sermon.language}]  •  Tags: ${sermon.tags}', style: const TextStyle(color: Colors.white60, fontSize: 14)),
                        ),
                        trailing: Text('${sermon.date.month}/${sermon.date.day}/${sermon.date.year}', style: const TextStyle(color: Colors.white38, fontSize: 14, fontWeight: FontWeight.bold)),
                      );
                    },
                  );
                }
            ),
          ),
        ),
      ],
    );
  }
}