# baristore-loopback 详细教程（飞牛 NAS fpk 版）

不用 LocalDevVPN，用 NAS + Tailscale + Loon 给 BariStore / SideStore 做续签回环。
本文以飞牛 fnOS 的 fpk 应用为例（1.2.0+），OpenWrt ipk 版原理相同（见 README）。

## 先看清能做什么、不能做什么

| 场景 | 能否刷新 | 走哪条路 |
| --- | --- | --- |
| 在家，连家里 Wi-Fi，开 Loon | ✅ | Loon Tailscale 节点 → NAS DNAT 回节点自身 + SNAT |
| 出门，连任意 Wi-Fi，开 Loon | ✅ | 同上（1.2.0 起，不再依赖家里局域网 IP） |
| 出门，关 Loon、开官方 Tailscale | ✅ | 官方节点 → NAS 纯反射 |
| 纯蜂窝（5G/4G） | ❌ | iOS 配对服务拒绝蜂窝下的新连接，任何回环都救不了 |

原理一句话：BariStore 先往 `10.7.0.1`（LocalDevVPN 的地址）发 UDP 回声探测，再连 iOS 配对服务。
NAS 在 Tailscale 里广播 `10.7.0.1/32` 路由把流量接过来：UDP 回声反射回去；
Loon 节点的 TCP 做 DNAT 回节点自身、SNAT 成 NAS 的 Tailscale IP，配合 Loon 节点的
`peer-passthrough-ports` 透传，连接以真实对端地址交给系统协议栈，配对服务认；
官方 Tailscale 节点的 TCP 纯反射（来源看起来就是 `10.7.0.1`，配对服务也认）。

> 1.2.0 之前 Loon 路径是 DNAT 到手机局域网 IP，只在家成立、还要给手机固定 IP。
> 升级后向导不再填局域网 IP；旧配置仍兼容，但建议按新向导重填一次。

## 准备清单

- 飞牛 NAS 一台，24 小时开机
- NAS 上装好官方 Tailscale 应用，已登录加入你的 tailnet
- iPhone 装好 Loon **3.5.5+**（带 `peer-passthrough-ports` 的版本）和官方 Tailscale App
- 能登录 Tailscale 管理后台（批准路由要用）

## 第一步：让 NAS 广播 10.7.0.1/32 路由

这是最容易漏的一步，漏了后面全白搭，计数器全是 0。

1. 在 NAS 上让 Tailscale 广播路由。fnOS 的 Tailscale 应用设置里有子网路由选项，
   或者用命令行（飞牛上 tailscale 命令的实际路径）：
   ```sh
   /vol1/@appcenter/tailscale/bin/tailscale --socket=/vol1/@appdata/tailscale/tailscaled.sock \
     set --advertise-routes=192.168.1.0/24,10.7.0.1/32
   ```
   `192.168.1.0/24` 换成你家局域网网段；如果 NAS 已经在广播局域网网段，
   把 `10.7.0.1/32` 追加进去，不要把原来的覆盖掉。
2. 打开 Tailscale 管理后台 → Machines → 找到 NAS → Edit route settings，
   把 `10.7.0.1/32`（和局域网网段）勾上批准。**只广播不批准等于没广播。**
3. 验证：NAS 上 `tailscale status` 能看到手机的 Loon 节点和官方节点在线。

## 第二步：查清两个 IP（填错是失败第一大原因）

向导里要填的 IP 有两类，务必分清：

| 字段 | 是什么 | 在哪看 |
| --- | --- | --- |
| 官方 Tailscale 节点 IP | 官方 Tailscale App 里这台手机的 100.x 地址 | NAS 上 `tailscale status`，手机官方节点那行 |
| iPhone 的 Loon Tailscale 节点 IP | **Loon 里 Tailscale 节点**在 tailnet 的 100.x 地址 | NAS 上 `tailscale status`，手机 Loon 节点那行 |

⚠️ 「Loon Tailscale 节点 IP」**不是代理节点 IP**，不是机场节点地址，
是 Loon 内置 Tailscale 作为一台 tailnet 设备分到的 100.x 地址。
填错的表现：规则在、计数器全 0、刷新卡配对服务。

另外注意：Loon 节点删了重授权、或大版本更新后，这个 100.x 可能变。
刷新突然卡配对，先回 NAS 上 `tailscale status` 对一遍这个 IP。

## 第三步：安装 fpk 应用

1. 从 GitHub Release 下载 `baristore-loopback_1.2.0.fpk`（或更新版本）。
2. 飞牛应用中心 → 手动安装（先在应用中心设置里开启手动安装），选这个 fpk。
   出现「未经验证应用」提示是正常的：这是 root 应用，飞牛不允许上架应用中心，只能手动装。
3. 安装向导按第二步查到的 IP 填：
   - 官方 Tailscale 节点 IP：填官方节点 100.x（官方 App 路径用，可留空）
   - iPhone 的 Loon Tailscale 节点 IP：填 Loon 节点 100.x
   - iPad 同理，没有就留空
   - 回环 IP 保持 `10.7.0.1`
4. 装完应用自动启动，应用中心里能看到状态 running，之后在应用设置里随时改这些 IP。

## 第四步：配置 Loon（手机端）

先确认 Tailscale 节点参数（插件替代不了，缺一不可）：

```
Tailscale = tailscale,allow-inbound=true,accept-routes=true,peer-passthrough-ports="49152-65535",hostname="你的节点名"
```

