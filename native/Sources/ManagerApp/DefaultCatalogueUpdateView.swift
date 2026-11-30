// SPDX-License-Identifier: Apache-2.0
import ManagerCore
import SwiftUI

@MainActor
struct DefaultCatalogueUpdateView: View {
    @ObservedObject var model: ExhibitionModel
    let access: UUID
    let reload: @MainActor () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var check: DefaultCatalogueUpdateCheck?
    @State private var receipt: DefaultCatalogueUpdateReceipt?
    @State private var activity: String?
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("기본 에셋 업데이트").font(.title2)
            if let receipt {
                LabeledContent("설치된 버전", value: receipt.active.bundleVersion)
                LabeledContent("다운로드한 용량", value: bytes(receipt.downloadedBytes))
            } else if let check {
                LabeledContent("현재 버전", value: check.active.bundleVersion)
                if let update = check.update {
                    CatalogueUpdatePlanDetails(plan: update)
                } else {
                    Text("설치할 업데이트가 없습니다.").foregroundStyle(.secondary)
                }
            }
            if let activity { ProgressView(activity).controlSize(.small) }
            if let failure {
                Label(failure, systemImage: "exclamationmark.circle")
                    .font(.callout)
            }
            HStack {
                Spacer()
                Button("닫기") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(activity != nil)
                if check?.update != nil && receipt == nil && failure == nil {
                    Button("설치") { Task { await install() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(activity != nil || model.busy || access != model.viewportAccessID)
                } else if failure != nil {
                    Button("다시 확인") { Task { await refresh() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(activity != nil || model.busy || access != model.viewportAccessID)
                }
            }
        }
        .padding(24)
        .frame(minWidth: 420, idealWidth: 460)
        .interactiveDismissDisabled(activity != nil)
        .task { await refresh() }
    }

    private func bytes(_ count: Int64) -> String {
        "\(count.formatted())바이트"
    }

    private func refresh() async {
        guard activity == nil else { return }
        activity = "업데이트 확인 중"
        check = nil
        receipt = nil
        failure = nil
        defer { activity = nil }
        do {
            check = try await model.withWorkspaceFurnishingAccess(access) { api in
                try await api.checkDefaultCatalogueUpdate()
            }
        } catch {
            failure = catalogueFailure(error, installation: false)
        }
    }

    private func install() async {
        guard activity == nil, let check else { return }
        activity = "기본 에셋 설치 중"
        failure = nil
        defer { activity = nil }
        do {
            receipt = try await model.withWorkspaceFurnishingAccess(access) { api in
                try await api.installDefaultCatalogueUpdate(check)
            }
            await reload()
        } catch {
            failure = catalogueFailure(error, installation: true)
        }
    }

    private func catalogueFailure(_ error: Error, installation: Bool) -> String {
        switch (error as? AuthoringFailure)?.code {
        case "DEFAULT_CATALOGUE_STALE": "카탈로그 상태가 바뀌었습니다. 업데이트를 다시 확인하세요."
        case "DEFAULT_CATALOGUE_INCOMPATIBLE": "이 버전의 Manager에서 설치할 수 없는 에셋입니다."
        case "DEFAULT_CATALOGUE_INTEGRITY", "DEFAULT_CATALOGUE_UNTRUSTED": "업데이트를 검증하지 못했습니다."
        default:
            installation ? "설치 결과를 확인하지 못했습니다. 업데이트를 다시 확인하세요."
                : "업데이트를 확인하지 못했습니다."
        }
    }
}

private struct CatalogueUpdatePlanDetails: View {
    let plan: DefaultCatalogueUpdateCheck.Plan
    var displayName: (String) -> String = { $0 }

    var body: some View {
        LabeledContent("설치할 버전", value: plan.bundleVersion)
        LabeledContent("필요한 다운로드", value: "\(plan.downloadBytes.formatted())바이트")
        if !plan.added.isEmpty || !plan.changed.isEmpty {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    changes("추가", plan.added)
                    changes("변경", plan.changed)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 220)
        }
    }

    @ViewBuilder
    private func changes(_ title: String, _ items: [DefaultCatalogueUpdateCheck.Change]) -> some View {
        if !items.isEmpty {
            Text(title).font(.headline)
            ForEach(items) { item in
                LabeledContent(displayName(item.id), value: "v\(item.version)")
            }
        }
    }
}

@MainActor
struct FloorCatalogueUpdateView: View {
    @ObservedObject var model: ExhibitionModel
    let access: UUID

