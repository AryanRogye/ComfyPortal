//
//  ComfyPortalUpdateView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI
import Sparkle

struct ComfyPortalUpdateView: View {

    @Bindable var updateController: UpdateController

    var body: some View {
        ZStack {
            VStack {
                Spacer()
                HStack{
                    Spacer()

                    UpdateBar(updaterVM: updateController.updaterVM)
                }
                .padding()
            }
        }
    }
}

private struct UpdateBar: View {
    @Bindable var updaterVM: UpdaterViewModel
    @State private var showUpdatePopover = false

#if DEBUG
    let useDebugPhase = false
#endif

    var phase: UpdaterViewModel.Phase {
#if DEBUG
//        useDebugPhase ? .updateFound(appcast: SUAppcastItem.empty()) : updaterVM.phase
        useDebugPhase ? .permissionRequest : updaterVM.phase
//        useDebugPhase ? .downloading(progress: UInt64(50), total: 100) : updaterVM.phase
//        useDebugPhase ? .extracting(progress: 50) : updaterVM.phase
//        useDebugPhase ? .installing : updaterVM.phase
//        useDebugPhase ? .noUpdate(message: "No Update") : updaterVM.phase
//        useDebugPhase ? .error(message: "Error") : updaterVM.phase
#else
        return updaterVM.phase
#endif
    }

    var body: some View {
        switch phase {

        case .idle:
            EmptyView()

        case .permissionRequest:
            BannerRow(width: 300) {
                PermissionRow(updaterVM: updaterVM)
            }

        case .checkingUserInitiated:
            /// Will See in Settings
            EmptyView()

        case .updateFound(let appcast):
            Button {
                showUpdatePopover.toggle()
            } label: {
                BannerRow {
                    Text("New Update Found")
                    Spacer()
                    Text(appcast.displayVersionString)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showUpdatePopover, arrowEdge: .bottom) {
                UpdateDetailPopover(
                    updaterVM: updaterVM,
                    appcast: appcast,
                    onClose: { showUpdatePopover = false }
                )
            }

        case .downloading(let progress, let total):
            BannerRow {
//                UpdateRing(progress: Double(progress) / Double(total ?? max(progress, 1)))
                UpdateRing(
                    progress: total.flatMap { $0 > 0 ? Double(progress) / Double($0) : nil }
                )
            }

        case .extracting(let progress):
            BannerRow {
                if let progress {
                    UpdateRing(progress: progress)
                } else {
                    UpdateRing(progress: nil)
                }
            }

        case .installing:
            BannerRow {
                HStack {
                    ProgressView()
                        .controlSize(.mini)
                    Text("Installing…")
                    Spacer()
                }
            }

        case .noUpdate(let msg):
            BannerRow {
                HStack {
                    Text(msg)
                        .font(.headline)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Spacer()
                    Button("OK") { updaterVM.resetUpdateUI() }
                        .controlSize(.small)
                }
            }

        case .error(let msg):
            BannerRow {
                HStack {
                    Text("Update Error: \(msg)")
                        .font(.headline)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Spacer()
                    Button("OK") { updaterVM.resetUpdateUI() }
                        .controlSize(.small)
                }
            }
        }
    }
}

struct UpdateRing: View {
    let progress: Double?   // nil = indeterminate

    @State private var spin = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.2), lineWidth: 4)

            if let p = progress {
                Circle()
                    .trim(from: 0, to: max(0, min(1, p)))
                    .stroke(.white, style: .init(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.15), value: p)
            } else {
                Circle()
                    .trim(from: 0.15, to: 0.55)
                    .stroke(.white, style: .init(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(spin ? 360 : 0))
                    .onAppear { spin = true }
                    .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: spin)
            }
        }
        .frame(width: 15, height: 15)
    }
}
private struct BannerRow<Content: View>: View {

    var width: CGFloat = 220
    @ViewBuilder var content: Content

    var body: some View {
        HStack {
            content
        }
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundStyle(.white)
        .frame(width: width, height: 30)
        .padding(.horizontal, 8)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: 12,
                bottomLeadingRadius: 12,
                bottomTrailingRadius: 12,
                topTrailingRadius: 12
            )
            .fill(Color.accentColor)
        }
    }
}

private struct PermissionRow: View {
    @Bindable var updaterVM: UpdaterViewModel
    @State private var checkForUpdatesAutomatically = false

    var body: some View {
        HStack {
            Text("Check For Updates Automatically?")
                .minimumScaleFactor(0.5)
                .lineLimit(1)

            Toggle("", isOn: $checkForUpdatesAutomatically)
                .labelsHidden()
                .toggleStyle(.checkbox)

            Spacer()
            Button("Submit") {
                updaterVM.completePermission(automaticUpdateChecks: checkForUpdatesAutomatically)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(8)
    }
}

#Preview {
    ComfyPortalUpdateView(updateController: UpdateController())
}
