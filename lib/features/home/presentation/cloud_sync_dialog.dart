import 'package:flutter/material.dart';

import '../../../core/services/app_state.dart';
import '../../../core/services/cloud_sync_service.dart';

class CloudSyncDialog extends StatefulWidget {
  const CloudSyncDialog({super.key});

  @override
  State<CloudSyncDialog> createState() => _CloudSyncDialogState();
}

class _CloudSyncDialogState extends State<CloudSyncDialog> {
  late TextEditingController _urlCtrl;
  late TextEditingController _tokenCtrl;
  bool _initialized = false;
  bool _obscureToken = true;
  String? _feedback;
  bool _feedbackOk = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final cfg = AppStateScope.of(context).cloudConfig;
    _urlCtrl = TextEditingController(text: cfg.scriptUrl);
    _tokenCtrl = TextEditingController(text: cfg.accessToken);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveOnly(AppState state) async {
    await state.saveCloudConfig(
      CloudSyncConfig(
        scriptUrl: _urlCtrl.text.trim(),
        accessToken: _tokenCtrl.text.trim(),
      ),
    );
    setState(() {
      _feedbackOk = true;
      _feedback = '連線設定已儲存於本機瀏覽器／手機';
    });
  }

  Future<void> _handlePull(AppState state) async {
    await _saveOnly(state);
    final res = await state.pullFromGoogleSheets();
    if (!mounted) return;
    setState(() {
      _feedbackOk = res.ok;
      _feedback = res.message;
    });
  }

  Future<void> _handlePush(AppState state, {bool force = false}) async {
    await _saveOnly(state);
    final res = await state.pushToGoogleSheets(force: force);
    if (!mounted) return;
    if (res.conflict) {
      final action = await showCloudConflictDialog(context, state, res);
      if (!mounted) return;
      if (action == 'pull') {
        await _handlePull(state);
      } else if (action == 'force') {
        await _handlePush(state, force: true);
      }
      return;
    }
    setState(() {
      _feedbackOk = res.ok;
      _feedback = res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.cloud_sync_outlined, color: Color(0xFF1A56DB)),
          SizedBox(width: 8),
          Text('Google 試算表雲端同步設定'),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Text(
                  '串接方式：新建 Google 試算表 → 擴充功能 → Apps Script → 貼上專案中 google_sheets/Code.gs → 部署為「網頁應用程式（所有人可存取）」→ 將網址貼到下方即可雙向同步！',
                  style: TextStyle(fontSize: 12, color: Color(0xFF1E3A8A), height: 1.45),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Google Apps Script 網頁應用程式網址 (URL)',
                  hintText: 'https://script.google.com/macros/s/.../exec',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _tokenCtrl,
                obscureText: _obscureToken,
                decoration: InputDecoration(
                  labelText: '公司存取密碼（需與 Code.gs 內 ACCESS_TOKEN 一致）',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureToken ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () => setState(() => _obscureToken = !_obscureToken),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: state.isSyncing ? null : () => _handlePush(state),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: const Text('上傳目前資料到試算表'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: state.isSyncing ? null : () => _handlePull(state),
                    icon: const Icon(Icons.cloud_download_outlined, size: 18),
                    label: const Text('從試算表載入最新資料'),
                  ),
                  OutlinedButton(
                    onPressed: state.isSyncing ? null : () => _saveOnly(state),
                    child: const Text('僅儲存設定'),
                  ),
                ],
              ),
              if (state.isSyncing) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (_feedback != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _feedbackOk ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _feedback!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _feedbackOk
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB91C1C),
                    ),
                  ),
                ),
              ],
              const Divider(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '本機已自動開啟即時存檔，重整瀏覽器資料不會遺失。',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await state.resetToSampleData();
                      if (!mounted) return;
                      setState(() {
                        _feedbackOk = true;
                        _feedback = '已恢復預設 50 車／50 人台北範例資料';
                      });
                    },
                    icon: const Icon(Icons.restart_alt, size: 16),
                    label: const Text('重置範例資料'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('關閉'),
        ),
      ],
    );
  }
}

/// Shared conflict resolution dialog when another colleague has saved a newer cloud version.
Future<String?> showCloudConflictDialog(
  BuildContext context,
  AppState state,
  CloudSyncResult res,
) {
  return showDialog<String>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706)),
            SizedBox(width: 8),
            Text('偵測到同事已更新雲端資料'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                res.message,
                style: const TextStyle(fontSize: 13.5, height: 1.5),
              ),
              if (res.serverUpdatedAt != null && res.serverUpdatedAt!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '雲端最後更新時間：${res.serverUpdatedAt}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: const Text(
                  '建議先點「載入雲端最新版」查看同事剛剛改動了什麼，避免直接覆蓋掉對方的更新。',
                  style: TextStyle(fontSize: 12, color: Color(0xFF9A3412)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop('force'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
            ),
            child: const Text('仍要強制覆蓋'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop('pull'),
            icon: const Icon(Icons.cloud_download_outlined, size: 17),
            label: const Text('載入雲端最新版（推薦）'),
          ),
        ],
      );
    },
  );
}