    @Environment(\.dismiss) private var dismiss
    @State private var tag = ""
    @State private var check: FloorCatalogueUpdateCheck?
    @State private var state: FloorCatalogueUpdateState?
    @State private var receipt: FloorCatalogueUpdateReceipt?
    @State private var activity: String?
    @State private var notice: String?
    @State private var failure: String?
    @State private var confirmRestore = false
    @State private var unconfirmed: ExpectedOutcome?

    private struct ExpectedOutcome {
        let before: FloorCatalogueUpdateState
        let active: String
        let previous: String
        let message: String
    }

    private var unavailable: Bool {
        activity != nil || model.busy || access != model.viewportAccessID || !model.floorCatalogueUpdateAvailable
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("기본 바닥재 업데이트").font(.title2)
            HStack {
                TextField("릴리스 태그", text: $tag, prompt: Text("floor-v1.0.0"))
                    .onChange(of: tag) { _, _ in check = nil; receipt = nil; failure = nil; notice = nil }
                Button("확인") { Task { await refreshPlan() } }
                    .disabled(!FloorCatalogueUpdateCheck.acceptsTag(tag))
            }.disabled(unavailable || unconfirmed != nil)

            if let receipt {
                LabeledContent("설치된 버전", value: receipt.active.bundleVersion)
                LabeledContent("다운로드한 용량", value: "\(receipt.downloadedBytes.formatted())바이트")
            } else if let check {
                LabeledContent("현재 버전", value: check.active.bundleVersion)
                if let update = check.update {
                    CatalogueUpdatePlanDetails(plan: update) { id in
                        id == NativePrivateFloorCatalog.id ? NativePrivateFloorCatalog.name : id
                    }
                } else {
                    Text("이 태그에서 설치할 업데이트가 없습니다.").foregroundStyle(.secondary)
                }
            }
            if let activity { ProgressView(activity).controlSize(.small) }
            if let notice { Text(notice).foregroundStyle(.secondary) }
            if let failure { Label(failure, systemImage: "exclamationmark.circle").font(.callout) }

            HStack {
                if unconfirmed != nil || (state == nil && failure != nil) {
                    Button("현재 상태 다시 확인") { Task { await readState() } }.disabled(unavailable)
                } else if state?.previousManifestSha256 != nil {
                    Button("이전 버전 복원") { confirmRestore = true }.disabled(unavailable)
                }
                Spacer()
                Button("닫기") { dismiss() }.keyboardShortcut(.cancelAction).disabled(activity != nil)
                if let check, check.update != nil, unconfirmed == nil {
                    Button("설치") { Task { await install(check) } }
                        .buttonStyle(.borderedProminent).disabled(unavailable || check.tag != tag)
                }
            }
        }
        .padding(24)
        .frame(minWidth: 420, idealWidth: 460)
        .interactiveDismissDisabled(activity != nil)
        .task { await readState() }
        .confirmationDialog("이전 바닥재 카탈로그를 복원할까요?", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("복원") { Task { await restore() } }
            Button("취소", role: .cancel) {}
        }
    }

    private func refreshPlan() async {
        guard !unavailable, unconfirmed == nil, FloorCatalogueUpdateCheck.acceptsTag(tag) else { return }
        let requestedTag = tag
        activity = "업데이트 확인 중"
        check = nil; receipt = nil; failure = nil; notice = nil
        defer { activity = nil }
        do {
            let result = try await model.withFloorCatalogueUpdateAccess(access) { api in
                try await api.checkFloorCatalogueUpdate(tag: requestedTag)
            }
            if state?.activeManifestSha256 != result.active.manifestSha256 { state = nil }
            check = result
        } catch {
            failure = messageForCheck(error)
        }
    }

