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
private struct Fill: Decodable {
    let coin: String
    let px: String
    let sz: String
    let side: String
    let time: Int64
    let dir: String?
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
    let latestFill: String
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
    static func post(_ body: [String: Any]) async throws -> Data {
        var req = URLRequest(url: URL(string:"https://api.hyperliquid.xyz/info")!)
        req.httpMethod = "POST"
        req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        req.timeoutInterval = 18
        req.httpBody = try JSONSerialization.data(withJSONObject:body)
        let (data, response) = try await URLSession.shared.data(for:req)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return data
    }
    static func fetch(_ w: Wallet) async -> [Row] {
        do {
            async let stateData = post(["type":"clearinghouseState","user":w.address])
            async let fillData = post(["type":"userFills","user":w.address])
            let (sd, fd) = try await (stateData, fillData)
            let state = try JSONDecoder().decode(StateResponse.self,from:sd)
            let fills = (try? JSONDecoder().decode([Fill].self,from:fd)) ?? []
            return state.assetPositions.map(\.position).compactMap { p in
                let size = Double(p.szi) ?? 0
                guard abs(size) > 0 else { return nil }
                let liq = Double(p.liquidationPx ?? "")
                let value = Double(p.positionValue ?? "") ?? 0
                let markEstimate = abs(size) > 0 ? value / abs(size) : 0
                let distance: Double? = liq.flatMap {
                    markEstimate > 0 ? (size > 0 ? (markEstimate-$0)/markEstimate*100 : ($0-markEstimate)/markEstimate*100) : nil
                }
                let latest = fills.filter { $0.coin == p.coin }.max { $0.time < $1.time }
                let fillText: String
                if let f = latest {
                    let date = Date(timeIntervalSince1970:Double(f.time)/1000)
                    let formatter = DateFormatter()
                    formatter.dateFormat = "MM-dd HH:mm"
                    let action = f.dir ?? (f.side == "B" ? "买入成交" : "卖出成交")
                    fillText = "最近：\(action) · \(f.sz) @ \(f.px) · \(formatter.string(from:date))"
                } else {
                    fillText = "最近成交：暂无记录"
                }
                return Row(
                    id:w.address + p.coin, name:w.name, coin:p.coin,
                    side:size > 0 ? "多":"空", value:value,
                    pnl:Double(p.unrealizedPnl ?? "") ?? 0,
                    entry:Double(p.entryPx ?? "") ?? 0, liq:liq,
                    distance:distance.map{max(0,$0)}, latestFill:fillText, status:"正常"
                )
            }
        } catch {
            return [Row(id:w.address,name:w.name,coin:"—",side:"—",value:0,pnl:0,entry:0,liq:nil,distance:nil,latestFill:"成交记录暂不可用",status:"读取失败")]
        }
    }
    static func all() async -> [Row] {
        await withTaskGroup(of:[Row].self) { group in
            for w in wallets { group.addTask { await fetch(w) } }
            var result:[Row] = []
            for await rows in group { result.append(contentsOf:rows) }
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
            HStack { Text("六大户监控").font(.headline); Spacer(); Text("按强平距离").font(.caption2).foregroundStyle(.secondary) }
            ForEach(entry.rows.prefix(family == .systemLarge ? 6:3)) { r in
                VStack(alignment:.leading,spacing:3) {
                    HStack {
                        Text(r.name + (r.status == "正常" ? " · \(r.side) \(r.coin)" : "")).font(.system(size:12,weight:.semibold))
                        Spacer()
                        if r.status == "正常" {
                            Text("\(r.pnl >= 0 ? "+" : "")$\(r.pnl.formatted(.number.precision(.fractionLength(0...1))))")
                                .font(.system(size:11,weight:.bold)).foregroundStyle(r.pnl >= 0 ? .green:.red)
                        }
                    }
                    if r.status == "正常" {
                        Text("仓位 $\(r.value.formatted(.number.precision(.fractionLength(0...0)))) · 均价 \(r.entry.formatted(.number.precision(.fractionLength(0...2)))) · 强平距 \(r.distance.map{$0.formatted(.number.precision(.fractionLength(1))) + "%"} ?? "—")")
                            .font(.system(size:9)).foregroundStyle(.secondary)
                        Text(r.latestFill).font(.system(size:8)).foregroundStyle(.secondary).lineLimit(1)
                    } else {
                        Text(r.status).font(.system(size:9)).foregroundStyle(.secondary)
                    }
                }
                if r.id != entry.rows.prefix(family == .systemLarge ? 6:3).last?.id { Divider() }
            }
            Spacer(minLength:0)
            Text("均价为当前持仓均价；成交为最近一笔公开记录").font(.system(size:8)).foregroundStyle(.secondary)
        }.padding(12).containerBackground(.background,for:.widget)
    }
}
@main struct WhaleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"WhaleWidget",provider:Provider()) { WhaleView(entry:$0) }
            .configurationDisplayName("Hyperliquid 六大户")
            .description("当前持仓均价、最近成交与强平风险")
            .supportedFamilies([.systemMedium,.systemLarge])
    }
}
