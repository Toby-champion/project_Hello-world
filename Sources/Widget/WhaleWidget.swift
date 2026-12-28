import WidgetKit
import SwiftUI

private struct Wallet: Decodable, Identifiable {
    var id: String { address }
    let name: String
    let address: String
}
private struct StateResponse: Decodable {
    struct Asset: Decodable { let position: Position }
    struct Position: Decodable {
        let coin: String
        let szi: String
        let entryPx: String?
        let positionValue: String?
        let unrealizedPnl: String?
        let liquidationPx: String?
    }
    let assetPositions: [Asset]
}
private struct Row: Identifiable {
    let id: String
    let name: String
    let coin: String
    let side: String
    let value: Double
    let pnl: Double
    let entry: Double
    let liq: Double?
    let distance: Double?
    let status: String
}
private struct Snapshot: TimelineEntry {
    let date: Date
    let rows: [Row]
}
private enum DataSource {
    static let wallets = [
        Wallet(name:"HYPE头号",address:"0x082e843a431aef031264dc232693dd710aedca88"),
        Wallet(name:"BTC空头",address:"0x218a65e21eddeece7a9df38c6bbdd89f692b7da2"),
        Wallet(name:"BTC抄底",address:"0x5d2822d7cf7f3aeefa3b92826645b5838b75caca"),
        Wallet(name:"ETH新户",address:"0xeeade075ad49c18774e0aee2443633389226ec4d"),
        Wallet(name:"BTC反手",address:"0xf17ee7727b73d356efcca6156f96e0be27de1332"),
        Wallet(name:"麻吉",address:"0x020ca66c30bec2c4fe3861a94e4db4a948a35872")
    ]
    static func fetch(_ w: Wallet) async -> Row {
        do {
            var req = URLRequest(url: URL(string:"https://api.hyperliquid.xyz/info")!)
            req.httpMethod = "POST"
            req.setValue("application/json",forHTTPHeaderField:"Content-Type")
            req.timeoutInterval = 15
            req.httpBody = try JSONSerialization.data(withJSONObject:["type":"clearinghouseState","user":w.address])
            let (data,_) = try await URLSession.shared.data(for:req)
            let state = try JSONDecoder().decode(StateResponse.self,from:data)
            guard let p = state.assetPositions.map(\.position).first(where:{abs(Double($0.szi) ?? 0) > 0}) else {
                return Row(id:w.address,name:w.name,coin:"—",side:"—",value:0,pnl:0,entry:0,liq:nil,distance:nil,status:"暂无持仓")
            }
            let size = Double(p.szi) ?? 0
            let liq = Double(p.liquidationPx ?? "")
            let value = Double(p.positionValue ?? "") ?? 0
            let markEstimate = abs(size) > 0 ? value / abs(size) : 0
            let distance: Double? = liq.flatMap { markEstimate > 0 ? (size > 0 ? (markEstimate-$0)/markEstimate*100 : ($0-markEstimate)/markEstimate*100) : nil }
            return Row(id:w.address,name:w.name,coin:p.coin,side:size > 0 ? "多":"空",value:value,pnl:Double(p.unrealizedPnl ?? "") ?? 0,entry:Double(p.entryPx ?? "") ?? 0,liq:liq,distance:distance.map{max(0,$0)},status:"正常")
        } catch {
            return Row(id:w.address,name:w.name,coin:"—",side:"—",value:0,pnl:0,entry:0,liq:nil,distance:nil,status:"读取失败")
        }
    }
    static func all() async -> [Row] {
        await withTaskGroup(of:Row.self) { group in
            for w in wallets { group.addTask { await fetch(w) } }
            var result:[Row] = []
            for await r in group { result.append(r) }
            return result.sorted { ($0.distance ?? 9999) < ($1.distance ?? 9999) }
        }
    }
}
private struct Provider: TimelineProvider {
    func placeholder(in context:Context)->Snapshot { Snapshot(date:.now,rows:[]) }
    func getSnapshot(in context:Context,completion:@escaping(Snapshot)->Void) {
        Task { completion(Snapshot(date:.now,rows:await DataSource.all())) }
    }
    func getTimeline(in context:Context,completion:@escaping(Timeline<Snapshot>)->Void) {
        Task {
            let rows = await DataSource.all()
            completion(Timeline(entries:[Snapshot(date:.now,rows:rows)],policy:.after(.now.addingTimeInterval(15*60))))
        }
    }
}
private struct WhaleView: View {
    @Environment(\.widgetFamily) var family
    let entry: Snapshot
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack { Text("六大户监控").font(.headline); Spacer(); Text("风险排序").font(.caption2).foregroundStyle(.secondary) }
            ForEach(entry.rows.prefix(family == .systemLarge ? 6:3)) { r in
                HStack {
                    VStack(alignment:.leading,spacing:2) {
                        Text(r.name + (r.status == "正常" ? " · \(r.side) \(r.coin)" : ""))
                            .font(.system(size:12,weight:.semibold))
                        Text(r.status == "正常" ? "仓位 $\(r.value.formatted(.number.precision(.fractionLength(0...0)))) · 开仓 \(r.entry.formatted(.number.precision(.fractionLength(0...2))))" : r.status)
                            .font(.system(size:9)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment:.trailing,spacing:2) {
                        if r.status == "正常" {
                            Text("\(r.pnl >= 0 ? "+" : "")$\(r.pnl.formatted(.number.precision(.fractionLength(0...1))))")
                                .font(.system(size:11,weight:.bold)).foregroundStyle(r.pnl >= 0 ? .green:.red)
                            Text(r.distance.map{"强平距 \($0.formatted(.number.precision(.fractionLength(1))))%"} ?? "强平距 —")
                                .font(.system(size:9)).foregroundStyle(.secondary)
                        }
                    }
                }
                if r.id != entry.rows.prefix(family == .systemLarge ? 6:3).last?.id { Divider() }
            }
            Spacer(minLength:0)
            Text("标记价为估算值 · 非实时").font(.system(size:8)).foregroundStyle(.secondary)
        }.padding(12).containerBackground(.background,for:.widget)
    }
}
@main struct WhaleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"WhaleWidget",provider:Provider()) { WhaleView(entry:$0) }
            .configurationDisplayName("Hyperliquid 六大户")
            .description("公开钱包持仓与风险距离监控")
            .supportedFamilies([.systemMedium,.systemLarge])
    }
}
