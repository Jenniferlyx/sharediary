import 'package:cloud_firestore/cloud_firestore.dart';

class BindingInvitation {
  final String id;
  final String inviterId;
  final String inviterEmail;
  final String inviterDisplayName;
  final String inviteeEmail;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String status; // 'pending', 'accepted', 'rejected', 'expired'
  final String? bindingId; // 如果被接受，关联的绑定ID

  BindingInvitation({
    required this.id,
    required this.inviterId,
    required this.inviterEmail,
    required this.inviterDisplayName,
    required this.inviteeEmail,
    required this.createdAt,
    required this.expiresAt,
    required this.status,
    this.bindingId,
  });

  // 从 Firestore 数据创建 BindingInvitation
  factory BindingInvitation.fromFirestoreMap(Map<String, dynamic> map) {
    return BindingInvitation(
      id: map['id'],
      inviterId: map['inviterId'],
      inviterEmail: map['inviterEmail'],
      inviterDisplayName: map['inviterDisplayName'],
      inviteeEmail: map['inviteeEmail'],
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      expiresAt: (map['expiresAt'] as Timestamp).toDate(),
      status: map['status'] ?? 'pending',
      bindingId: map['bindingId'],
    );
  }

  // 转换为 Firestore 数据
  Map<String, dynamic> toFirestoreMap() {
    return {
      'id': id,
      'inviterId': inviterId,
      'inviterEmail': inviterEmail,
      'inviterDisplayName': inviterDisplayName,
      'inviteeEmail': inviteeEmail,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': Timestamp.fromDate(expiresAt),
      'status': status,
      'bindingId': bindingId,
    };
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isPending => status == 'pending' && !isExpired;
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';
}