- `allow-inbound=true`：允许入站连接
- `accept-routes=true`：接受子网路由（10.7.0.1/32）
- `peer-passthrough-ports="49152-65535"`：配对服务的高位端口透传给系统协议栈（Loon 3.5.5+）

改完逐项复查三参数都在（在 UI 里编辑节点可能把 accept-routes 带掉），再重启 Loon 的 VPN 使入站设置生效。

然后装插件（`ipv6-vif = off`、include-tun、tailscale.com 直连和回环规则都打包好了）：

插件地址：`https://raw.githubusercontent.com/huchunju1/baristore-loopback/main/loon/baristore-loopback.lpx`

Loon → 配置 → 插件 → 添加插件，粘贴上面的地址；**安装时策略选你的 Tailscale 节点**
（插件规则写的是 `PROXY`，由你选策略，选错成代理节点组就不会通）。装完重启 Loon 的 VPN。
插件不会自动更新：从旧版升上来的，手动更新一次插件，确保有 tailscale.com 直连规则。

⚠️ 注意 Loon 的规则优先级是**本地规则 > 插件规则 > 订阅规则**：本地若残留
`IP-CIDR,10.7.0.1/32,DIRECT`（早期模拟 LocalDevVPN 本地隧道的写法）或
`IP-CIDR,10.0.0.0/8,DIRECT` 这类覆盖 10.7.0.1 的直连规则，会先于插件命中导致刷新失败，
删掉这类残留规则即可。

Loon 版本低于 3.5.3 (1007) 的，手动配两样，效果相同：

1. **include-tun**：配置 `[General]` 里加 `include-tun = 10.7.0.1/32`。
2. **分流规则**：加一条 `IP-CIDR,10.7.0.1/32,Tailscale`（策略选你的 Tailscale 节点），
   放在局域网直连（LAN / DIRECT）规则**前面**。

## 第五步：验证

1. 开 Loon，打开 BariStore 刷新（在家、出门任意 Wi-Fi 都行）。
2. 成功了就是通了。想确认流量真走了 NAS，在 NAS 上看计数器：
   ```sh
   sudo nft list table ip sidestore
   sudo nft list table ip sidestore_nat
   ```
   UDP 规则计数器涨 = 探测到了 NAS；
   DNAT 规则计数器涨 = TCP 已转发回手机。两个都涨且刷新成功，完工。

## 官方 Tailscale 路径（备用）

1. 关 Loon，开官方 Tailscale App，等它连上。
2. BariStore 刷新。走的是纯反射，计数器看 `sidestore` 表里官方节点那条 TCP 规则。
3. 如果卡住，先在官方 App 里 ping `10.7.0.1`：
   ping 不通但能 ping 通 NAS = 手机没接受 `10.7.0.1/32` 子网路由，
   回 NAS 重新广播一次路由（第一步的命令再跑一遍）通常就恢复。

## 排查表（按计数器定位）

先在 NAS 上看两张表的计数器，再对照：

| 现象 | 计数器 | 原因和修法 |
| --- | --- | --- |
| 刷新卡配对/提示 LocalDevVPN 未连 | UDP 0 | 流量没到 NAS：路由没广播或没批准（第一步）、插件没装/策略没选 Tailscale 节点、节点没开 accept-routes |
| 同上 | UDP 涨、DNAT 0 | TCP 源 IP 不在名单：向导里 Loon Tailscale 节点 IP 填错了（填成代理节点/官方节点/别的设备），或节点 IP 变了没同步 |
| 同上 | DNAT 涨、SNAT 涨 | 转发出去了但手机没接：节点没开 allow-inbound 或没加 peer-passthrough-ports，或改完没重启 Loon VPN |
| 官方路径卡 | 反射规则 0 | 官方节点 IP 没填/填错，或手机没接受子网路由（ping 10.7.0.1 诊断，见上） |
| 以前好好的突然不行 | 任意 | 先查 Loon 节点 IP 变没变（更新/重授权后最常见） |

## 常见问题

**为什么 Loon 路径必须 DNAT+SNAT，不能纯反射？**
纯反射的来源是 `10.7.0.1`，不是 tailnet 对端，Loon 的透传不接、用户态转发又拨回环，
配对服务拒绝。DNAT 回节点自身 + SNAT 成 NAS 的 Tailscale IP 后，连接以真实对端地址
经透传端口交给系统协议栈，配对服务才认。这也是出门任意 Wi-Fi 能刷的原因。

**蜂窝能行吗？**
不行，实测过：iOS 配对服务在纯蜂窝下拒绝新连接。
蜂窝续签只能靠 LocalDevVPN 本体或改版 LiveContainer+SideStore 那类方案。

**多台设备怎么办？**
向导里 iPhone、iPad 各填自己的 Loon Tailscale 节点 IP；
同一台设备有多个节点 IP（重授权留下的旧节点）可以空格分隔填多个，每台设备各自透传。

**NAS 挂了怎么办？**
可以让旁路由也广播 `10.7.0.1/32` 并装 ipk 版，Tailscale 会自动 HA 切换，
NAS 恢复后切回。两边名单要保持一致。

**升级 fpk 会丢配置吗？**
不会，配置存在应用自己的配置目录，升级保留；卸载会自动删 nft 规则表。
从 1.1.x 升到 1.2.0：命令行 install-fpk 不做原地升级、uninstall 也被 fnOS 拦，必须在 Web 界面应用中心卸载旧版后手动安装 1.2.0，向导按新版重填（不再填局域网 IP）；同一设备多个节点 IP 用空格或逗号分隔。
