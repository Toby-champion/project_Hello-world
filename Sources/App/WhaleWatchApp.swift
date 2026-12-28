import SwiftUI

@main
struct WhaleWatchApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hyperliquid 六大户监控").font(.title2.bold())
                Text("读取公开持仓数据，不需要私钥或交易授权。")
                Text("请长按 iPhone 主屏幕，添加“大户监控”小组件。")
                Text("iOS 会按系统策略刷新，非秒级实时。")
            }.padding()
        }
    }
}