    private func install(_ check: FloorCatalogueUpdateCheck) async {
        guard !unavailable, unconfirmed == nil, tag == check.tag, let update = check.update else { return }
        await mutate("기본 바닥재 설치 중") {
            let installed = try await model.withFloorCatalogueUpdateAccess(access) { api in
                let before = try await api.floorCatalogueUpdateState()
                guard before.activeManifestSha256 == check.active.manifestSha256 else {
                    throw AuthoringFailure("FLOOR_RELEASE_STALE")
                }
                unconfirmed = ExpectedOutcome(before: before, active: update.manifestSha256,
                    previous: check.active.manifestSha256, message: "설치된 바닥재 카탈로그를 확인했습니다.")
                return try await api.installFloorCatalogueUpdate(check)
            }
            receipt = installed
            return installed.state
        }
    }

    private func restore() async {
        guard !unavailable, unconfirmed == nil, let state, let previous = state.previousManifestSha256 else { return }
        await mutate("이전 바닥재 카탈로그 복원 중") {
            try await model.withFloorCatalogueUpdateAccess(access) { api in
                let before = try await api.floorCatalogueUpdateState()
                guard before == state else { throw AuthoringFailure("FLOOR_RELEASE_STALE") }
                unconfirmed = ExpectedOutcome(before: before, active: previous, previous: before.activeManifestSha256,
                    message: "이전 바닥재 카탈로그를 복원했습니다.")
                return try await api.restoreFloorCatalogueUpdate(before)
            }
        }
    }

    private func mutate(_ label: String, action: () async throws -> FloorCatalogueUpdateState) async {
        activity = label
        check = nil; receipt = nil; state = nil; failure = nil; notice = nil
        defer { activity = nil }
        do {
            state = try await action()
            notice = unconfirmed?.message
            unconfirmed = nil
            await model.reloadPrivateFloorCatalogue(access: access)
        } catch {
            switch (error as? AuthoringFailure)?.code {
            case "DEFAULT_CATALOGUE_STALE", "FLOOR_RELEASE_STALE":
                unconfirmed = nil
                failure = "바닥재 카탈로그가 바뀌었습니다. 현재 상태를 다시 확인하세요."
            case "DEFAULT_CATALOGUE_INCOMPATIBLE", "DEFAULT_CATALOGUE_INTEGRITY",
                 "DEFAULT_CATALOGUE_UNTRUSTED", "FLOOR_RELEASE_UNTRUSTED", "FLOOR_RELEASE_UNAVAILABLE":
                unconfirmed = nil
                failure = messageForCheck(error)
            default:
                failure = unconfirmed == nil ? messageForCheck(error)
                    : "변경 결과를 확인하지 못했습니다. 현재 상태를 다시 확인하세요."
            }
        }
    }

    private func readState() async {
        guard !unavailable else { return }
        activity = "현재 상태 확인 중"
        failure = nil
        defer { activity = nil }
        do {
            let actual = try await model.withFloorCatalogueUpdateAccess(access) { api in
                try await api.floorCatalogueUpdateState()
            }
            if let expected = unconfirmed {
                switch actual.mutationReadback(before: expected.before, expectedActive: expected.active,
                                               expectedPrevious: expected.previous) {
                case .applied:
                    notice = expected.message
                    await model.reloadPrivateFloorCatalogue(access: access)
                case .unchanged:
                    notice = "변경 전 상태와 일치합니다. 계속하려면 업데이트를 다시 확인하세요."
                case .unresolved:
                    failure = "현재 상태에서 요청한 변경 결과를 확정하지 못했습니다."
                    return
                }
                unconfirmed = nil
            }
            if check?.active.manifestSha256 != actual.activeManifestSha256 { check = nil }
            state = actual
        } catch {
            failure = "현재 바닥재 카탈로그 상태를 읽지 못했습니다."
        }
    }

    private func messageForCheck(_ error: Error) -> String {
        switch (error as? AuthoringFailure)?.code {
        case "DEFAULT_CATALOGUE_INCOMPATIBLE": "이 버전의 Manager에서는 설치할 수 없는 바닥재입니다."
        case "DEFAULT_CATALOGUE_INTEGRITY", "DEFAULT_CATALOGUE_UNTRUSTED", "FLOOR_RELEASE_UNTRUSTED",
             "FLOOR_RELEASE_INVALID": "바닥재 릴리스를 검증하지 못했습니다."
        case "FLOOR_RELEASE_UNAVAILABLE": "현재 제작 서비스에서는 바닥재 업데이트를 사용할 수 없습니다."
        default: "해당 태그의 바닥재 업데이트를 확인하지 못했습니다."
        }
    }
}
