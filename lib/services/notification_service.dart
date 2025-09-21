import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 初始化通知服务
  Future<void> initialize() async {
    print('通知服务已初始化');
    // 这里可以添加其他初始化逻辑
  }

  // 保存用户通知设置
  Future<void> _saveUserNotificationSettings() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await _firestore.collection('users').doc(user.uid).set({
          'notificationEnabled': true,
          'lastUpdated': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      print('保存用户通知设置失败: $e');
    }
  }

  // 发送绑定邀请通知
  Future<void> sendBindingInvitationNotification({
    required String inviteeEmail,
    required String inviterName,
    required String invitationId,
  }) async {
    try {
      print('发送绑定邀请通知到: $inviteeEmail');
      print('邀请者: $inviterName');
      print('邀请ID: $invitationId');

      // 这里可以添加本地通知或其他通知方式
      // 在实际应用中，可以通过后端服务发送推送通知
    } catch (e) {
      print('发送绑定邀请通知失败: $e');
    }
  }

  // 发送绑定接受通知
  Future<void> sendBindingAcceptedNotification({
    required String inviterEmail,
    required String accepterName,
  }) async {
    try {
      print('发送绑定接受通知到: $inviterEmail');
      print('接受者: $accepterName');

      // 这里可以添加本地通知或其他通知方式
      // 在实际应用中，可以通过后端服务发送推送通知
    } catch (e) {
      print('发送绑定接受通知失败: $e');
    }
  }
}
