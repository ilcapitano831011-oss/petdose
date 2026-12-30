/// 가족 그룹 모델 (`families` 테이블)
class Family {
  const Family({
    required this.id,
    required this.inviteCode,
    required this.createdAt,
  });

  final String id;
  final String inviteCode; // 6자리 초대 코드
  final DateTime createdAt;

  factory Family.fromJson(Map<String, dynamic> json) {
    return Family(
      id: json['id'] as String,
      inviteCode: json['invite_code'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'invite_code': inviteCode,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

/// 가족 구성원 모델 (`family_members` 테이블)
class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.familyId,
    required this.userId,
    required this.nickname,
  });

  final String id;
  final String familyId;
  final String userId;
  final String nickname;

  FamilyMember copyWith({
    String? id,
    String? familyId,
    String? userId,
    String? nickname,
  }) {
    return FamilyMember(
      id: id ?? this.id,
      familyId: familyId ?? this.familyId,
      userId: userId ?? this.userId,
      nickname: nickname ?? this.nickname,
    );
  }

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: json['id'] as String,
      familyId: json['family_id'] as String,
      userId: json['user_id'] as String,
      nickname: json['nickname'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'family_id': familyId,
      'user_id': userId,
      'nickname': nickname,
    };
  }
}
