import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 가족 실시간 공유 & 6자리 초대 코드 생성/참여 바텀시트
class FamilyShareSheet extends StatefulWidget {
  const FamilyShareSheet({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  State<FamilyShareSheet> createState() => _FamilyShareSheetState();
}

class _FamilyShareSheetState extends State<FamilyShareSheet> {
  final _codeController = TextEditingController();
  final _nicknameController = TextEditingController();
  bool _isJoining = false;
  String? _errorText;
  bool _copied = false;

  @override
  void dispose() {
    _codeController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _copyInviteCode(String code) async {
    await Clipboard.setData(
      ClipboardData(
        text: '[PetDose] 우리 아이 투약 기록 함께 공유해요! 앱에서 가족 초대 코드 $code 를 입력해주세요.',
      ),
    );
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _handleJoinFamily() async {
    final code = _codeController.text.trim().toUpperCase();
    final nickname = _nicknameController.text.trim();
    if (code.length != 6) {
      setState(() => _errorText = '6자리 초대 코드를 입력해주세요.');
      return;
    }

    setState(() {
      _isJoining = true;
      _errorText = null;
    });

    final ok = await widget.controller.joinFamilyByCode(
      inviteCode: code,
      nickname: nickname.isEmpty ? '가족' : nickname,
    );

    if (!mounted) return;
    setState(() => _isJoining = false);
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _errorText = '초대 코드를 찾을 수 없어요. 6자리를 다시 확인해주세요.');
    }
  }

  Future<void> _handleCreateFamily() async {
    final nickname = _nicknameController.text.trim();
    setState(() {
      _isJoining = true;
      _errorText = null;
    });
    await widget.controller.createNewFamily(
      nickname: nickname.isEmpty ? widget.controller.currentMember.nickname : nickname,
    );
    if (!mounted) return;
    setState(() => _isJoining = false);
  }

  Future<void> _handleEditNickname(String currentNickname) async {
    final editController = TextEditingController(text: currentNickname);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('내 호칭 변경'),
        content: TextField(
          key: const ValueKey('edit_nickname_dialog_field'),
          controller: editController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '예: 엄마, 아빠, 언니',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(editController.text.trim()),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.textPrimary,
              foregroundColor: Colors.white,
            ),
            child: const Text('저장'),
          ),
        ],
      ),
    );
    editController.dispose();
    if (updated != null && updated.isNotEmpty) {
      widget.controller.updateMyNickname(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final family = widget.controller.family;
        final members = widget.controller.familyMembers;
        final current = widget.controller.currentMember;
        final isRealtime = widget.controller.isRealtimeConnected;

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              20 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 제목 + 실시간 연결 배지
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '가족 실시간 공유',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.emeraldSoft,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.emeraldBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.emerald,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isRealtime ? '실시간 동기화 중' : '체험 모드 · 동기화 준비',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.emeraldDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '같은 가족 그룹에 참여하면 엄마·아빠 폰에 투약 상태가 실시간 반영되어 중복 투약을 방지해요.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 6자리 초대 코드 카드 + 원탭 복사
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '우리 가족 6자리 초대 코드',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                family.inviteCode,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 3.0,
                                  color: AppColors.textPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => _copyInviteCode(family.inviteCode),
                          icon: Icon(
                            _copied ? Icons.check_rounded : Icons.copy_rounded,
                            size: 16,
                          ),
                          label: Text(_copied ? '복사됨' : '코드 복사'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _copied
                                ? AppColors.emerald
                                : AppColors.textPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 가족 구성원 목록 (체험 모드에서는 탭해서 기록자 전환 + 내 호칭 변경)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '참여 중인 가족 (${members.length}명)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('edit_my_nickname_button'),
                        onPressed: () => _handleEditNickname(current.nickname),
                        icon: const Icon(Icons.edit_outlined, size: 14),
                        label: const Text(
                          '내 호칭 변경',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final member in members)
                        ChoiceChip(
                          label: Text(
                            member.id == current.id
                                ? '${member.nickname} (나)'
                                : member.nickname,
                          ),
                          selected: member.id == current.id,
                          onSelected: (_) {
                            if (!isRealtime) {
                              widget.controller.switchCurrentMember(member.id);
                            }
                          },
                          selectedColor: AppColors.emeraldSoft,
                          side: BorderSide(
                            color: member.id == current.id
                                ? AppColors.emerald
                                : AppColors.border,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: member.id == current.id
                                ? AppColors.emeraldDark
                                : AppColors.textPrimary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  // 다른 가족 초대 코드로 합류하기
                  const Text(
                    '초대 코드로 가족 합류 / 새 가족 만들기',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeController,
                          maxLength: 6,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            counterText: '',
                            hintText: '6자리 코드 (예: PD4829)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _nicknameController,
                          decoration: const InputDecoration(
                            hintText: '내 호칭 (예: 아빠)',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _errorText!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.coralDark,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _isJoining ? null : _handleJoinFamily,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.textPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            '코드로 합류하기',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _isJoining ? null : _handleCreateFamily,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          side: const BorderSide(color: AppColors.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          '새 코드 발급',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
