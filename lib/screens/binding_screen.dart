import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/binding_service.dart';
import '../services/diary_service.dart';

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
  final DiaryService _diaryService = DiaryService();
  final TextEditingController _codeController = TextEditingController();

  bool _isLoading = false;
  bool _isBound = false;
  bool _hasCreatedBinding = false; // 是否已创建绑定码
  String? _bindingCode;
  String? _partnerId;

  @override
  void initState() {
    super.initState();
    _checkBindingStatus();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _checkBindingStatus() async {
    setState(() => _isLoading = true);
    try {
      final bindingInfo =
          await _diaryService.getBindingInfo(widget.currentUserId);
      if (bindingInfo != null) {
        setState(() {
          _isBound = true;
          _hasCreatedBinding = true;
          _bindingCode = bindingInfo['bindingCode'];
          _partnerId = bindingInfo['partnerId'];
        });
      } else {
        setState(() {
          _isBound = false;
          _hasCreatedBinding = false;
          _bindingCode = null;
          _partnerId = null;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('检查绑定状态失败: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _createBinding() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final binding = await _bindingService.createBinding(widget.currentUserId);

      // 调试：查看所有绑定记录
      final allBindings = await _bindingService.getAllBindings();
      print('创建绑定后，数据库中的所有绑定记录: $allBindings');

      // 调试：查看特定绑定码的记录
      final bindingRecord =
          await _bindingService.getBindingByCode(binding.bindingCode);
      print('创建的绑定记录详情: $bindingRecord');

      // 调试：查看当前用户的绑定记录
      final userBindings =
          await _bindingService.getBindingsByUserId(widget.currentUserId);
      print('当前用户的绑定记录: $userBindings');

      setState(() {
        _hasCreatedBinding = true;
        _bindingCode = binding.bindingCode;
        _isBound = false; // 还没有完成绑定
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('绑定码已生成: ${binding.bindingCode}'),
          duration: const Duration(seconds: 5),
        ),
      );

      widget.onBindingChanged?.call();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('创建绑定失败: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _joinBinding() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入绑定码')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      // 调试：查看所有绑定记录
      final allBindings = await _bindingService.getAllBindings();
      print('加入绑定前，数据库中的所有绑定记录: $allBindings');
      print('尝试加入绑定码: $code');

      // 调试：查看特定绑定码的记录
      final bindingRecord = await _bindingService.getBindingByCode(code);
      print('要加入的绑定记录详情: $bindingRecord');

      // 调试：查看当前用户的绑定记录
      final userBindings =
          await _bindingService.getBindingsByUserId(widget.currentUserId);
      print('当前用户的绑定记录: $userBindings');

      final binding = await _bindingService.joinBinding(
        widget.currentUserId,
        code,
      );
      if (binding != null) {
        setState(() {
          _isBound = true;
          _hasCreatedBinding = true;
          _bindingCode = binding.bindingCode;
          _partnerId = binding.getOtherUserId(widget.currentUserId);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('绑定成功！')),
        );

        widget.onBindingChanged?.call();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('绑定码无效或已被使用')),
        );
      }
    } catch (e) {
      print('加入绑定错误: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加入绑定失败: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _unbind() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('解除绑定'),
        content: const Text('确定要解除绑定吗？解除后双方将无法再共享日记。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('解除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isLoading = true);
      try {
        await _bindingService.unbindUsers(widget.currentUserId);
        setState(() {
          _isBound = false;
          _hasCreatedBinding = false;
          _bindingCode = null;
          _partnerId = null;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已解除绑定')),
        );

        widget.onBindingChanged?.call();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('解除绑定失败: $e')),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  void _copyBindingCode() {
    if (_bindingCode != null) {
      Clipboard.setData(ClipboardData(text: _bindingCode!));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('绑定码已复制到剪贴板')),
      );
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
          : _isBound
              ? _buildBoundState()
              : _hasCreatedBinding
                  ? _buildWaitingState()
                  : _buildUnboundState(),
    );
  }

  Widget _buildWaitingState() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(
                    Icons.hourglass_empty,
                    size: 64,
                    color: Colors.orange,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '等待朋友加入',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: Colors.orange,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '已生成绑定码，等待朋友输入绑定码加入...',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (_bindingCode != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '绑定码',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _bindingCode!,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  letterSpacing: 2,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        IconButton(
                          onPressed: _copyBindingCode,
                          icon: const Icon(Icons.copy),
                          tooltip: '复制绑定码',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '请将此绑定码分享给朋友，让他们加入绑定',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[600],
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          ElevatedButton.icon(
            onPressed: _unbind,
            icon: const Icon(Icons.cancel),
            label: const Text('取消绑定'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnboundState() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(
                    Icons.link,
                    size: 64,
                    color: Theme.of(context).primaryColor,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '绑定功能',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '与朋友绑定后，你们可以共享日记内容，一起记录美好时光！',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _createBinding,
            icon: const Icon(Icons.add),
            label: const Text('创建绑定'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            '已有绑定码？',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _codeController,
            decoration: const InputDecoration(
              labelText: '输入绑定码',
              hintText: '请输入6位数字绑定码',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.code),
            ),
            keyboardType: TextInputType.number,
            maxLength: 6,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _joinBinding,
            icon: const Icon(Icons.login),
            label: const Text('加入绑定'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoundState() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(
                    Icons.check_circle,
                    size: 64,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '已绑定',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: Colors.green,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _partnerId != null ? '已与朋友绑定，可以共享日记了！' : '等待朋友加入绑定...',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (_bindingCode != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '绑定码',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _bindingCode!,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  letterSpacing: 2,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        IconButton(
                          onPressed: _copyBindingCode,
                          icon: const Icon(Icons.copy),
                          tooltip: '复制绑定码',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '请将此绑定码分享给朋友，让他们加入绑定',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[600],
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          ElevatedButton.icon(
            onPressed: _unbind,
            icon: const Icon(Icons.link_off),
            label: const Text('解除绑定'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }
}
