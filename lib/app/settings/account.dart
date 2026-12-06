import 'dart:io';

import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_common/common.dart';
import 'package:flutter_common/widgets/app_bar.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:nunu/common/common.dart';
import 'package:nunu/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:nunu/auth/auth_bloc.dart';
import 'package:nunu/auth/user.dart';
import 'package:nunu/utils/logger.dart';
import 'package:nunu/widgets/pro_icon.dart';
import 'package:flutter_common/auth/auth_provider.dart';
import 'package:flutter_common/auth/sign_in_page.dart';

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _confirmController = TextEditingController();
  bool _isDeleting = false;

  String get _confirmWord =>
      AppLocalizations.of(context)!.deleteAccountConfirmWord;

  bool get _canDelete =>
      _confirmController.text.trim() == _confirmWord && !_isDeleting;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!_canDelete) return;

    setState(() => _isDeleting = true);

    try {
      await context.read<AuthProvider>().deleteAccount();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final confirmWord = l10n.deleteAccountConfirmWord;
    return AlertDialog(
      title: Text(l10n.deleteAccount),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.deleteAccountConfirm),
          const SizedBox(height: 16),
          TextField(
            controller: _confirmController,
            enabled: !_isDeleting,
            autofocus: true,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: l10n.deleteAccountTypeConfirm(confirmWord),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_canDelete) _delete();
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: _canDelete ? _delete : null,
          child: _isDeleting
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Theme.of(context).colorScheme.error,
                  ),
                )
              : Text(l10n.delete),
        ),
      ],
    );
  }
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.showAppBar = true});
  final bool showAppBar;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  DateTime? _lastRefreshTime;
  static const Duration _refreshCooldown = Duration(seconds: 5);

  bool get _canRefresh {
    if (_lastRefreshTime == null) return true;
    return DateTime.now().difference(_lastRefreshTime!) >= _refreshCooldown;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.showAppBar
          ? adaptiveClosableAppBar(
              context,
              title: AppLocalizations.of(context)!.account,
            )
          : null,
      body: Consumer<AuthRepo>(
        builder: (context, authRepo, child) {
          if (authRepo.user == null) {
            return const SizedBox();
          }
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      AppLocalizations.of(context)!.email,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AutoSizeText(
                        authRepo.user!.email,
                        maxLines: 2,
                        minFontSize: 12,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Center(
                  child: Row(
                    children: [
                      // ElevatedButton(
                      //   onPressed: () {
                      //     context.go('/sign-in');
                      //     context.read<AuthProvider>().logOut();
                      //   },
                      //   style: ElevatedButton.styleFrom(
                      //     backgroundColor: Theme.of(
                      //       context,
                      //     ).colorScheme.primary,
                      //     foregroundColor: Theme.of(
                      //       context,
                      //     ).colorScheme.onPrimary,
                      //   ),
                      //   child: Text(AppLocalizations.of(context)!.logout),
                      // ),
                      // const Gap(10),
                      // app store build only
                      ElevatedButton(
                        onPressed: () {
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (dialogContext) =>
                                const _DeleteAccountDialog(),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.error,
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.onError,
                        ),
                        child: Text(
                          AppLocalizations.of(context)!.deleteAccount,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
