import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/binding_service.dart';
import '../models/user_binding.dart';
import '../models/binding_invitation.dart';
import 'dart:async';

class BindingScreen extends StatefulWidget {
  final String currentUserId;
  final VoidCallback? onBindingChanged;

  const BindingScreen({
    super.key,
    required this.currentUserId,
    this.onBindingChanged,
  });

  @override
  State<BindingScreen> createState() => _BindingScreenState();
}

class _BindingScreenState extends State<BindingScreen> {
  final BindingService _bindingService = BindingService();
  final TextEditingController _emailController = TextEditingController();

  StreamSubscription<UserBinding?>? _sub;
  StreamSubscription<List<BindingInvitation>>? _invitationsSub;

  bool _isLoading = false;
  bool _isBound = false;
  bool _showEmailInvite = false;

  // 邮箱邀请相关
  List<BindingInvitation> _pendingInvitations = [];
  List<BindingInvitation> _sentInvitations = [];
  List<BindingInvitation> _allPendingInvitations = [];
  List<BindingInvitation> _allSentInvitations = [];
  bool _showMorePending = false;
  bool _showMoreSent = false;

  @override
  void initState() {
    super.initState();
    _checkBindingStatus();
    _loadInvitations();
    _sub = _bindingService
        .watchActiveBinding(widget.currentUserId)
        .listen(_applyBindingStateFromModel);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _invitationsSub?.cancel();
    _emailController.dispose();
    super.dispose();
  }

  void _applyBindingStateFromModel(UserBinding? binding) {
    if (!mounted) return;
    if (binding == null) {
      setState(() {
        _isBound = false;
      });
      // 当绑定被解除时，重新加载邀请以更新状态
      _loadInvitations();
      return;
    }
    final partner = binding.getOtherUserId(widget.currentUserId);
    setState(() {
      _isBound = partner != null;
    });
  }

