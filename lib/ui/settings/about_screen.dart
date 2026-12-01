import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_scope.dart';
import '../../core/theme/habit_palette.dart';
import '../common/components.dart';
import '../common/motion.dart';

final _developerSite = Uri.parse('https://www.udvranto.com/');

/// App name, version and developer.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  /// The installed version, which comes from `version:` in pubspec.yaml.
  final _info = PackageInfo.fromPlatform();

  Future<void> _openSite() async {
    var opened = false;
    try {
      opened = await launchUrl(_developerSite, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Opening $_developerSite failed: $e');
    }
    if (!opened && mounted) context.showSnack(context.l10n.linkFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text(l.about)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.paddingOf(context).bottom + 24),
        children: staggered([
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset('assets/brand/logo_mark.png', width: 88, height: 88, excludeFromSemantics: true),
            ),
          ),
          const SizedBox(height: 24),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const IconBadge(Icons.eco_rounded, Accent.green),
                  title: Text(l.aboutAppName),
                  subtitle: const Text('Ovvash'),
                ),
                ListTile(
                  leading: const IconBadge(Icons.tag_rounded, Accent.violet),
                  title: Text(l.aboutVersion),
                  subtitle: FutureBuilder(
                    future: _info,
                    builder: (context, info) => Text(info.data?.version ?? '–'),
                  ),
                ),
                ListTile(
                  leading: const IconBadge(Icons.code_rounded, Accent.sky),
                  title: Text(l.aboutDevelopedBy),
                  subtitle: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Semantics(
                      link: true,
                      child: InkWell(
                        onTap: _openSite,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              'Udvranto',
                              style: TextStyle(
                                color: c.primary,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                                decorationColor: c.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
