import 'package:cloud_firestore/cloud_firestore.dart';

class UserBinding {
  final String id;
  final String userId1;
  final String? userId2; // 允许为空，表示等待第二个用户
  final DateTime createdAt;
  final bool isActive;

  UserBinding({
    required this.id,
    required this.userId1,
    this.userId2,
    required this.createdAt,
    required this.isActive,
  });

  bool get isWaiting => userId2 == null || userId2!.isEmpty;

  // 从 Firestore 数据创建 UserBinding
  factory UserBinding.fromFirestoreMap(Map<String, dynamic> map) {
    return UserBinding(
      id: map['id'],
      userId1: map['userId1'],
      userId2: map['userId2'],
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      isActive: map['isActive'] ?? false,
    );
  }

  // 转换为 Firestore 数据
  Map<String, dynamic> toFirestoreMap() {
    return {
      'id': id,
      'userId1': userId1,
      'userId2': userId2,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
    };
  }

  // 获取绑定的另一个用户ID
  String? getOtherUserId(String currentUserId) {
    if (userId1 == currentUserId) return userId2;
    if (userId2 == currentUserId) return userId1;
    return null;
  }

  // copyWith 方法
  UserBinding copyWith({
    String? id,
    String? userId1,
    String? userId2,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return UserBinding(
      id: id ?? this.id,
      userId1: userId1 ?? this.userId1,
      userId2: userId2 ?? this.userId2,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }
}
