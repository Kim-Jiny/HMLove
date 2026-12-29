import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../providers/fight_provider.dart';
import '../../widgets/soft_ui.dart';
import '../../widgets/common/unsaved_guard.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';

class FightWriteScreen extends ConsumerStatefulWidget {
  final Fight? fight; // Optional fight data for edit mode

  const FightWriteScreen({super.key, this.fight});

  @override
  ConsumerState<FightWriteScreen> createState() => _FightWriteScreenState();
}

class _FightWriteScreenState extends ConsumerState<FightWriteScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _reasonController;
  late final TextEditingController _resolutionController;
  late final TextEditingController _reflectionController;
  late DateTime _selectedDate;
  bool _isResolved = false;
  bool _isSaving = false;

  bool get _isEditMode => widget.fight != null;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(
      text: _isEditMode ? widget.fight!.reason : '',
    );
    _resolutionController = TextEditingController(
      text: _isEditMode ? widget.fight!.resolution ?? '' : '',
    );
    _reflectionController = TextEditingController(
      text: _isEditMode ? widget.fight!.reflection ?? '' : '',
    );
    _selectedDate = _isEditMode ? widget.fight!.date : DateTime.now();
    _isResolved = _isEditMode ? widget.fight!.isResolved : false;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _resolutionController.dispose();
    _reflectionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: AppTheme.primaryColor),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final notifier = ref.read(fightProvider.notifier);
    String? optional(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final ok = _isEditMode
        ? await notifier.updateFight(
            id: widget.fight!.id,
            date: _selectedDate,
            reason: _reasonController.text.trim(),
            resolution: optional(_resolutionController),
            reflection: optional(_reflectionController),
            isResolved: _isResolved,
          )
        : await notifier.createFight(
            date: _selectedDate,
            reason: _reasonController.text.trim(),
            resolution: optional(_resolutionController),
            reflection: optional(_reflectionController),
            isResolved: _isResolved,
          );

    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!ok) {
      showTopSnackBar(
        context,
        ref.read(fightProvider).error ?? '저장에 실패했습니다',
        isError: true,
      );
      return;
    }
    context.pop();
  }

  bool get _isDirty {
    final original = widget.fight;
    return _reasonController.text != (original?.reason ?? '') ||
        _resolutionController.text != (original?.resolution ?? '') ||
        _reflectionController.text != (original?.reflection ?? '') ||
        _isResolved != (original?.isResolved ?? false) ||
        (original != null && _selectedDate != original.date);
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedGuard(
      isDirty: () => _isDirty,
      watch: [_reasonController, _resolutionController, _reflectionController],
      child: _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? '수정하기' : '다툼 기록하기'),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primaryColor,
                      ),
                    )
                  : Text(
                      '저장',
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w600,
                        fontSize: AppType.body,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.page),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Date picker
              const _FieldLabel(label: '날짜'),
              const SizedBox(height: AppSpace.sm),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.lg,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: AppTheme.primaryColor,
                      ),
                      const SizedBox(width: AppSpace.md),
                      Text(
                        DateFormat(
                          'yyyy년 M월 d일 (E)',
                          'ko',
                        ).format(_selectedDate),
                        style: TextStyle(
                          fontSize: AppType.body,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xxl),

              // Reason
              const _FieldLabel(label: '다툼 이유'),
              const SizedBox(height: AppSpace.sm),
              TextFormField(
                controller: _reasonController,
                maxLines: 4,
                decoration: const InputDecoration(hintText: '어떤 일로 다투었나요?'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '다툼 이유를 입력해주세요';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpace.xxl),

              // Resolution
              const _FieldLabel(label: '해결 방법', optional: true),
              const SizedBox(height: AppSpace.sm),
              TextFormField(
                controller: _resolutionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: '어떻게 해결했나요? (또는 해결 방법을 적어보세요)',
                ),
              ),
              const SizedBox(height: AppSpace.xxl),

              // Reflection
              const _FieldLabel(label: '반성 / 느낀 점', optional: true),
              const SizedBox(height: AppSpace.sm),
              TextFormField(
                controller: _reflectionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: '이 다툼을 통해 느낀 점이 있나요?',
                ),
              ),
              const SizedBox(height: AppSpace.xxl),

              // Resolved toggle
              CartoonCard(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.sm,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _isResolved
                              ? AppTheme.successColor.withValues(alpha: 0.1)
                              : AppTheme.errorColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _isResolved
                              ? Icons.check_circle
                              : Icons.pending_outlined,
                          color: _isResolved
                              ? AppTheme.successColor
                              : AppTheme.errorColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '해결 여부',
                              style: TextStyle(
                                fontSize: AppType.body,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              _isResolved ? '해결되었어요' : '아직 해결하지 못했어요',
                              style: TextStyle(
                                fontSize: AppType.caption,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isResolved,
                        onChanged: (value) {
                          setState(() => _isResolved = value);
                        },
                        activeThumbColor: AppTheme.successColor,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool optional;

  const _FieldLabel({required this.label, this.optional = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppType.sub,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        if (optional) ...[
          const SizedBox(width: AppSpace.xs),
          Text(
            '(선택)',
            style: TextStyle(
              fontSize: AppType.caption,
              color: AppTheme.textHint,
            ),
          ),
        ],
      ],
    );
  }
}
