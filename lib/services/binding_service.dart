import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_binding.dart';
import '../models/binding_invitation.dart';
import 'notification_service.dart';

class BindingService {
  static final BindingService _instance = BindingService._internal();
  factory BindingService() => _instance;
  BindingService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NotificationService _notificationService = NotificationService();
  static const String _collectionName = 'user_bindings';
  static const String _invitationsCollectionName = 'binding_invitations';

  // 检查用户是否已有激活的绑定
  Future<bool> _hasActiveBinding(String userId) async {
    final querySnapshot = await _firestore
        .collection(_collectionName)
        .where('isActive', isEqualTo: true)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .limit(1)
        .get();

    return querySnapshot.docs.isNotEmpty;
  }

  // 创建绑定关系（通过邮箱邀请）
  Future<UserBinding> createBinding(String userId1) async {
    final createdTime = DateTime.now();
    final docRef = _firestore.collection(_collectionName).doc();

    final binding = UserBinding(
      id: docRef.id,
      userId1: userId1,
      userId2: null,
      createdAt: createdTime,
      isActive: true,
    );

    await docRef.set(binding.toFirestoreMap());
    return binding;
  }

  // 获取用户的激活绑定
  Future<UserBinding?> getActiveBinding(String userId) async {
    final qs = await _firestore
        .collection(_collectionName)
        .where('isActive', isEqualTo: true)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .limit(1)
        .get();

    if (qs.docs.isEmpty) return null;

    return UserBinding.fromFirestoreMap(qs.docs.first.data());
  }

  // 解除绑定
  Future<void> unbindUsers(String userId) async {
    final qs = await _firestore
        .collection(_collectionName)
        .where('isActive', isEqualTo: true)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .get();

    final batch = _firestore.batch();
    for (final doc in qs.docs) {
      batch.update(doc.reference, {'isActive': false});

      // 将相关的已接受邀请状态更新为"已拒绝"
      final bindingId = doc.id;

      // 查找相关的已接受邀请并更新为已拒绝
      final invitationQuery = await _firestore
          .collection(_invitationsCollectionName)
          .where('bindingId', isEqualTo: bindingId)
          .where('status', isEqualTo: 'accepted')
          .get();

      for (final invitationDoc in invitationQuery.docs) {
        batch.update(invitationDoc.reference, {'status': 'rejected'});
      }
    }
    await batch.commit();
  }

