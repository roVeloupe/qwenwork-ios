import SwiftUI

struct DiscoveryView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        // 验签状态
                        VStack(spacing: 12) {
                            HStack {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.title2)
                                    .foregroundStyle(session.discovery?.verified == true ? .green : .orange)
                                Text("Ed25519 验签")
                                    .foregroundStyle(.white)
                                Spacer()
                                Text(session.discovery == nil ? "—" : (session.discovery!.verified ? "通过" : "失败"))
                                    .font(.headline)
                                    .foregroundStyle(session.discovery?.verified == true ? .green : .red)
                            }
                            Divider().overlay(.white.opacity(0.15))
                            HStack {
                                Text("接入点").foregroundStyle(.white.opacity(0.7))
                                Spacer()
                                Text("\(session.discovery?.accessPoints.count ?? 0)")
                                    .foregroundStyle(.white)
                            }
                        }
                        .glassCard()

                        // 网关列表
                        if let d = session.discovery {
                            ForEach(d.accessPoints, id: \.uri) { ap in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(ap.uri)
                                        .font(.system(.body, design: .monospaced))
                                        .foregroundStyle(.white)
                                    HStack(spacing: 10) {
                                        Text("SNI \(ap.sni)").glassChip()
                                        Text("权重 \(ap.weight)").glassChip()
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.8))
                                    Text("过期 " + Date(timeIntervalSince1970: Double(ap.expires)).formatted())
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.5))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard(cornerRadius: 20)
                            }
                        } else if let e = session.discoveryError {
                            Text("发现失败：\(e)")
                                .font(.footnote).foregroundStyle(.red)
                                .glassCard()
                        } else {
                            ProgressView().tint(.white).padding()
                        }

                        Button {
                            Task { await session.refreshDiscovery() }
                        } label: {
                            Label("重新发现", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(GlassPrimaryStyle())
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("云端网关")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
