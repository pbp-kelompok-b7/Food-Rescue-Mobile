import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import 'request_display.dart';

enum RequestAction { close, delete }

class RequestActionDialog extends StatefulWidget {
  const RequestActionDialog({
    super.key,
    required this.requestId,
    required this.service,
    required this.action,
  });

  final int requestId;
  final RequestService service;
  final RequestAction action;

  @override
  State<RequestActionDialog> createState() => _RequestActionDialogState();
}

class _RequestActionDialogState extends State<RequestActionDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _submitting = false;
  bool _needsRefresh = false;
  String? _error;

  bool get _closing => widget.action == RequestAction.close;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_submitting ||
        _needsRefresh ||
        (_closing && !_form.currentState!.validate())) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_closing) {
        await widget.service.close(widget.requestId, _reason.text.trim());
      } else {
        await widget.service.remove(widget.requestId);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        final stale = error.statusCode == 409;
        _needsRefresh = stale || error.statusCode == 404;
        _error = stale
            ? 'Status request sudah berubah. Muat ulang detail untuk melihat status terbaru.'
            : error.displayMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PopScope(
      canPop: !_submitting && !_needsRefresh,
      child: AlertDialog(
        scrollable: true,
        constraints: const BoxConstraints(
          maxWidth: requestMobileWidth - 2 * AppSpacing.pageInset,
        ),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageInset,
          vertical: AppSpacing.extraLarge,
        ),
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
        titleTextStyle: theme.textTheme.titleLarge,
        contentTextStyle: theme.textTheme.bodyLarge?.copyWith(
          color: colors.onSurfaceVariant,
        ),
        title: Text(
          _closing ? 'Tutup request?' : 'Hapus atau arsipkan request?',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _closing
                  ? 'Request berhenti menerima penawaran baru. Penawaran yang masih menunggu dibatalkan. Reservasi yang sudah diterima dan pickup tetap berjalan.'
                  : 'Request tanpa riwayat reservasi dihapus permanen. Request yang memiliki riwayat reservasi diarsipkan dan penawaran yang masih menunggu dibatalkan. Reservasi yang sudah diterima dan pickup tetap berjalan.',
            ),
            if (_closing) ...[
              const SizedBox(height: AppSpacing.medium),
              Form(
                key: _form,
                child: TextFormField(
                  controller: _reason,
                  enabled: !_submitting && !_needsRefresh,
                  minLines: 2,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Alasan penutupan',
                    counterText: '',
                  ),
                  validator: (value) {
                    final length = (value ?? '').trim().runes.length;
                    return length == 0 || length > 1000
                        ? 'Isi alasan penutupan sepanjang 1–1000 karakter.'
                        : null;
                  },
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.medium),
              Text(_error!, style: TextStyle(color: colors.error)),
            ],
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.small,
              children: [
                if (_needsRefresh)
                  OutlinedButton(
                    style: requestSecondaryButton(colors),
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Muat ulang detail'),
                  )
                else ...[
                  OutlinedButton(
                    style: requestSecondaryButton(colors),
                    onPressed: _submitting
                        ? null
                        : () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    style: requestButtonSize.merge(
                      FilledButton.styleFrom(
                        backgroundColor: colors.error,
                        foregroundColor: colors.onError,
                      ),
                    ),
                    onPressed: _submitting ? null : _confirm,
                    child: Text(
                      _submitting
                          ? 'Memproses…'
                          : _closing
                          ? 'Ya, tutup request'
                          : 'Ya, hapus / arsipkan',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
