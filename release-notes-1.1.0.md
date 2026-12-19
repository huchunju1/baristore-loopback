# baristore-loopback 1.1.0

新增 NAS 原生版与飞牛 fnOS fpk 应用，回环可以从旁路由虚拟机搬到 24 小时开机的 NAS 上。

## 新增

- **fnOS fpk 应用**（`baristore-loopback_1.1.0.fpk`）：应用中心手动安装，安装/设置向导填官方 Tailscale 节点、iPhone/iPad 的 Loon 节点与局域网 IP；向导留空会自动导入已有的 `/etc/baristore-loopback.conf`。应用中心可启停，5 分钟 watchdog 自愈，配置升级不丢，卸载自动删 nft 表。root 应用不能上架飞牛应用中心，只能手动安装。
- **NAS / Debian 原生版**（`nas/`）：systemd service + 5 分钟自愈 timer，规则带计数器，可确认刷新流量实际走的路径。

## 验证（2026-12-13，fnOS NAS）

- 在家 Loon + Wi-Fi 刷新成功（DNAT 到手机局域网 IP，计数器确认走 NAS）
- 出门 Wi-Fi + 官方 Tailscale 刷新成功（纯反射）
- fpk 版替换 systemd 版后生命周期实测通过：停用 systemd 后由 fpk 独立重建 nft 表
- 旁路由 .6 保留广播作 HA 待命，NAS 挂了自动切回

## 附件

- `baristore-loopback_1.1.0.fpk`（29893 字节，SHA256 `2ffbf1e84681048fe28aa6e810d7c3f1bf5f134e449f7a0abc49aa3ba2a19afb`）

OpenWrt ipk 仍在 1.0.0 Release。
