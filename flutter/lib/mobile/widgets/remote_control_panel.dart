import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/common/widgets/toolbar.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/mobile/pages/file_manager_page.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';

class RemoteControlPanel extends StatefulWidget {
  final String id;
  final FFI ffi;
  final bool visible;
  final bool showVirtualMouse;
  final VoidCallback onToggleVirtualMouse;
  final VoidCallback onClose;
  final VoidCallback onToggleVisible;
  final VoidCallback onOpenKeyboard;
  final VoidCallback onOpenDisplayOptions;
  final VoidCallback onDisconnect;

  const RemoteControlPanel({
    super.key,
    required this.id,
    required this.ffi,
    required this.visible,
    required this.showVirtualMouse,
    required this.onToggleVirtualMouse,
    required this.onClose,
    required this.onToggleVisible,
    required this.onOpenKeyboard,
    required this.onOpenDisplayOptions,
    required this.onDisconnect,
  });

  @override
  State<RemoteControlPanel> createState() => _RemoteControlPanelState();
}

class _RemoteControlPanelState extends State<RemoteControlPanel> {
  bool _gameMode = false;

  SessionID get _sessionId => widget.ffi.sessionId;

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _sendClipboard() async {
    widget.ffi.invokeMethod('try_sync_clipboard');
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text != null && text.isNotEmpty) {
      await bind.sessionInputString(sessionId: _sessionId, value: text);
      showToast(translate('Successful'));
    }
  }

  void _openFileTransfer() {
    final connToken = bind.sessionGetConnToken(sessionId: _sessionId);
    final loginMethod = bind.sessionGetCommonSync(
          sessionId: _sessionId,
          key: 'login_method',
          param: '',
        ) ??
        '';
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FileManagerPage(
          id: widget.id,
          loginMethod: loginMethod,
          connToken: connToken,
          customFfi: FFI(null),
          popOnClose: true,
        ),
      ),
    );
  }

  Future<void> _togglePrivacyMode() async {
    final pi = widget.ffi.ffiModel.pi;
    final perms = widget.ffi.ffiModel.permissions;
    final privacyModeState = PrivacyModeState.find(widget.id);
    if (widget.ffi.ffiModel.viewOnly ||
        (perms['privacy_mode'] == false && privacyModeState.isEmpty)) {
      showToast(translate('No permission'));
      return;
    }
    final privacyModeImpls =
        pi.platformAdditions[kPlatformAdditionsSupportedPrivacyModeImpl]
            as List<dynamic>?;
    if (privacyModeImpls != null && privacyModeImpls.isNotEmpty) {
      final implKey = (privacyModeImpls[0] as List<dynamic>)[0] as String;
      if (privacyModeState.isEmpty &&
          !allowDisplaySwitchInPrivacyMode(pi, implKey) &&
          (pi.currentDisplay != 0 ||
              bind.sessionIsMultiUiSession(sessionId: _sessionId))) {
        showToast(translate('Please switch to Display 1 first'));
        return;
      }
      await bind.sessionTogglePrivacyMode(
        sessionId: _sessionId,
        implKey: implKey,
        on: privacyModeState.isEmpty,
      );
    } else {
      await bind.sessionToggleOption(
        sessionId: _sessionId,
        value: 'privacy-mode',
      );
    }
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final pi = widget.ffi.ffiModel.pi;
    final perms = widget.ffi.ffiModel.permissions;
    final touchMode = widget.ffi.ffiModel.touchMode;
    final audioDisabled = bind.sessionGetToggleOptionSync(
        sessionId: _sessionId, arg: 'disable-audio');
    final qualityMonitorOn = bind.sessionGetToggleOptionSync(
        sessionId: _sessionId, arg: 'show-quality-monitor');
    final privacyModeState = PrivacyModeState.find(widget.id);

    return Positioned(
      right: 12,
      bottom: 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (widget.visible)
            Container(
              width: 320,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.22),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: Color(0xFF22C55E),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Đã kết nối',
                          style: TextStyle(
                            color: Color(0xFF111827),
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: widget.onClose,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            color: Color(0xFF9CA3AF),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Obx(() {
                    final relativeMouse =
                        widget.ffi.inputModel.relativeMouseMode.value;
                    final privacyOn = privacyModeState.value.isNotEmpty;
                    final tiles = <_ControlTileData>[
                      _ControlTileData(
                        icon: Icons.sports_esports_outlined,
                        label: 'Chế độ chơi game',
                        active: _gameMode,
                        onTap: () {
                          setState(() => _gameMode = !_gameMode);
                          if (widget.ffi.inputModel.isRelativeMouseModeSupported) {
                            widget.ffi.inputModel.setRelativeMouseMode(_gameMode);
                          }
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.keyboard_outlined,
                        label: 'Bàn phím',
                        onTap: () {
                          widget.onClose();
                          widget.onOpenKeyboard();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.touch_app_outlined,
                        label: 'Chạm gốc',
                        active: touchMode,
                        onTap: () {
                          widget.ffi.ffiModel.toggleTouchMode();
                          _refresh();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.mouse_outlined,
                        label: widget.showVirtualMouse
                            ? 'Ẩn chuột'
                            : 'Hiện chuột',
                        active: widget.showVirtualMouse,
                        onTap: () {
                          widget.onToggleVirtualMouse();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.track_changes_outlined,
                        label: 'Chuột tương đối',
                        active: relativeMouse,
                        onTap: () {
                          widget.ffi.inputModel.toggleRelativeMouseMode();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.desktop_windows_outlined,
                        label: 'Màn hình',
                        onTap: () {
                          widget.onClose();
                          widget.onOpenDisplayOptions();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.tune,
                        label: 'Cài đặt hình ảnh',
                        onTap: () {
                          widget.onClose();
                          widget.onOpenDisplayOptions();
                        },
                      ),
                      _ControlTileData(
                        icon: audioDisabled
                            ? Icons.volume_off_outlined
                            : Icons.volume_up_outlined,
                        label: 'Âm thanh',
                        active: !audioDisabled,
                        onTap: () async {
                          if (perms['audio'] == false) return;
                          await bind.sessionToggleOption(
                            sessionId: _sessionId,
                            value: 'disable-audio',
                          );
                          _refresh();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.create_new_folder_outlined,
                        label: 'Gửi tệp',
                        onTap: () {
                          widget.onClose();
                          _openFileTransfer();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.bar_chart,
                        label: 'Trạng thái mạng',
                        active: qualityMonitorOn,
                        onTap: () async {
                          await bind.sessionToggleOption(
                            sessionId: _sessionId,
                            value: 'show-quality-monitor',
                          );
                          widget.ffi.qualityMonitorModel
                              .checkShowQualityMonitor(_sessionId);
                          _refresh();
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.lock_outline,
                        label: 'Ctrl+Alt+Del',
                        onTap: () {
                          bind.sessionCtrlAltDel(sessionId: _sessionId);
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.content_paste,
                        label: 'Bảng nhớ tạm',
                        onTap: _sendClipboard,
                      ),
                      _ControlTileData(
                        icon: privacyOn
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        label: privacyOn
                            ? 'Bật màn hình riêng tư'
                            : 'Đã tắt màn hình riêng tư',
                        active: privacyOn,
                        onTap: _togglePrivacyMode,
                      ),
                      _ControlTileData(
                        icon: Icons.power_settings_new,
                        label: 'Tắt nguồn',
                        onTap: () {
                          if (pi.platform == kPeerPlatformAndroid) {
                            widget.ffi.inputModel.onMobilePower();
                          } else if (perms['restart'] != false) {
                            widget.onClose();
                            showRestartRemoteDevice(
                              pi,
                              widget.id,
                              _sessionId,
                              widget.ffi.dialogManager,
                            );
                          }
                        },
                      ),
                      _ControlTileData(
                        icon: Icons.restart_alt,
                        label: 'Khởi động lại',
                        onTap: () {
                          if (perms['restart'] != false) {
                            widget.onClose();
                            showRestartRemoteDevice(
                              pi,
                              widget.id,
                              _sessionId,
                              widget.ffi.dialogManager,
                            );
                          }
                        },
                      ),
                    ];

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: tiles.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.32,
                      ),
                      itemBuilder: (_, index) => _ControlTile(data: tiles[index]),
                    );
                  }),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF3B30),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: widget.onDisconnect,
                      child: const Text(
                        'Ngắt kết nối',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          GestureDetector(
            onTap: widget.onToggleVisible,
            child: Container(
              width: 54,
              height: 30,
              decoration: BoxDecoration(
                color: const Color(0xFF1F2937).withOpacity(0.9),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white24, width: 1),
              ),
              child: Icon(
                widget.visible
                    ? Icons.keyboard_arrow_down
                    : Icons.keyboard_arrow_up,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlTileData {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ControlTileData({
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });
}

class _ControlTile extends StatelessWidget {
  final _ControlTileData data;

  const _ControlTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final bgColor =
        data.active ? const Color(0xFFDBEAFE) : const Color(0xFFF3F4F6);
    final fgColor =
        data.active ? const Color(0xFF1D4ED8) : const Color(0xFF111827);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: data.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(data.icon, size: 20, color: fgColor),
              const SizedBox(height: 4),
              Text(
                data.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 11,
                  height: 1.15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
