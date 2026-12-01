import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'master_data_top_bar.dart';

enum EntityKind { kelas, mataPelajaran, tahunAjaran }

enum EntityActionType { deactivate, activate, delete }

enum EntityConfirmErrorKind { inUse, staleOrNotFound, generic }

class EntityConfirmFailure implements Exception {
  final EntityConfirmErrorKind kind;
  final String message;

  const EntityConfirmFailure(this.kind, this.message);
}

class EntityConfirmOutcome<T> {
  final T? data;
  final bool deleted;
  final bool deactivatedInstead;
  final bool reloadRequired;

  const EntityConfirmOutcome._({
    this.data,
    this.deleted = false,
    this.deactivatedInstead = false,
    this.reloadRequired = false,
  });

  factory EntityConfirmOutcome.completed({
    T? data,
    bool deleted = false,
    bool deactivatedInstead = false,
  }) {
    return EntityConfirmOutcome._(
      data: data,
      deleted: deleted,
      deactivatedInstead: deactivatedInstead,
    );
  }

  factory EntityConfirmOutcome.reloadRequired() {
    return const EntityConfirmOutcome._(reloadRequired: true);
  }
}

/// Modal konfirmasi bersama untuk aksi Nonaktifkan, Aktifkan, dan Hapus
/// pada entitas Kelas maupun Mata Pelajaran.
class EntityConfirmDialog<T> extends StatefulWidget {
  final EntityKind kind;
  final EntityActionType actionType;
  final String itemName;
  final bool isCurrentlyActive;
  final Future<T?> Function() onConfirm;
  final Future<T?> Function()? onDeactivateInstead;
  final EntityConfirmFailure Function(Object error)? mapError;

  const EntityConfirmDialog({
    super.key,
    required this.kind,
    required this.actionType,
    required this.itemName,
    required this.isCurrentlyActive,
    required this.onConfirm,
    this.onDeactivateInstead,
    this.mapError,
  });

  static Future<EntityConfirmOutcome<T>?> show<T>({
    required BuildContext context,
    required EntityKind kind,
    required EntityActionType actionType,
    required String itemName,
    required bool isCurrentlyActive,
    required Future<T?> Function() onConfirm,
    Future<T?> Function()? onDeactivateInstead,
    EntityConfirmFailure Function(Object error)? mapError,
  }) {
    return showDialog<EntityConfirmOutcome<T>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EntityConfirmDialog<T>(
        kind: kind,
        actionType: actionType,
        itemName: itemName,
        isCurrentlyActive: isCurrentlyActive,
        onConfirm: onConfirm,
        onDeactivateInstead: onDeactivateInstead,
        mapError: mapError,
      ),
    );
  }

  @override
  State<EntityConfirmDialog<T>> createState() =>
      _EntityConfirmDialogState<T>();
}

class _EntityConfirmDialogState<T> extends State<EntityConfirmDialog<T>> {
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _warningAmber = Color(0xFFD97706);
  static const Color _successGreen = Color(0xFF15803D);
  static const Color _dangerRed = Color(0xFFDC2626);

  bool _isSubmitting = false;
  EntityConfirmFailure? _errorBanner;

  String get _entityLabel {
    switch (widget.kind) {
      case EntityKind.kelas:
        return 'Kelas';
      case EntityKind.mataPelajaran:
        return 'Mata Pelajaran';
      case EntityKind.tahunAjaran:
        return 'Tahun Ajaran';
    }
  }

