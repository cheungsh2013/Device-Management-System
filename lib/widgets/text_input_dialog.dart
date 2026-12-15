import 'package:flutter/material.dart';

/// 單一文字輸入對話框。
///
/// Controller 由對話框自己嘅 State 擁有，喺 State.dispose 先釋放。
/// 唔可以喺 showDialog 個 Future 完成後即刻 dispose：嗰陣退場動畫
/// 未完，TextField 仲喺 tree 入面，會觸發 framework 嘅
/// '_dependents.isEmpty' assertion（紅色錯誤畫面）。
class TextInputDialog extends StatefulWidget {
  final String title;
  final String label;
  final String? hint;
  final String initial;
  final String confirmLabel;
  final String emptyMessage;
  final String? suffixText;
  final int maxLines;

  const TextInputDialog({
    super.key,
    required this.title,
    required this.label,
    this.hint,
    this.initial = '',
    this.confirmLabel = '確定',
    this.emptyMessage = '請輸入內容',
    this.suffixText,
    this.maxLines = 1,
  });

  @override
  State<TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<TextInputDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.emptyMessage)),
      );
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: widget.maxLines,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          suffixText: widget.suffixText,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// 顯示 [TextInputDialog]，回傳 trim 咗嘅文字；取消回傳 null。
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
  String initial = '',
  String confirmLabel = '確定',
  String emptyMessage = '請輸入內容',
  String? suffixText,
  int maxLines = 1,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => TextInputDialog(
      title: title,
      label: label,
      hint: hint,
      initial: initial,
      confirmLabel: confirmLabel,
      emptyMessage: emptyMessage,
      suffixText: suffixText,
      maxLines: maxLines,
    ),
  );
}
