# Hyperliquid 六大户 iPhone 原生桌面小组件

这是一个独立的 iOS WidgetKit 工程，读取 Hyperliquid 官方公开只读接口，展示六个指定公开钱包的当前永续合约持仓。

## 当前功能
- 读取六个钱包的 clearinghouseState
- 展示币种、多空、持仓价值、浮动盈亏、开仓价、估算标记价、强平价/距离
- 中号组件展示风险排序前三个，大号组件展示六个
- 组件请求时间线设置为 15 分钟后重新请求；iOS 仍会自行节流，不保证固定刷新频率

## 当前限制
- 初始源码，尚未完成真实 iPhone 签名、安装和 Widget 真机验证。
- 当前未实现历史盈亏曲线及仓位变化事件历史；这些需要额外采集与持久化。
- 标记价为 positionValue / abs(size) 的估算值，不应视为交易所独立 mark price。
- 强平距离仅供观察，不能作为清算保证线。
- 免费 Apple Account 的个人签名通常约 7 天过期，需要重新签名安装。
- GitHub Actions 生成的未签名 IPA 不能直接安装，后续仍需签名/侧载。

## 构建
工程使用 XcodeGen。进入 GitHub Actions，手动运行 “Build iOS Widget IPA”。

## 钱包列表
钱包地址取自用户提供的视频提取结果，部署前应再次核对：
1. HYPE头号 — 0x082e843a431aef031264dc232693dd710aedca88
2. BTC空头 — 0x218a65e21eddeece7a9df38c6bbdd89f692b7da2
3. BTC抄底 — 0x5d2822d7cf7f3aeefa3b92826645b5838b75caca
4. ETH新户 — 0xeeade075ad49c18774e0aee2443633389226ec4d
5. BTC反手 — 0xf17ee7727b73d356efcca6156f96e0be27de1332
6. 麻吉 — 0x020ca66c30bec2c4fe3861a94e4db4a948a35872

不需要钱包私钥、助记词或交易授权。

构建触发检查：已确认仓库授权与源文件上传。