  String get _titleText {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return 'Nonaktifkan $_entityLabel?';
      case EntityActionType.activate:
        return 'Aktifkan $_entityLabel?';
      case EntityActionType.delete:
        return 'Hapus $_entityLabel?';
    }
  }

  String get _infoText {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return 'Data ini akan disembunyikan dari pilihan di fitur lain (Jadwal, Data Siswa), tapi riwayat tetap tersimpan.';
      case EntityActionType.delete:
        return 'Penghapusan ini permanen dan tidak bisa dibatalkan.';
      case EntityActionType.activate:
        return 'Data ini akan diaktifkan kembali dan tersedia pada pilihan aktif di fitur lain.';
    }
  }

  String get _defaultInUseMessage {
    switch (widget.kind) {
      case EntityKind.kelas:
        return 'Kelas memiliki siswa dan tidak dapat dihapus. Nonaktifkan kelas ini.';
      case EntityKind.mataPelajaran:
        return 'Mata pelajaran sedang dipakai dan tidak dapat dihapus. Nonaktifkan mata pelajaran ini.';
      case EntityKind.tahunAjaran:
        return 'Tahun ajaran memiliki data terkait dan tidak dapat dihapus';
    }
  }

  String get _deactivateShortcutLabel =>
      widget.kind == EntityKind.kelas
          ? 'Nonaktifkan Kelas Ini'
          : 'Nonaktifkan Mata Pelajaran Ini';

  Color get _infoBackgroundColor {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return const Color(0xFFFFFBEB);
      case EntityActionType.delete:
        return const Color(0xFFFEF2F2);
      case EntityActionType.activate:
        return const Color(0xFFF0FDF4);
    }
  }

  Color get _infoBorderColor {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return const Color(0xFFFDE68A);
      case EntityActionType.delete:
        return const Color(0xFFFECACA);
      case EntityActionType.activate:
        return const Color(0xFFBBF7D0);
    }
  }

  Color get _infoTextColor {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return const Color(0xFF92400E);
      case EntityActionType.delete:
        return const Color(0xFF991B1B);
      case EntityActionType.activate:
        return const Color(0xFF166534);
    }
  }

  IconData get _infoIcon {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return Icons.warning_amber_rounded;
      case EntityActionType.delete:
        return Icons.delete_forever_outlined;
      case EntityActionType.activate:
        return Icons.check_circle_outline_rounded;
    }
  }

  String get _confirmButtonLabel {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return 'Nonaktifkan';
      case EntityActionType.activate:
        return 'Aktifkan';
      case EntityActionType.delete:
        return 'Hapus Permanen';
    }
  }

  Color get _confirmButtonColor {
    switch (widget.actionType) {
      case EntityActionType.deactivate:
        return _warningAmber;
      case EntityActionType.activate:
        return _successGreen;
      case EntityActionType.delete:
        return _dangerRed;
    }
  }

  EntityConfirmFailure _classifyError(Object error) {
    if (error is EntityConfirmFailure) {
      return error;
    }
    if (widget.mapError != null) {
      return widget.mapError!(error);
    }
    return EntityConfirmFailure(
      EntityConfirmErrorKind.generic,
      error.toString(),
    );
  }

  Future<void> _executeAction({required bool useDeactivateShortcut}) async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      if (!useDeactivateShortcut) {
        _errorBanner = null;
      }
    });

    try {
      final T? result = useDeactivateShortcut
          ? await widget.onDeactivateInstead!()
          : await widget.onConfirm();
      if (!mounted) return;
      Navigator.of(context).pop(
        EntityConfirmOutcome<T>.completed(
          data: result,
          deleted:
              !useDeactivateShortcut &&
              widget.actionType == EntityActionType.delete,
          deactivatedInstead: useDeactivateShortcut,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final classified = _classifyError(error);
      setState(() {
        _isSubmitting = false;
        _errorBanner = classified;
      });
    }
  }

  Widget _buildErrorBanner(EntityConfirmFailure failure) {
    final bool isStale = failure.kind == EntityConfirmErrorKind.staleOrNotFound;
    final bool isInUse = failure.kind == EntityConfirmErrorKind.inUse;

    final Color bgColor = isStale
        ? const Color(0xFFFFFBEB)
        : const Color(0xFFFEF2F2);
    final Color borderColor = isStale
        ? const Color(0xFFF59E0B)
        : const Color(0xFFFECACA);
    final Color fgColor = isStale
        ? const Color(0xFF92400E)
        : const Color(0xFF991B1B);

    final String message = isStale
        ? 'Data ini sudah berubah, muat ulang halaman'
        : (isInUse && failure.message.trim().isEmpty
              ? _defaultInUseMessage
              : failure.message);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isStale ? Icons.sync_problem_outlined : Icons.error_outline_rounded,
            size: 18,
            color: fgColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: fgColor,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isInUse = _errorBanner?.kind == EntityConfirmErrorKind.inUse;
    final bool isStale =
        _errorBanner?.kind == EntityConfirmErrorKind.staleOrNotFound;
    final bool showDeactivateShortcut =
        isInUse &&
        widget.actionType == EntityActionType.delete &&
        widget.onDeactivateInstead != null;

    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
      actionsPadding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
      title: Text(
        _titleText,
        style: GoogleFonts.poppins(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: _textDark,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Baris ringkasan: nama kelas/mata pelajaran (tebal) + Badge Status
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.itemName,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    MasterDataStatusBadge(isActive: widget.isCurrentlyActive),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Banner error validasi / race condition / stale data di dalam modal
              if (_errorBanner != null) _buildErrorBanner(_errorBanner!),

              // Kotak peringatan / info kontekstual
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _infoBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _infoBorderColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(_infoIcon, size: 18, color: _infoTextColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _infoText,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: _infoTextColor,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          style: OutlinedButton.styleFrom(
            foregroundColor: _textMuted,
            side: const BorderSide(color: _borderColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          child: Text(
            'Batal',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (isStale)
          ElevatedButton.icon(
            onPressed: _isSubmitting
                ? null
                : () => Navigator.of(
                    context,
                  ).pop(EntityConfirmOutcome<T>.reloadRequired()),
            style: ElevatedButton.styleFrom(
              backgroundColor: _warningAmber,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(
              'Muat Ulang',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else if (showDeactivateShortcut)
          ElevatedButton(
            onPressed: _isSubmitting
                ? null
                : () => _executeAction(useDeactivateShortcut: true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _warningAmber,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _deactivateShortcutLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          )
        else if (!isInUse)
          ElevatedButton(
            onPressed: _isSubmitting
                ? null
                : () => _executeAction(useDeactivateShortcut: false),
            style: ElevatedButton.styleFrom(
              backgroundColor: _confirmButtonColor,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _confirmButtonLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
      ],
    );
  }
}
