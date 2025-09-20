import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_binding.dart';

class BindingService {
  static final BindingService _instance = BindingService._internal();
  factory BindingService() => _instance;
  BindingService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _collectionName = 'user_bindings';

  // 生成6位数字绑定码
  String _generateBindingCode() {
    final random = Random();
    return (100000 + random.nextInt(900000)).toString();
  }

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

  // 创建绑定关系
  Future<UserBinding> createBinding(String userId1) async {
    // 检查用户是否已有激活绑定
    if (await _hasActiveBinding(userId1)) {
      throw Exception('你已在一个激活的绑定中，请先解除再创建');
    }

    final bindingCode = _generateBindingCode();
    final bindingId = DateTime.now().millisecondsSinceEpoch.toString();
    final createdTime = DateTime.now();

    final bindingData = {
      'id': bindingId,
      'userId1': userId1,
      'userId2': null,
      'bindingCode': bindingCode,
      'createdAt': Timestamp.fromDate(createdTime),
      'isActive': true,
    };

    // 保存到 Firestore
    await _firestore
        .collection(_collectionName)
        .doc(bindingId)
        .set(bindingData);

    return UserBinding(
      id: bindingId,
      userId1: userId1,
      userId2: null,
      bindingCode: bindingCode,
      createdAt: createdTime,
      isActive: true,
    );
  }

  // 加入绑定
  Future<UserBinding?> joinBinding(String userId, String bindingCode) async {
    // 检查用户是否已有激活绑定
    if (await _hasActiveBinding(userId)) {
      throw Exception('你已在一个激活的绑定中，请先解除再加入');
    }

    // 查找绑定码
    final querySnapshot = await _firestore
        .collection(_collectionName)
        .where('bindingCode', isEqualTo: bindingCode)
        .where('isActive', isEqualTo: true)
        .limit(1)
        .get();

    if (querySnapshot.docs.isEmpty) {
      throw Exception('绑定码不存在或已失效');
    }

    final doc = querySnapshot.docs.first;
    final data = doc.data();

    // 检查是否是自己的绑定码
    if (data['userId1'] == userId) {
      throw Exception('不能使用自己创建的绑定码');
    }

    // 检查是否已被其他人使用
    if (data['userId2'] != null && data['userId2'] != userId) {
      throw Exception('绑定码已被其他人使用');
    }

    // 更新绑定记录
    await doc.reference.update({
      'userId2': userId,
    });

    // 返回更新后的绑定信息
    final updatedData = {
      ...data,
      'userId2': userId,
    };

    return UserBinding.fromFirestoreMap(updatedData);
  }

  // 获取用户的激活绑定
  Future<UserBinding?> getActiveBinding(String userId) async {
    final querySnapshot = await _firestore
        .collection(_collectionName)
        .where('isActive', isEqualTo: true)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .limit(1)
        .get();

    if (querySnapshot.docs.isEmpty) return null;

    final data = querySnapshot.docs.first.data();
    return UserBinding.fromFirestoreMap(data);
  }

  // 解除绑定
  Future<void> unbindUsers(String userId) async {
    final querySnapshot = await _firestore
        .collection(_collectionName)
        .where('isActive', isEqualTo: true)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .get();

    final batch = _firestore.batch();
    for (final doc in querySnapshot.docs) {
      batch.update(doc.reference, {'isActive': false});
    }
    await batch.commit();
  }

  // 监听绑定状态变化
  Stream<UserBinding?> watchActiveBinding(String userId) {
    return _firestore
        .collection(_collectionName)
        .where('isActive', isEqualTo: true)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .limit(1)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      return UserBinding.fromFirestoreMap(snapshot.docs.first.data());
    });
  }

  // 调试方法：获取所有绑定记录
  Future<List<Map<String, dynamic>>> getAllBindings() async {
    final querySnapshot = await _firestore.collection(_collectionName).get();

    return querySnapshot.docs
        .map((doc) => {
              'id': doc.id,
              ...doc.data(),
            })
        .toList();
  }

  // 获取特定绑定码的记录（用于调试）
  Future<Map<String, dynamic>?> getBindingByCode(String bindingCode) async {
    final querySnapshot = await _firestore
        .collection(_collectionName)
        .where('bindingCode', isEqualTo: bindingCode)
        .limit(1)
        .get();

    if (querySnapshot.docs.isNotEmpty) {
      final doc = querySnapshot.docs.first;
      return {
        'id': doc.id,
        ...doc.data(),
      };
    }
    return null;
  }

  // 查询用户的所有绑定记录
  Future<List<Map<String, dynamic>>> getBindingsByUserId(String userId) async {
    final querySnapshot = await _firestore
        .collection(_collectionName)
        .where(Filter.or(
          Filter('userId1', isEqualTo: userId),
          Filter('userId2', isEqualTo: userId),
        ))
        .get();

    return querySnapshot.docs
        .map((doc) => {
              'id': doc.id,
              ...doc.data(),
            })
        .toList();
  }

  // // 检查用户是否已绑定
  // Future<bool> isUserBound(String userId) async {
  //   final binding = await getActiveBinding(userId);
  //   return binding != null;
  // }

  // // 获取绑定的另一个用户ID
  // Future<String?> getBoundUserId(String currentUserId) async {
  //   final binding = await getActiveBinding(currentUserId);
  //   return binding?.getOtherUserId(currentUserId);
  // }

  // // 获取绑定历史
  // Future<List<UserBinding>> getBindingHistory(String userId) async {
  //   final db = await database;

  //   final List<Map<String, dynamic>> maps = await db.query(
  //     _tableName,
  //     where: 'user_id_1 = ? OR user_id_2 = ?',
  //     whereArgs: [userId, userId],
  //     orderBy: 'created_at DESC',
  //   );

  //   return maps.map((map) => UserBinding.fromMap(map)).toList();
  // }

  // // 验证绑定码是否存在
  // Future<bool> isBindingCodeValid(String bindingCode) async {
  //   final db = await database;

  //   final List<Map<String, dynamic>> maps = await db.query(
  //     _tableName,
  //     where: 'binding_code = ? AND is_active = 1',
  //     whereArgs: [bindingCode],
  //   );

  //   return maps.isNotEmpty;
  // }

  // // 调试方法：获取绑定码的详细信息
  // Future<Map<String, dynamic>?> getBindingCodeInfo(String bindingCode) async {
  //   final db = await database;

  //   final List<Map<String, dynamic>> maps = await db.query(
  //     _tableName,
  //     where: 'binding_code = ?',
  //     whereArgs: [bindingCode],
  //   );

  //   if (maps.isEmpty) {
  //     return null;
  //   }

  //   return maps.first;
  // }

  // // 调试方法：获取所有绑定记录
  // Future<List<Map<String, dynamic>>> getAllBindings() async {
  //   final db = await database;
  //   return await db.query(_tableName, orderBy: 'created_at DESC');
  // }

  // // 检查绑定码是否可用（未被第二个用户使用）
  // Future<bool> isBindingCodeAvailable(String bindingCode) async {
  //   final db = await database;

  //   final List<Map<String, dynamic>> maps = await db.query(
  //     _tableName,
  //     where:
  //         'binding_code = ? AND is_active = 1 AND (user_id_2 = "" OR user_id_2 IS NULL)',
  //     whereArgs: [bindingCode],
  //   );

  //   return maps.isNotEmpty;
  // }
}
