import 'package:flutter/material.dart';
import 'package:flutter_common/util/github.dart';
import 'package:gap/gap.dart';
import 'package:nunu/common/common.dart';
import 'package:nunu/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

class WebsiteUpdateDialog extends StatelessWidget {
  const WebsiteUpdateDialog({
    super.key,
    required this.release,
    required this.onSkip,
  });

  final GitHubRelease release;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final releaseNotes = release.body.trim();

    return AlertDialog(
      title: Text(l10n.hasNewerVersionTitle(release.tagName)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (releaseNotes.isNotEmpty) ...[
              Text(releaseNotes),
              const SizedBox(height: 16),
            ],
            Text(l10n.newVersionWebsiteDownloadNotice),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () {
            Navigator.of(context).pop();
            onSkip();
          },
          child: Text(l10n.skipThisVersion),
        ),
        FilledButton(
          onPressed: () async {
            Navigator.of(context).pop();
            await launchUrl(
              Uri.parse(websiteUrl),
              mode: LaunchMode.externalApplication,
            );
          },
          child: Text(l10n.goToWebsiteToDownload),
        ),
      ],
    );
  }
}

Future<void> showWebsiteUpdateDialog({
  required BuildContext context,
  required GitHubRelease release,
  required VoidCallback onSkip,
}) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => WebsiteUpdateDialog(release: release, onSkip: onSkip),
  );
}