  Future<void> _checkBindingStatus() async {
    setState(() => _isLoading = true);
    try {
      final bindingInfo =
          await _bindingService.getActiveBinding(widget.currentUserId);
      _applyBindingStateFromModel(bindingInfo);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('检查绑定状态失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _unbind() async {
    setState(() => _isLoading = true);
    try {
      await _bindingService.unbindUsers(widget.currentUserId);
      _applyBindingStateFromModel(null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已解除绑定')),
        );
        widget.onBindingChanged?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('解除绑定失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('绑定设置'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 绑定状态
                  if (_isBound) _buildBoundState() else _buildUnboundState(),

                  // 邀请部分（历史记录）
                  _buildInvitationsSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildUnboundState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '通过邮箱邀请绑定',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 16),
                Text(
                  '输入对方的邮箱地址发送绑定邀请，对方会在app内收到通知并可以接受邀请',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey[600],
                      ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBoundState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.green[50]!, Colors.green[100]!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.green[200]!, width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.check_circle,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '已绑定',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[800],
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '你现在可以与绑定伙伴共享日记了',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Colors.green[700],
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red[200]!, width: 1),
          ),
          child: ElevatedButton.icon(
            onPressed: _unbind,
            icon: const Icon(Icons.link_off, size: 20),
            label: const Text('解除绑定'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[50],
              foregroundColor: Colors.red[700],
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==================== 邮箱邀请相关方法 ====================

  bool _hasPendingSentInvitation() {
    return _sentInvitations.any((invitation) => invitation.status == 'pending');
  }

  void _toggleShowMorePending() {
    setState(() {
      _showMorePending = !_showMorePending;
      _pendingInvitations = _showMorePending
          ? _allPendingInvitations
          : _allPendingInvitations.take(3).toList();
    });
  }

  void _toggleShowMoreSent() {
    setState(() {
      _showMoreSent = !_showMoreSent;
      _sentInvitations = _showMoreSent
          ? _allSentInvitations
          : _allSentInvitations.take(3).toList();
    });
  }

  Future<void> _loadInvitations() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser?.email == null) return;

    try {
      // 加载待处理邀请
      final pendingInvitations =
          await _bindingService.getPendingInvitations(currentUser!.email!);

      // 加载已发送邀请
      final sentInvitations =
          await _bindingService.getSentInvitations(currentUser.uid);

      if (mounted) {
        setState(() {
          // 保存所有邀请
          _allPendingInvitations = pendingInvitations;
          _allSentInvitations = sentInvitations;
          // 只显示最近3个邀请
          _pendingInvitations = pendingInvitations.take(3).toList();
          _sentInvitations = sentInvitations.take(3).toList();
        });
      }

      // 监听待处理邀请变化
      _invitationsSub?.cancel();
      _invitationsSub = _bindingService
          .watchPendingInvitations(currentUser.email!)
          .listen((invitations) {
        if (mounted) {
          setState(() {
            // 保存所有邀请
            _allPendingInvitations = invitations;
            // 根据显示状态决定显示数量
            _pendingInvitations =
                _showMorePending ? invitations : invitations.take(3).toList();
          });
        }
      });

      // 监听已发送邀请变化
      _bindingService
          .watchSentInvitations(currentUser.uid)
          .listen((invitations) {
        if (mounted) {
          setState(() {
            // 保存所有邀请
            _allSentInvitations = invitations;
            // 根据显示状态决定显示数量
            _sentInvitations =
                _showMoreSent ? invitations : invitations.take(3).toList();
          });
        }
      });
    } catch (e) {
      print('加载邀请失败: $e');
    }
  }

  Future<void> _sendEmailInvitation() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入邮箱地址')),
      );
      return;
    }

    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入有效的邮箱地址')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _bindingService.sendBindingInvitation(inviteeEmail: email);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('邀请通知已发送！')),
        );
        _emailController.clear();
        _showEmailInvite = false;
        _loadInvitations();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('发送邀请失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _acceptInvitation(String invitationId) async {
    setState(() => _isLoading = true);

    try {
      await _bindingService.acceptInvitation(invitationId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('绑定成功！')),
        );
        _loadInvitations();
        widget.onBindingChanged?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('接受邀请失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _rejectInvitation(String invitationId) async {
    try {
      await _bindingService.rejectInvitation(invitationId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已拒绝邀请')),
        );
        _loadInvitations();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('拒绝邀请失败: $e')),
        );
      }
    }
  }

  Future<void> _cancelInvitation(String invitationId) async {
    try {
      await _bindingService.cancelInvitation(invitationId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已取消邀请')),
        );
        _loadInvitations();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('取消邀请失败: $e')),
        );
      }
    }
  }

  Widget _buildInvitationsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 待处理邀请
        if (_allPendingInvitations.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '待处理邀请',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ..._pendingInvitations.map((invitation) => _buildInvitationCard(
                invitation,
                isPending: true,
              )),
          // 加载更多按钮
          if (_allPendingInvitations.length > 3) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[200]!, width: 1),
              ),
              child: TextButton.icon(
                onPressed: _toggleShowMorePending,
                icon: Icon(
                  _showMorePending ? Icons.expand_less : Icons.expand_more,
                  color: Colors.grey[600],
                ),
                label: Text(
                  _showMorePending ? '收起' : '加载更多',
                  style: TextStyle(color: Colors.grey[600]),
                ),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],

        // 已发送邀请
        if (_allSentInvitations.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '已发送邀请',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ..._sentInvitations.map((invitation) => _buildInvitationCard(
                invitation,
                isPending: false,
              )),
          // 加载更多按钮
          if (_allSentInvitations.length > 3) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[200]!, width: 1),
              ),
              child: TextButton.icon(
                onPressed: _toggleShowMoreSent,
                icon: Icon(
                  _showMoreSent ? Icons.expand_less : Icons.expand_more,
                  color: Colors.grey[600],
                ),
                label: Text(
                  _showMoreSent ? '收起' : '加载更多',
                  style: TextStyle(color: Colors.grey[600]),
                ),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],

        // 发送邮箱邀请
        if (!_isBound) ...[
          if (!_hasPendingSentInvitation()) ...[
            if (!_showEmailInvite) ...[
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _showEmailInvite = true;
                  });
                },
                icon: const Icon(Icons.notifications),
                label: const Text('发送邀请通知'),
              ),
              const SizedBox(height: 16),
            ] else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '发送绑定邀请',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: '对方邮箱',
                          hintText: '请输入对方的邮箱地址（用于发送通知）',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.email),
                        ),
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed:
                                  _isLoading ? null : _sendEmailInvitation,
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Text('发送邀请'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _showEmailInvite = false;
                                _emailController.clear();
                              });
                            },
                            child: const Text('取消'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ] else ...[
            // 显示已有待处理邀请的提示
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.hourglass_empty,
                      color: Colors.orange,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '你已有一个待处理的邀请，请等待对方回应或取消现有邀请',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.orange[700],
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ],
    );
  }

  Widget _buildInvitationCard(BindingInvitation invitation,
      {required bool isPending}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isPending ? Colors.orange[100] : Colors.blue[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isPending ? Icons.person_add : Icons.person,
                    color: isPending ? Colors.orange[700] : Colors.blue[700],
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPending
                            ? '来自 ${invitation.inviterDisplayName} 的邀请'
                            : '发送给 ${invitation.inviteeEmail}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '邀请时间: ${_formatDate(invitation.createdAt)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey[600],
                            ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(invitation.status),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _getStatusText(invitation.status),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (invitation.isExpired)
              Text(
                '已过期',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.red,
                    ),
              ),
            if (isPending && invitation.isPending) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isLoading
                          ? null
                          : () => _acceptInvitation(invitation.id),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('接受'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isLoading
                          ? null
                          : () => _rejectInvitation(invitation.id),
                      child: const Text('拒绝'),
                    ),
                  ),
                ],
              ),
            ] else if (!isPending && invitation.status == 'pending') ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _isLoading
                      ? null
                      : () => _cancelInvitation(invitation.id),
                  child: const Text('取消邀请'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'pending':
        return '待处理';
      case 'accepted':
        return '已接受';
      case 'rejected':
        return '已拒绝';
      case 'cancelled':
        return '已取消';
      default:
        return '未知';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