  // 监听用户的激活绑定
  Stream<UserBinding?> watchActiveBinding(String userId) {
    return _firestore
        .collection(_collectionName)
        .where('isActive', isEqualTo: true)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      return UserBinding.fromFirestoreMap(snapshot.docs.first.data());
    });
  }

  // ==================== 邮箱邀请相关方法 ====================

  // 发送绑定邀请
  Future<BindingInvitation> sendBindingInvitation({
    required String inviteeEmail,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw Exception('用户未登录');
    }

    // 检查用户是否已有激活的绑定
    if (await _hasActiveBinding(currentUser.uid)) {
      throw Exception('你已在一个激活的绑定中，请先解除再创建');
    }

    // 检查是否已经发送过任何待处理的邀请
    final existingInvitation = await _firestore
        .collection(_invitationsCollectionName)
        .where('inviterId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();

    if (existingInvitation.docs.isNotEmpty) {
      throw Exception('你已有一个待处理的邀请，请等待对方回应或取消现有邀请');
    }

    // 创建邀请
    final invitationId = DateTime.now().millisecondsSinceEpoch.toString();
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(days: 7));

    final invitation = BindingInvitation(
      id: invitationId,
      inviterId: currentUser.uid,
      inviterEmail: currentUser.email ?? '',
      inviterDisplayName: currentUser.displayName ?? '用户',
      inviteeEmail: inviteeEmail,
      createdAt: now,
      expiresAt: expiresAt,
      status: 'pending',
    );

    // 保存邀请到数据库
    await _firestore
        .collection(_invitationsCollectionName)
        .doc(invitationId)
        .set(invitation.toFirestoreMap());

    // 发送推送通知
    await _notificationService.sendBindingInvitationNotification(
      inviteeEmail: inviteeEmail,
      inviterName: currentUser.displayName ?? '用户',
      invitationId: invitationId,
    );

    return invitation;
  }

  // 获取用户的待处理邀请
  Future<List<BindingInvitation>> getPendingInvitations(
      String userEmail) async {
    final querySnapshot = await _firestore
        .collection(_invitationsCollectionName)
        .where('inviteeEmail', isEqualTo: userEmail)
        .where('status', isEqualTo: 'pending')
        .get();

    return querySnapshot.docs
        .map((doc) => BindingInvitation.fromFirestoreMap(doc.data()))
        .where((invitation) => !invitation.isExpired)
        .toList();
  }

  // 获取用户发送的邀请
  Future<List<BindingInvitation>> getSentInvitations(String userId) async {
    final querySnapshot = await _firestore
        .collection(_invitationsCollectionName)
        .where('inviterId', isEqualTo: userId)
        .get();

    return querySnapshot.docs
        .map((doc) => BindingInvitation.fromFirestoreMap(doc.data()))
        .toList();
  }

  // 接受绑定邀请
  Future<UserBinding> acceptInvitation(String invitationId) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw Exception('用户未登录');
    }

    // 获取邀请
    final invitationDoc = await _firestore
        .collection(_invitationsCollectionName)
        .doc(invitationId)
        .get();

    if (!invitationDoc.exists) {
      throw Exception('邀请不存在');
    }

    final invitation =
        BindingInvitation.fromFirestoreMap(invitationDoc.data()!);

    // 检查邀请是否有效
    if (invitation.isExpired) {
      throw Exception('邀请已过期');
    }

    if (invitation.status != 'pending') {
      throw Exception('邀请已被处理');
    }

    // 检查被邀请者是否已有激活绑定
    if (await _hasActiveBinding(currentUser.uid)) {
      throw Exception('你已在一个激活的绑定中，请先解除再接受邀请');
    }

    // 检查邀请者是否仍有激活绑定
    if (await _hasActiveBinding(invitation.inviterId)) {
      throw Exception('邀请者已与其他用户绑定，邀请无效');
    }

    // 创建绑定
    final binding = await createBinding(invitation.inviterId);

    // 更新绑定，添加第二个用户
    await _firestore.collection(_collectionName).doc(binding.id).update({
      'userId2': currentUser.uid,
    });

    // 更新邀请状态
    await _firestore
        .collection(_invitationsCollectionName)
        .doc(invitationId)
        .update({
      'status': 'accepted',
      'bindingId': binding.id,
    });

    // 发送接受通知
    await _notificationService.sendBindingAcceptedNotification(
      inviterEmail: invitation.inviterEmail,
      accepterName: currentUser.displayName ?? '用户',
    );

    return binding.copyWith(userId2: currentUser.uid);
  }

  // 拒绝绑定邀请
  Future<void> rejectInvitation(String invitationId) async {
    await _firestore
        .collection(_invitationsCollectionName)
        .doc(invitationId)
        .update({
      'status': 'rejected',
    });
  }

  // 取消邀请
  Future<void> cancelInvitation(String invitationId) async {
    await _firestore
        .collection(_invitationsCollectionName)
        .doc(invitationId)
        .update({
      'status': 'cancelled',
    });
  }

  // 监听用户的待处理邀请
  Stream<List<BindingInvitation>> watchPendingInvitations(String userEmail) {
    return _firestore
        .collection(_invitationsCollectionName)
        .where('inviteeEmail', isEqualTo: userEmail)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BindingInvitation.fromFirestoreMap(doc.data()))
            .where((invitation) => !invitation.isExpired)
            .toList());
  }

  // 监听用户的所有邀请（包括已接受和已拒绝的）
  Stream<List<BindingInvitation>> watchAllInvitations(String userEmail) {
    return _firestore
        .collection(_invitationsCollectionName)
        .where('inviteeEmail', isEqualTo: userEmail)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BindingInvitation.fromFirestoreMap(doc.data()))
            .toList());
  }

  // 监听用户发送的所有邀请
  Stream<List<BindingInvitation>> watchSentInvitations(String userId) {
    return _firestore
        .collection(_invitationsCollectionName)
        .where('inviterId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BindingInvitation.fromFirestoreMap(doc.data()))
            .toList());
  }
}
