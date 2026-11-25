import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 24/11: hộp thoại nhập một dòng chữ. Hộp thoại sở hữu TextEditingController và chỉ hủy nó khi chính hộp thoại
/// bị gỡ khỏi cây (sau hiệu ứng đóng). Trước đây controller bị hủy ngay khi showDialog trả về, lúc ô nhập vẫn còn
/// trên màn (đang đóng, bàn phím đang thu) → bản debug báo lỗi `_dependents.isEmpty` (thấy trên emulator khi xác
/// nhận lý do sửa buổi điểm danh đã chốt).
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String label,
  required String confirm,
  String cancel = 'Quay lại',
  String? hint,
  int? maxLength,
  TextInputType? keyboardType,
  List<TextInputFormatter>? inputFormatters,
  Key? fieldKey,
  Key? confirmKey,

  /// Trả về null khi nội dung chưa hợp lệ (hộp thoại không đóng).
  String? Function(String text)? accept,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextInputDialog(
    title: title,
    label: label,
    confirm: confirm,
    cancel: cancel,
    hint: hint,
    maxLength: maxLength,
    keyboardType: keyboardType,
    inputFormatters: inputFormatters,
    fieldKey: fieldKey,
    confirmKey: confirmKey,
    accept: accept,
  ),
);

class _TextInputDialog extends StatefulWidget {
  final String title, label, confirm, cancel;
  final String? hint;
  final int? maxLength;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Key? fieldKey, confirmKey;
  final String? Function(String text)? accept;
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.confirm,
    required this.cancel,
    this.hint,
    this.maxLength,
    this.keyboardType,
    this.inputFormatters,
    this.fieldKey,
    this.confirmKey,
    this.accept,
  });

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _c.text.trim();
    final out = widget.accept == null
        ? (text.isEmpty ? null : text)
        : widget.accept!(text);
    if (widget.accept != null && out == null) return; // giữ hộp thoại để sửa
    Navigator.pop(context, out);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: widget.fieldKey,
      controller: _c,
      autofocus: true,
      maxLength: widget.maxLength,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
      ),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(widget.cancel),
      ),
      FilledButton(
        key: widget.confirmKey,
        onPressed: _submit,
        child: Text(widget.confirm),
      ),
    ],
  );
}
