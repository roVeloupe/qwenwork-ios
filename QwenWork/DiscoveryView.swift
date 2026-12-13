import SwiftUI

/// 展示真实 discovery 结果：验签状态 + 当日网关 + 过期时间。
/// 这页直接证明客户端连的是阿里官方云端，而非模拟数据。
struct DiscoveryView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let d = session.discovery {
                        HStack {
                            Text("Ed25519 验签")
                            Spacer()
                            Label(d.verified ? "通过" : "失败",
                                  systemImage: d.verified ? "checkmark.seal.fill" : "xmark.seal.fill")
                                .foregroundColor(d.verified ? .green : .red)
                        }
                        HStack {
                            Text("接入点数量"); Spacer(); Text("\(d.accessPoints.count)").foregroundColor(.secondary)
                        }
                    } else if let e = session.discoveryError {
                        Text("发现失败：\(e)").foregroundColor(.red)
                    } else {
                        ProgressView()
                    }
                } header: {
                    Text("云端发现 · qwenwork.cn/discovery/v1/lookup")
                }

                Section {
                    if let d = session.discovery {
                        ForEach(d.accessPoints, id: \.uri) { ap in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ap.uri).font(.system(.body, design: .monospaced))
                                HStack {
                                    Text("SNI \(ap.sni)")
                                    Text("权重 \(ap.weight)")
                                }.font(.caption).foregroundColor(.secondary)
                                Text("过期 \(Date(timeIntervalSince1970: Double(ap.expires)).formatted())")
                                    .font(.caption2).foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: { Text("当日真实网关（动态轮换）") }

                Section {
                    Button("重新发现") { Task { await session.refreshDiscovery() } }
                }
            }
            .navigationTitle("网关")
        }
    }
}
