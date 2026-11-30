// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit
import Darwin
#if DEBUG
import OSLog
#endif

public struct NativeBoundedOEXJob: Decodable, Sendable {
    public let id: String
    public let state: String
}

public struct AuthoringSession: Decodable, Equatable, Sendable {
    public let userId: String
    public let tenantId: String
    public let role: String
    public let csrfToken: String
    public let expiresAt: String
    public var nativeOexExportProfile: String? = nil
    public var nativePublicationProfile: String? = nil
    public var nativeRenderedArtworkThumbnailProfile: String? = nil
    public var modelPreparationProfile: String? = nil
    public var modelOriginalInspectionProfile: String? = nil
    public var nativeLargeModelPreparationProfile: String? = nil
    public var compactModelVariantProfile: String? = nil
    /// Proposed server field; no runtime family has been admitted yet.
    public var nativeGpuModelPreparationProfile: String? = nil
    public var nativeModelCandidateReplacementProfile: String? = nil
    public var nativeProductImagePreparationProfile: String? = nil
    public var nativeInitialProductImagePreparationProfile: String? = nil
    public var nativeProductImageThumbnailRepairProfile: String? = nil
    public var nativeRequiredModelOriginalProfile: String? = nil
    public var nativeFinishedHayesOriginalProfile: String? = nil
    public var nativeAuthoringProposalProfile: String? = nil
    public var nativeRecordedFloorDefaultProfile: String? = nil
    public var nativeViewerBudgetPolicyProfile: String? = nil
    public var nativeSceneAuthoringProposalProfile: String? = nil
    public var nativeDoorPairAuthoringProfile: String? = nil
    public var nativeDoorPairEditProfile: String? = nil
    public var nativeFixtureAuthoringProposalProfile: String? = nil
    public var nativeLightObjectAuthoringProposalProfile: String? = nil
    public var nativeFixtureFirstAuthoringProfile: String? = nil
    public var advertisesFixtureFirstAuthoring: Bool {
        nativeFixtureFirstAuthoringProfile == LightObjectAuthoring.fixtureFirstProfile
    }
    public var nativeTrackSpotAimProfile: String? = nil
    public var nativeSpotBeamFitProfile: String? = nil

    public var advertisesSpotBeamFit: Bool {
        nativeSpotBeamFitProfile == "saved-head-spot-beam-fit-v1"
    }
    public var nativeFrameImageFitProposalProfile: String? = nil
    public var nativeDefaultSeatProposalProfile: String? = nil
    public var nativeFurnishingWalkingCollisionProfile: String? = nil
    public var workspacePortalModularFitProfile: String? = nil
    public var workspacePortalRectangularFitProfile: String? = nil
    public var workspaceFurnishingReusableFitProfile: String? = nil
    public var nativeFreshImagePreparationProfile: String? = nil
    public var nativeOriginalImageCoarseProfile: String? = nil
    public var workspaceMaterialProfile: String? = nil
    public var workspaceFurnishingProfile: String? = nil
    public var defaultCatalogueUpdateProfile: String? = nil
    public var quietOakFloorUpdateProfile: String? = nil
    public var workspaceFurnishingStoolProfile: String? = nil
    public var workspaceFurnishingRoomVisualProfile: String? = nil
    public var workspaceArtworkFrameProfile: String? = nil
    public var workspaceArtworkFrameModelsProfile: String? = nil
    public var workspaceArtworkFramePreparationProfile: String? = nil
    public var workspaceInfoStandPreparationProfile: String? = nil
    public var workspaceBenchBaseColorPreparationProfile: String? = nil
    public var workspaceBenchModelForwardProfile: String? = nil
    public var workspaceInfoStandReplacementProfile: String? = nil
    public var workspaceFurnishingThumbnailProfile: String? = nil
    public var workspaceRegisteredFrameLineageProfile: String? = nil
    public var workspacePortalFinishProfile: String? = nil
    public var workspaceCeilingRailProfile: String? = nil
    public var roomBaseLightProfile: String? = nil
    public var roomBaseLightPlacementProfile: String? = nil
    public var roomCeilingFillProfile: String? = nil
    public var nativeRoomCeilingFillDefaultProfile: String? = nil
    public var nativeRoomCeilingFillRoomLocalProfile: String? = nil
    public var roomSupplementalCeilingFillProfile: String? = nil

    public var advertisesFurnishingWalkingCollision: Bool {
        nativeFurnishingWalkingCollisionProfile == FurnishingWalkingCollisionEvaluation.profile
    }

    public var advertisesRecordedFloorDefault: Bool {
        nativeSceneAuthoringProposalProfile == "saved-head-scene-v1"
            && nativeRecordedFloorDefaultProfile == RecordedFloorCommand.profile
    }

    public var advertisesRoomBaseLight: Bool { roomBaseLightProfile == RoomBaseLightAction.profile }
    public var advertisesRoomBaseLightPlacement: Bool {
        advertisesRoomBaseLight && roomBaseLightPlacementProfile == RoomBaseLightPlacement.profile
    }
    public var advertisesRoomCeilingFill: Bool {
        advertisesRoomBaseLightPlacement && roomCeilingFillProfile == RoomCeilingFill.profile
    }
    public var advertisesRoomCeilingFillDefault: Bool {
        advertisesRoomCeilingFill && nativeRoomCeilingFillDefaultProfile == RoomCeilingFill.defaultProfile
    }
    public var advertisesRoomLocalCeilingFill: Bool {
        advertisesRoomCeilingFillDefault && nativeRoomCeilingFillRoomLocalProfile == RoomCeilingFill.roomLocalProfile
    }
    public var advertisesRoomSupplementalCeilingFill: Bool {
        advertisesRoomCeilingFill && roomSupplementalCeilingFillProfile == RoomCeilingFill.supplementalProfile
    }
    public var advertisesRenderedArtworkThumbnail: Bool {
        nativeRenderedArtworkThumbnailProfile == ViewportRenderedThumbnail.profile
    }

    public var advertisesWorkspacePortalFinish: Bool {
        advertisesWorkspaceArtworkFrameModels && workspacePortalFinishProfile == "workspace-portal-finish-v1"
    }

    public var advertisesWorkspaceCeilingRail: Bool {
        advertisesWorkspaceFurnishingRoomVisual && workspaceFurnishingReusableFitProfile == "source-bound-fit-v1"
            && workspaceCeilingRailProfile == "workspace-ceiling-rail-v1"
    }

    public var advertisesCurrentDefaultCatalogueUpdate: Bool {
        defaultCatalogueUpdateProfile == DefaultCatalogueUpdateCheck.capability
            && advertisesWorkspaceCeilingRail && advertisesWorkspacePortalFinish
            && workspacePortalModularFitProfile == WorkspaceFurnishingFitProfile.modularPortal.rawValue
    }

    public var advertisesFloorCatalogueUpdate: Bool {
        quietOakFloorUpdateProfile == FloorCatalogueUpdateCheck.capability
    }

    public var advertisesWorkspaceRectangularPortalFit: Bool {
        advertisesWorkspacePortalFinish
            && workspaceFurnishingReusableFitProfile == "source-bound-fit-v1"
            && workspacePortalRectangularFitProfile == WorkspaceFurnishingFitProfile.rectangularPortal.rawValue
    }

    public var advertisesWorkspaceFurnishingStool: Bool {
        workspaceFurnishingProfile == "workspace-furnishing-intake-v1"
            && workspaceFurnishingStoolProfile == "workspace-furnishing-stool-v1"
    }

    public var advertisesWorkspaceFurnishingRoomVisual: Bool {
        advertisesWorkspaceFurnishingStool
            && workspaceFurnishingRoomVisualProfile == "workspace-furnishing-room-visual-v1"
    }

    public var advertisesWorkspaceArtworkFrame: Bool {
        advertisesWorkspaceFurnishingRoomVisual && workspaceArtworkFrameProfile == "workspace-artwork-frame-v1"
    }

    public var advertisesWorkspaceArtworkFrameModels: Bool {
        advertisesWorkspaceArtworkFrame && workspaceArtworkFrameModelsProfile == "workspace-artwork-frame-models-v1"
    }

    public var advertisesWorkspaceArtworkFramePreparation: Bool {
        advertisesWorkspaceArtworkFrameModels
            && workspaceArtworkFramePreparationProfile == WorkspaceArtworkFramePreparationPolicy.profile
    }

    public var advertisesWorkspaceInfoStandPreparation: Bool {
        advertisesWorkspaceFurnishingRoomVisual
            && workspaceInfoStandPreparationProfile == WorkspaceFurnishingPreparationPolicy.infoStandProfile
    }

    public var advertisesWorkspaceInfoStandReplacement: Bool {
        advertisesWorkspaceFurnishingRoomVisual
            && workspaceInfoStandReplacementProfile == WorkspaceInfoStandReplacement.profile
    }
}
public struct AuthoringPage<Item: Decodable & Sendable>: Decodable, Sendable {
    public let items: [Item]
    public let nextCursor: String?
}
public struct WorkspaceFurnishingThumbnailCandidatePage: Sendable {
    public let source: WorkspaceFurnishingThumbnailSource
    public let items: [WorkspaceFurnishingThumbnailCandidate]
    public let nextCursor: String?
}
public struct WorkspaceFurnishingThumbnailSelectionResult: Sendable {
    /// A retried POST can replay a historical selection; current is a later GET.
    public let recorded: WorkspaceFurnishingThumbnailSelection
    public let current: WorkspaceFurnishingThumbnailSelection
}
/// This capture POST was definitively rejected on this attempt. A prior
/// uncertain use of the same capture request ID still requires reconciliation.
public struct WorkspaceFurnishingThumbnailPreparationRejection: Error, Sendable {
    public let requestId: String
    public let failure: AuthoringFailure
}
/// This HTTP POST was rejected before acknowledgement. It does not disprove
/// an earlier uncertain attempt with the same request ID.
public struct WorkspaceFurnishingThumbnailSelectionRejection: Error, Sendable {
    public let requestId: String
    public let failure: AuthoringFailure
}
public struct WorkspaceFurnishingThumbnailImage: Sendable {
    public let selection: WorkspaceFurnishingThumbnailSelection
    public let candidate: WorkspaceFurnishingThumbnailCandidate
    public let data: Data
}
public struct NativeArtist: Codable, Sendable, Identifiable {
    public let id: String
    public let userId: String?
    public let revision: Int
    public let name: String
    public let bio: String
    public let archived: Bool
}
public struct ArtworkSummary: Codable, Sendable, Identifiable {
    public let id: String
    public let artistId: String
    public let revision: Int
    public let title: String
    public let archived: Bool
    public let approvedRevision: Int?
}
public struct ArtworkMetadata: Codable, Equatable, Sendable {
    public struct Dimensions: Codable, Equatable, Sendable {
        public var width = 1.0, height = 1.0
        public var depth: Double?
        public var unit = "m"
    }
    public struct Rights: Codable, Equatable, Sendable {
        public struct Permissions: Codable, Equatable, Sendable {
            public var display = true, download = false, export = false, commercial = false
        }
        public var holder = ""
        public var ownership = "owner"
        public var licenseId: String?
        public var licenseText: String? = "전시만 허용. 원본 다운로드와 내보내기 허용 없음."
        public var permissions = Permissions()
        public var creditLine = ""
        public var validFrom: String?
        public var expiresAt: String?
    }
    public struct Provenance: Codable, Equatable, Sendable {
        public var source = "human-authored"
        public var sourceUnits = "m"
        public var scaleApplied = false
        public var notes = ""
    }
    public struct DisplayReference: Codable, Equatable, Sendable {
        public struct Bounds: Codable, Equatable, Sendable {
            public let min: [Double], max: [Double]
        }
        public struct Pose: Codable, Equatable, Sendable {
            public let position: [Double], rotation: [Double], scale: [Double]
        }
        public let version: Int
        public let status: String
        public let assetSha256: String
        public let rawBounds: Bounds
        public let referenceHeightMeters: Double
        public let pose: Pose
    }
    public var title = "", description = ""
    public var medium: String?
    public var creationYear: Int?
    public var dimensions = Dimensions()
    public var rights = Rights()
    public var provenance = Provenance()
    public var displayReference: DisplayReference?
    public init() {}
}
public struct NativeArtwork: Codable, Sendable, Identifiable {
    public struct Asset: Codable, Sendable, Identifiable {
        public let id: String, mime: String, state: String, sha256: String
        public let bytes: Int64
    }
    public let id: String, artistId: String
    public let revision: Int
    public let approvedRevision: Int?
    public let approvedAssetId: String?
    public let metadata: ArtworkMetadata?
    public let assets: [Asset]
    public let archived: Bool
}
public struct AuthoringFailure: Error, LocalizedError, Sendable {
    public let status: Int
    public let code: String
    public let role: String?
    public let field: String?
    public let trackSpotAimDiagnostic: NativeTrackSpotAimDiagnostic?
    public let doorPairViolation: NativeDoorPairViolation?
    public init(_ code: String, status: Int = 0, role: String? = nil, field: String? = nil,
                trackSpotAimDiagnostic: NativeTrackSpotAimDiagnostic? = nil,
                doorPairViolation: NativeDoorPairViolation? = nil) {
        self.trackSpotAimDiagnostic = trackSpotAimDiagnostic
        self.doorPairViolation = doorPairViolation
        self.code = code; self.status = status
        self.role = role.flatMap(WorkspaceMaterialRole.init(rawValue:))?.rawValue
        self.field = Self.safeField(field) ? field : nil
    }
    static func safeCode(_ code: String) -> Bool {
        code.range(of: "^[A-Z0-9_]{1,80}$", options: .regularExpression) != nil
    }
    static func safeField(_ field: String?) -> Bool {
        field.map { $0.range(of: "^[A-Za-z][A-Za-z0-9_.-]{0,63}$", options: .regularExpression) != nil } ?? true
    }
    public var errorDescription: String? {
        switch code {
        case "ARTWORK_DISPLAY_REFERENCE_INVALID": return "원본 단위 미확인 작품의 임시 표시 기준과 파일을 확인하세요. 배치 위치는 숫자로 입력할 수 있습니다."
        case "MODEL_PREPARATION_PROFILE_UNSUPPORTED": return "선택한 GLB의 구조가 이 파일 검사에서 지원하는 범위와 맞지 않습니다."
        case "MODEL_PREPARATION_DISPLAY_REFERENCE_INVALID": return "준비된 파일의 좌표와 임시 표시 기준을 확인하지 못했습니다."
        case "EXHIBITION_COMPARISON_STALE": return "저장본이 비교 후 바뀌었습니다. 현재 입력은 유지됩니다. 저장본을 다시 비교하세요."
        case "DOOR_PAIR_EDIT_INVALID": return doorPairViolation?.message(in: nil) ?? "연결된 문의 크기와 문틀을 확인하세요."
        case "ARCHITECTURE_FIELDS_INVALID": return "공간 이름·크기·위치를 확인하세요. 크기는 0보다 큰 값, 위치는 숫자로 입력하세요."
        case "FURNISHING_FIELDS_INVALID": return "받침의 위치·회전·비례 크기를 확인하세요. 위치는 미터, 회전은 −180–180도, 비율은 0.1–4입니다. 입력과 기존 전시는 유지됩니다."
        case "FURNISHING_INVALID", "FURNISHING_CATALOG_INVALID": return "현재 지원하는 받침 정보를 확인하지 못했습니다. 기존 받침과 입력은 유지됩니다."
        case "FURNISHING_PREVIEW_FAILED": return "받침을 미리 보지 못했습니다. 받침 전체가 공간 안에 들어가는 위치와 크기를 확인하세요. 기존 전시와 입력은 유지됩니다."
        case "LIGHT_FIXTURE_REQUIRED": return "이 조명에 적합한 기구를 선택하세요. 기존 조명은 기구를 연결해 복구하거나 조명과 기구를 함께 삭제할 수 있습니다."
        case "LIGHT_FIXTURE_SOURCE_UNAVAILABLE": return "이 기구의 모델 또는 사용 권한을 확인할 수 없습니다. 카탈로그에서 다른 기구를 선택하세요."
        case "LIGHT_FIELDS_INVALID": return "조명 입력을 확인하세요. 밝기는 0–1000000, 선형 RGB는 0–1, 빔 전체각은 0보다 크고 90도 이하, 면광원 크기는 0.01–100m입니다. 입력과 기존 설정은 유지됩니다."
        case "LIGHT_SELECTION_CHANGED": return "선택한 조명을 다시 확인하세요. 현재 입력과 저장된 설정은 유지됩니다."
        case "LIGHT_PREVIEW_FAILED": return "조명 미리보기를 확인하지 못했습니다. 조명이 속한 공간 안의 위치와 입력, 로컬 제작 연결을 확인하세요. 입력과 저장된 설정은 유지됩니다."
        case "SURFACE_MATERIAL_INVALID": return "색상과 재질 값을 확인하세요. 색상 코드는 #rrggbb, 거칠기와 금속성은 0부터 1까지 입력하세요. 입력과 기존 설정은 유지됩니다."
        case "SURFACE_MATERIAL_TEXTURE_INVALID": return "무늬 반복은 0.05–20 m, 회전은 −180–180도, 요철 강도는 0–2로 입력하세요. 입력과 기존 재질은 유지됩니다."
        case "MATERIAL_CATALOG_INVALID": return "재질 목록을 확인하지 못했습니다. 기존 재질과 입력은 유지됩니다."
        case "MATERIAL_DECLARATION": return "재질 이름, 출처와 권리 입력을 확인하세요."
        case "WORKSPACE_MATERIAL_BINDING_INVALID": return "바닥과 반복 크기, 회전 값을 확인하세요."
        case "WORKSPACE_MATERIAL_BINDING_UNSUPPORTED": return "이 표면이나 재질 맵 조합은 현재 런타임에서 연결할 수 없습니다."
        case "WORKSPACE_MATERIAL_BINDING_SAMPLING_UNSUPPORTED": return "이 바닥에 기존 요철 또는 주변광 차폐 설정이 있어 다른 재질로 교체할 수 없습니다."
        case "WORKSPACE_MATERIAL_SAVED_DRAFT_REQUIRED": return "현재 전시를 저장한 뒤 재질을 연결하세요."
        case "NATIVE_SURFACE_CAPABILITY_UNAVAILABLE": return "현재 저장본의 편집 정책에서는 바닥 재질을 연결할 수 없습니다."
        case "NATIVE_DOCUMENT_STATE_CHANGED": return "저장 문서가 바뀌었습니다. 전시를 다시 확인하세요."
        case "MATERIAL_INTAKE_LIMIT": return "진행 중인 재질 등록이 한도에 도달했습니다. 기존 등록을 마친 뒤 다시 시도하세요."
        case "MATERIAL_MAP_DESCRIPTOR", "MATERIAL_MAP_DIMENSIONS", "PNG_PIXEL_LIMIT_EXCEEDED", "FORMAT_REJECTED":
            return "크기가 8 MiB 이하이고 픽셀이 419만 개 이하인 8비트 RGB 또는 RGBA PNG를 선택하세요."
        case "MATERIAL_MAP_COLOR_SPACE": return "색상 맵은 sRGB, 데이터 맵은 선형 색 공간의 PNG를 선택하세요."
        case "DISPLAY_PERMISSION_REQUIRED": return "이 재질의 전시 권한을 확인하세요."
        case "WORKSPACE_MATERIAL_UNAVAILABLE": return "이 작업공간에서 재질을 등록할 수 없습니다. 연결 상태를 확인하세요."
        case "ROLE_CONFLICT", "MODEL_CONFLICT", "UPLOAD_INTEGRITY": return "선언한 파일과 받은 파일이 다릅니다. 원래 파일로 등록을 이어가거나 새로 등록하세요."
        case "FURNISHING_DECLARATION": return "비품 이름, 출처, 권리와 32 MiB 이하 GLB 파일을 확인하세요."
        case "WORKSPACE_FURNISHING_UNAVAILABLE": return "현재 작업공간에서 이 비품을 등록하거나 배치할 수 없습니다."
        case "WORKSPACE_BENCH_SEAT_UNAVAILABLE": return "착석 설정을 지원하는 작업 공간에서 전시를 저장한 뒤 다시 시도하세요."
        case "FURNISHING_VALIDATION_UNAVAILABLE": return "비품 검증이 중단됐습니다. 등록 기록에서 상태를 확인하고 검증을 다시 시도하세요."
        case "FRAME_PREPARATION_SOURCE_UNSUPPORTED": return "이 원본 GLB는 자동 보정을 지원하지 않습니다. 지원되는 원본을 선택하세요."
        case "FRAME_PREPARATION_RIGHTS_DENIED": return "자동 보정에 필요한 원본 권리 정보를 확인하세요."
        case "FRAME_PREPARATION_UNSAFE": return "액자 보정본이 검증을 통과하지 못했습니다. 등록 기록에서 상태를 확인하세요."
        case "WORKSPACE_FURNISHING_INVALID": return "선택한 공간과 비품의 위치, 방향, 크기를 확인하세요."
        case "FRAME_SAVED_DRAFT_REQUIRED": return "전시를 저장한 뒤 액자를 연결하거나 해제하세요."
        case "FRAME_TARGET_STALE": return "저장된 작품 배치가 바뀌었습니다. 전시를 다시 열고 작품을 선택하세요."
        case "FRAME_IMAGE_FIT_UNAVAILABLE": return "이 작업공간에서는 액자 이미지 맞춤을 사용할 수 없습니다."
        case "FRAME_IMAGE_FIT_INVALID", "FRAME_IMAGE_FIT_STALE", "FRAME_IMAGE_FIT_CONFLICT": return "작품과 액자의 저장 상태가 바뀌었습니다. 저장본을 다시 연 뒤 확인하세요."
        case "FRAME_IMAGE_FIT_UNSUPPORTED": return "이 액자와 이미지의 조합은 이미지 맞춤을 지원하지 않습니다."
        case "FRAME_ASSET_UNSUPPORTED": return "이 작업공간에서 지원하는 등록 액자와 승인된 평면 이미지를 선택하세요."
        case "FRAME_SIZE_UNSUPPORTED": return "폭 60 cm, 높이 80 cm로 승인된 작품을 선택하세요."
        case "FRAME_DEPTH_UNSUPPORTED": return "깊이 정보가 없는 평면 작품을 선택하세요."
        case "FRAME_TRANSFORM_UNSUPPORTED": return "공간과 작품 배치의 배율을 확인하세요. 액자를 연결하려면 작품이 승인된 크기로 표시되어야 합니다."
        case "FRAME_PROCEDURAL_CONFLICT": return "기존 액자 설정을 해제하고 전시를 저장한 뒤 다시 시도하세요."
        case "PORTAL_SAVED_DRAFT_REQUIRED": return "전시를 저장한 뒤 출입구 마감을 연결하거나 해제하세요."
        case "PORTAL_TARGET_STALE": return "저장된 문을 다시 확인하세요."
        case "PORTAL_ASSET_UNSUPPORTED": return "지원되는 출입구 마감 원본 GLB를 선택하세요."
        case "PORTAL_SIZE_UNSUPPORTED": return "폭 2.4 m, 높이 2.6 m인 문을 선택하세요."
        case "PORTAL_TRANSFORM_UNSUPPORTED": return "문이 바닥에서 시작하며 벽과 공간의 배율이 1인지 확인하세요."
        case "PORTAL_WALL_DEPTH_UNSUPPORTED": return "선택한 문이 속한 벽의 두께를 확인하세요. 지원되는 두께는 0.2 m입니다."
        case "ARCHITECTURE_SELECTION_CHANGED": return "선택한 대상이 바뀌었습니다. 입력을 취소한 뒤 대상을 다시 선택하세요."
        case "PLACEMENT_APPLY_REQUIRED": return "배치와 위치 입력을 먼저 적용하거나 취소하세요. 입력과 기존 전시는 그대로 유지됩니다."
        case "ARCHITECTURE_APPLY_REQUIRED": return "공간·재질 변경을 적용하거나 입력을 취소한 뒤 전시를 저장하세요."
        case "FILE_SIZE_INVALID": return "파일은 1바이트에서 32 MiB까지 지원합니다."
        case "FILE_FORMAT_UNSUPPORTED": return "GLB 또는 PNG 파일을 선택하세요."
        case "FILE_CHANGED": return "읽는 동안 파일이 바뀌었습니다. 저장을 마친 뒤 다시 선택하세요."
        case "FILE_READ_FAILED", "FILE_REGULAR_REQUIRED": return "파일을 읽을 수 없습니다. 파일 위치와 접근 권한을 확인하세요."
        case "FLOOR_APPLY_REQUIRED": return "바닥 설정을 공간에서 확인한 뒤 적용하거나 입력을 되돌려 주세요."
        case "FLOOR_RECORDING_UNASSIGNED": return "이 공간의 선택한 바닥 재질에 승인된 발소리 녹음이 연결되어 있지 않습니다."
        case "FLOOR_RECORDING_RESPONSE_INVALID": return "이 바닥의 발소리 연결을 확인하지 못했습니다. 설정은 적용되지 않았습니다."
        case "FLOOR_SETTINGS_INVALID", "FLOOR_PRESET_REQUIRED": return "바닥 재질과 변경할 항목을 선택하고 입력 범위를 확인하세요."
        case "WALL_FINISH_INVALID", "WALL_FINISH_PREVIEW_FAILED": return "선택한 벽과 마감 수치를 확인하세요. 문·작품과의 여유 공간이 필요하며 기존 설정과 입력은 유지됩니다."
        case "FLOOR_TARGET_INVALID", "CONCRETE_FOOTSTEPS_INVALID": return "실제 바닥 표면을 선택하고 기존 발소리 설정을 확인하세요. 바닥 외관과 다른 소리는 유지됩니다."
        case "ROOM_AUDIO_SAVE_REQUIRED": return "편집 가능한 전시를 저장한 뒤 공간 소리를 설정하세요."
        case "ROOM_AUDIO_TRACK_UNAVAILABLE": return "이 전시에서 공개 재생과 내보내기를 허용한 승인 WAV를 선택하세요."
        case "ROOM_AUDIO_MEDIA_LIMIT": return "전시에 연결할 수 있는 오디오 파일 수를 초과했습니다."
        case "FLOOR_SOUND_CONFLICT": return "선택한 바닥에 재질 소리 설정이 있습니다. 기존 설정을 바꾸지 않고 콘크리트 발소리 선택을 중단했습니다."
        case "EXHIBITION_EXPORT_SAVE_REQUIRED": return "현재 입력을 전시 저장본에 반영한 뒤 내보내세요."
        case "VIEWER_ENTRANCE_INVALID": return "시작 화면의 작가·소개·이미지 설정을 확인하세요. 작가는 512자, 소개는 4,096자, 입장권 제목은 160자, 안내는 512자, 이미지 설명은 2,048자까지 지원하며, 표지는 전시에 포함한 8 MiB 이하 PNG와 설명이 필요합니다."
        case "PUBLICATION_REVIEW_REQUIRED": return "현재 저장본을 확인하고 작품의 표시 권리를 확인하세요."
        case "PUBLICATION_PLAN_CHANGED": return "공개 준비를 시작한 실행본 또는 설정과 현재 상태가 다릅니다. 보관한 요청·식별자와 이전 공개본은 유지했습니다. 같은 준비 상태에서 다시 확인하세요."
        case "WATERMARK_FIELDS_INVALID": return "워터마크 문구·위치·크기·진하기를 확인하세요. 크기는 8–24 px, 불투명도는 0.1–0.6입니다."
        case "WATERMARK_TEXT_UNSUPPORTED": return "사본 삽입은 지원하는 영문·숫자·기호 80자까지 사용합니다. 다른 언어는 화면 표시를 선택하세요."
        case "WATERMARK_RUNTIME_UNAVAILABLE": return "이 실행본은 새 워터마크 설정을 지원하지 않습니다. 입력과 저장 요청을 보존했습니다. 지원 실행본에서 다시 확인하세요."
        case "PUBLICATION_RESPONSE_INVALID": return "공개 준비 상태를 확인하지 못했습니다. 같은 요청으로 다시 확인하세요."
        case "PUBLICATION_SCOPE_CHANGED", "PUBLICATION_STATUS_UNCONFIRMED": return "이 Mac의 준비 상태를 다시 확인하세요. 제작 중인 전시와 이전 기록은 유지됩니다."
        case "PUBLICATION_STAGE_UNAVAILABLE": return "현재 실행본에서 이 공개 준비 방식을 사용할 수 없습니다. 보관한 요청과 전시는 유지됩니다."
        case "PUBLICATION_NOT_READY": return "공개 준비에 필요한 항목이 남아 있습니다. 작품의 승인·표시 권리와 전시 정보를 확인하세요."
        case "PUBLISHED_DRAFT_IMMUTABLE": return "이 공개용 저장본은 변경할 수 없습니다. 원래 제작 전시에서 편집하세요."
        case "NATIVE_OEX_EXPORT_LIMIT": return "이 실행본의 대용량 OEX는 최대 512 MiB를 지원합니다. 원본과 기존 파일은 유지됩니다."
        case "NATIVE_OEX_EXPORT_BUSY": return "이전 내보내기 작업이 진행 중입니다. 종료를 확인한 뒤 다시 내보내세요."
        case "NATIVE_OEX_EXPORT_UNCERTAIN", "NATIVE_OEX_EXPORT_STAGE_UNCERTAIN", "NATIVE_OEX_EXPORT_FILE_UNCERTAIN": return "이전 내보내기의 종료를 아직 확인하지 못했습니다. 입력과 기존 파일은 유지됩니다. 다시 내보내면 같은 작업의 상태부터 확인합니다."
        case "NATIVE_OEX_EXPORT_UNAVAILABLE": return "현재 실행본에서 대용량 내보내기를 사용할 수 없습니다. 전시와 기존 파일은 보존됩니다."
        case "NATIVE_OEX_EXPORT_CAPACITY": return "내보내기에 필요한 저장 공간이 부족합니다. 전시와 기존 파일은 보존됩니다."
        case "OEX_LIMIT": return "내보내기 파일은 최대 64 MiB를 지원합니다. 전시의 작품 파일 크기를 확인하세요."
        case "RIGHTS_DENIED": return "내보내기를 허용하지 않은 작품이 있습니다. 작품의 권리와 내보내기 허용을 확인하세요."
        case "OEX_SOURCE_CHANGED", "ASSET_INTEGRITY": return "저장한 전시와 현재 작품 파일 또는 승인 상태가 다릅니다. 작품을 확인한 뒤 전시를 다시 저장하세요."
        case "OEX_PROFILE_INVALID", "OEX_EXTENSION_UNSUPPORTED", "OEX_LEGAL_NOTICE_INVALID", "OEX_INVALID": return "현재 전시에 OEX로 내보낼 수 없는 정보가 있습니다. 전시와 작품 정보를 확인하세요."
        case "OEX_RESPONSE_INVALID": return "내보내기 파일을 확인하지 못했습니다. 저장하지 않았습니다. 다시 시도하세요."
        case "OEX_FILE_REQUIRED": return "이 Mac의 OEX 파일을 선택하세요."
        case "OEX_FORMAT_INVALID": return "OEX 파일의 형식을 확인하지 못했습니다. 원본을 보관하고 지원되는 전시 파일인지 확인하세요."
        case "OEX_IMPORT_PROFILE_UNAVAILABLE": return "이 실행본은 해당 OEX 전송 방식을 아직 지원하지 않습니다. 원본과 작업 기록을 보관하세요."
        case "OEX_IMPORT_FILE_CHANGED": return "처음 선택한 OEX와 다른 파일입니다. 원래 파일을 다시 선택하세요."
        case "OEX_IMPORT_SCOPE_CHANGED": return "작업 공간이 바뀌어 가져오기를 멈췄습니다. 원래 작업 공간에서 다시 확인하세요."
        case "OEX_IMPORT_INVALID", "OEX_IMPORT_RESPONSE_INVALID": return "가져오기 상태를 확인하지 못했습니다. 원본 파일을 보관하고 다시 확인하세요."
        case "EXPORT_WRITE_FAILED": return "파일을 저장하지 못했습니다. 저장 위치와 여유 공간을 확인하고 다시 시도하세요."
        case "IMPORT_DERIVED_REQUIRED": return "같은 JPEG 원본을 다시 선택해 변환 파일을 준비하세요. 저장한 요청은 유지됩니다."
        case "IMPORT_CONTEXT_CHANGED": return "작업 공간이나 파일 검사 요청이 바뀌었습니다. 저장한 요청을 다시 확인하세요."
        case "IMPORT_DRAIN_PENDING": return "작품 파일 처리의 종료를 아직 확인하지 못했습니다. 저장한 요청과 원본을 유지한 채 상태를 확인하거나 로컬 제작을 정상 정지하세요."
        case "IMPORT_MODEL_BINDING_INVALID": return "감상용 파일 요청의 파일·설정·작업 식별 정보가 일치하지 않습니다. 저장한 원본과 요청을 유지했습니다."
        case "IMPORT_MODEL_UNAVAILABLE": return "이 실행본은 저장한 감상용 파일 요청을 지원하지 않습니다. 원본과 요청을 보존했으니 지원 실행본에서 다시 확인하세요."
        case "IMPORT_MODEL_METADATA_HELD": return "준비된 파일을 승인하거나 가능한 경우 검사를 중단한 뒤 ‘다른 파일 검사 준비’를 선택하면 작품 정보를 다시 저장할 수 있습니다."
        case "IMPORT_MODEL_NEW_REVISION_REQUIRED": return "이 작품 버전은 이미 승인됐습니다. 작품 정보를 저장해 새 버전을 만든 뒤 파일 검사를 시작하세요. 대기 목록에서 연 파일은 목록으로 돌려놓았다가 다시 여세요."
        case "IMPORT_ICC_UNAVAILABLE": return "이 실행본은 저장한 ICC 변환 요청을 지원하지 않습니다. 원본과 요청을 보존했으니 지원 실행본에서 다시 확인하세요."
        case "IMPORT_INTENT_CHANGED": return "이전 검사 요청과 파일 또는 권리 입력이 다릅니다. 이전 요청을 완료하거나 취소한 뒤 새 검사를 시작하세요."
        case "IMPORT_FILE_REQUIRED": return "이전 요청과 같은 파일을 다시 선택하세요. 저장한 요청은 유지됩니다."
        default: break
        }
        return switch status {
        case 401: "작업 공간 연결이 만료되었습니다. 다시 연결하세요. 편집 중인 내용은 유지됩니다."
        case 403: "현재 작업 공간에서 이 작업을 수행할 권한이 없습니다. 입력은 유지됩니다."
        case 409, 412: "다른 곳에서 내용이 변경됐습니다. 입력을 유지하고 서버 내용과 비교하세요."
        case 400: "입력 형식과 권리 정보를 확인하세요."
        default: "제작 서비스에 연결하지 못했습니다. 입력을 유지하고 다시 시도하세요."
        }
    }
}
private struct APIErrorEnvelope: Decodable { let code: String; let role: String?; let field: String? }
private struct DoorPairErrorEnvelope: Decodable { let doorPairViolation: NativeDoorPairViolation }
private struct TrackSpotAimErrorMessage: Decodable { let message: String }
private final class LocalRedirectBlocker: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// A private in-memory cookie jar per selected native installation. Callers get
/// typed CMS operations, never an arbitrary authenticated URL request API.
/// An exact streamed snapshot released only after the selected producer confirms
/// its response drain and known-stage cleanup for the same authenticated operation.
public struct NativeBoundedOEXExport: Sendable {
    private let archive: NativeOEXArchive
    public var count: Int { archive.count }
    public var sha256: String { archive.sha256 }
    fileprivate init(_ archive: NativeOEXArchive) { self.archive = archive }
    public func write(to url: URL) async throws { _ = try await archive.writeBoundedVerified(to: url) }

    func write(to url: URL, expectedParent: (dev_t, ino_t)?) async throws -> Bool {
        try await archive.writeBoundedVerified(to: url, expectedParent: expectedParent)
    }
}
private struct NativeOEXExportResponse: Sendable {
    let archive: NativeOEXArchive
    let operationId: String?
}
private struct NativeOEXExportCompletion: Decodable, Sendable {
    let operationId: String
    let state: String
    let etag: String?
    let bytes: Int?
    let sha256: String?
}

public enum NativeOEXExportProgress: Equatable, Sendable {
    case packing(completed: Int?, total: Int?)
    case checkingPackage
    case receiving(bytes: Int, total: Int?)
    case verifying
}

private struct NativeOEXPreparationStatus: Decodable {
    struct Progress: Decodable {
        let phase: String
        let completedItems: Int?
        let totalItems: Int?
    }
    let operationId: String
    let state: String
    let progress: Progress

    var update: NativeOEXExportProgress? {
        guard state == "pending" else { return nil }
        switch (progress.phase, progress.completedItems, progress.totalItems) {
        case ("packing", nil, nil): return .packing(completed: nil, total: nil)
        case ("packing", let completed?, let total?) where (1...256).contains(total) && (0...total).contains(completed):
            return .packing(completed: completed, total: total)
        case ("verifying", nil, nil): return .checkingPackage
        default: return nil
        }
    }
}

/// A local workbench lifetime. Server authentication and mutation checks still apply.
public final class CatalogThumbnailAuthority: @unchecked Sendable {
    private let lock = NSLock()
    private var active = true

    public init() {}

    public var isCurrent: Bool {
        lock.lock(); defer { lock.unlock() }
        return active
    }

    public func invalidate() {
        lock.lock(); defer { lock.unlock() }
        active = false
    }
}

public actor AuthoringAPI {
    private let base: URL
    private let tenant: String
    private let transport: URLSession
    private let currentImageThumbnailReviewIssuer = UUID()
    public nonisolated let admitsICCJPEG: Bool
    public nonisolated let admitsSameOwnerArtworkReplacement: Bool
    public nonisolated let productImageRuntimeQualified: Bool
    private let nativeRuntimeManifestSHA256: String?
    private static let placedExitDoorRuntimePin = "1245b842efb55525ebf0c307f984391431552ce19d6f59874dbcd8435b8e39d2"
    #if DEBUG
    private static let defaultSeatRuntimePin = "ca92c7530f594462e459bdf16ff9cd64cc1dd1ffc0d68ab4b13c31e7ea3a7630"
    private static let backedBenchRuntimePin = "f8d5933a2c2e361154dbcc9cb4a332144ca9217e5edb363fdd5056ee70aed702"
    private static let bottomCatalogRuntimePin = "4a0bbccc8ef04c6734407fd448f2b68e6b25a6a7d5f5b0afc33878be5aa29d4d"
    private static let carriedRestoreBenchRuntimePin = "d0209c6ac9980a1507e53fc7a5eaa2b6b254bb60b6a8a1feb2f72d98e48d2874"
    private static let walkingCollisionRuntimePin = "62e3b790a013d9f6895eb4236db17d538ca1996f9bb031d249a675ea9de9be34"
    #endif
    public nonisolated var supportsPlacedExitDoors: Bool {
        #if DEBUG
        nativeRuntimeManifestSHA256 == Self.placedExitDoorRuntimePin
            || Self.supportsR285RoomFillExitRuntime(manifest: nativeRuntimeManifestSHA256)
            || Self.supportsR285SupplementalFillRuntime(manifest: nativeRuntimeManifestSHA256)
            || Self.supportsR285InitialProductImageRuntime(manifest: nativeRuntimeManifestSHA256)
            || Self.supportsR285ClosingArticulationRuntime(manifest: nativeRuntimeManifestSHA256)
        #else
        false
        #endif
    }
    public nonisolated let largeModelRuntimeQualified: Bool
    // These reviewed v5 tuples are local-validation payloads. Release admission
    // requires separate package qualification.
    #if DEBUG
    private static let workspaceMaterialManifestPins: Set<String> = [
        "40ca49e65e769c4c034eea69300ff65ce8af46ef9b081a9a2b4b1ade12ed9415",
        "cfe1faba63dc6d41e2451ad8bf8870d197a48e1b6d234850bdbad16c23083b59"
    ]
    // A floor-only renderer rejects a draft containing any wall material.
    private static let workspaceWallMaterialManifestPins: Set<String> = [
        "6be2d5969462e4961e9ecbd3b6417936f2f075de1fbc3626d1b4f19cde7e65ec"
    ]
    private static let workspacePortalFinishManifestPin =
        "0bea16fb7d61aa3b0e60921a7f4d8d702025e4857f779fd763b9633f4884b330"
    private static let savedHeadModularRuntimeManifestPin =
        "375672ab366c52a8a177e2815fda65382708aba8126461a903268534918b43fe"
    private static let savedHeadMuseumCaptionManifestPin =
        "4fbd168027090f38776bd75990e27ed336db6c65d15c4af3f17bf428d140440b"
    private static let savedHeadPreparedSignAudioManifestPin =
        "cbf4214bbf755216e8173190ce98ee32fb3f3708bd9c6a25e394eb3ce30e0a0a"
    private static let preparedSignPreReadyPreservationManifestPin =
        "baf33be8865ee1c558874702ca8a772db90a9c59c3ab28759e7fc6ae8d608c86"
    private static let preparedSignPreReadyHayesPreservationManifestPin =
        "5cb2431e561c21e1463f78faf938a5cfc3807c9dd690a545f3474769c1c7f4a9"
    private static let nativePublicationCapacityManifestPin =
        "1209d5d95417d1e29f637d8ce327e78cf38ed1b32eabcb5ab6fd3e2a62a10203"
    private static let sceneRuntimeManifestPin =
        "d6f8eb6a9abca42685de3b8d2671a63ab12795a45387129d76e4343874aa985f"
    private static let fixtureAuthoringRuntimeManifestPin =
        "5b3aadfe5332bdaf084741f2b9a20b0e9c6733c44be36cec7f4d1ddb8ba338f2"
    private static let default111RuntimeManifestPin =
        "4b8a50b3b9debcafdc757048dd98a1a8997feaf894ead81543739d7bd1b85b84"
    private static let default17RuntimeManifestPin =
        "1a0333bcb3f880878348911c6f7e3dfde81044506b3b887609740e4dc06c1738"
    // Exact assembled parent045 +050 candidate. Dedicated adoption/preparation
    // families remain closed and no default runtime selection changes here.
    private static let furnishingThumbnail050RuntimeManifestPin =
        "2c29a8ffe2a56395dd1cdc1b0acd93e4a1623e8aac8b0e10aca30369e60b4626"
    private static let completeStaticRuntimeManifestPin =
        "21de5a4cdc00d01f51f4ae0746c8abc08bc062e71c2d73778f706d2f4e8d6088"
    private static let thumbnailFreshnessRuntimeManifestPin =
        "bc4dc0736a07774550107f12cbab729d91d2156d6ec8828c321dcf0677555c7d"
    private static let portalHayesRuntimeManifestPin =
        "86faf157a49ffa7cd07495a064e19efd2f25e5b2bb5a1944432bae04872305e3"
    private static let renderedSculptureThumbnailOexRuntimeManifestPin =
        "0efbf042ad20b7cd8963751e5cfe5f343ead93d6ced6164e8bbd08566e378c99"
    private static let requiredModelPreparationManifestPins: Set<String> = [
        "f21b1378b39d11fd6ea8f9c89636912f233f884af176e2deb9856dea3ae77b53",
        "af4e787a5fa5c714d60bf24cba23a1b2e7015946d1f4bea9a5777a3af3c8b2d0",
        "a7cab3643e4b6554c70ef4c1fda7bfb2ce5234273dead44711be9f72df9ff34c",
        "3ef0cf579846cfd682e63cf1bf89c8735c042b46a711569b4ec6d6c10870c76c",
        productImageFitWheatManifestPin,
        catalog45RecoveryManifestPin,
        catalog45SelectedRecoveryManifestPin,
        catalog45RetainedProductImageManifestPin,
        catalog45RetainedImageRecoveryManifestPin,
        catalog45StartupCancellationRecoveryManifestPin
    ]
    private static let productImageManifestPin = "157f538603a9557c30dfbb58ffc04755db9e174817aaeeb13353ce90e6dd84a2"
    private static let productImageFitWheatManifestPin = "9c5da125d1789e93bdeb9446060b452fcb33b1bb2d95645c909d60c1ff30d18d"
    private static let catalog45RecoveryManifestPin = "7c3efefb9dc90786da5efdcb1025d5953e0900de333830f3775f138c1dbc21f3"
    private static let catalog45SelectedRecoveryManifestPin = "62200d7ccb47e7ede5d1910a65e0087ac171c595d76ca14df6a19290382e4288"
    private static let catalog45RetainedProductImageManifestPin = "003a98c579e69e1b38a7cb96971f0872f15b8afd169d392a96ac94fe87be9f92"
    private static let catalog45RetainedImageRecoveryManifestPin = "f15d2530a298c3e9507e4719fa3ba65f26aff8cb9b40d9f646f1043976d0a75d"
    private static let catalog45StartupCancellationRecoveryManifestPin = "f738f33c777de39629b6a0ab2dd3a477b45d078b738189e173d00d2cd7ab652a"
    private static let workspaceMaterialMultimapManifestPins: Set<String> = [
        "72a13c526fb422c106f8eefaa7e277e5ab003f3c2085ebd09b2814c0a19ef904",
        "df6efc23ea2d9aab790fc25fab9833db9f5b48b3cb0c5417a1bd7c5ef609ac2a",
        "c42e9657015695601ffb0c4ea493ae9ae6df9c954fce032db3212a1b20d309ee",
        "2645f013b8dcef5bb33f138dc0fac9789bbb508306cca722112f222a7476e871",
        "bdfc8202d851f9f8983440b9475da3fc3ddc6ee1f0bf4cf2c0d4bf1995dde338",
        "ebbf0aeabf013f5071151580495c9c7e5ff6812cbd995769b5e347e01ae92c0b",
        "7f76b19894fe3a9824a640cf1856ba7c828d5bd3201ede0da5d1c53a501bd1e7",
        "d31372305fd54f8d42cec1ebc76bf0ec4d47cf36cb4ece658bca08195687748e",
        "d8daa29b32a9fd27d932047e055286f5a78522d8d7b0cec5eb0f7abddfe706c2"
    ]
    private static let workspaceCatalogReadManifest = "aad7ddf920dc64b02b916166e829d9638fca11b585cd0cb9157bc49a0f09e0d9"
    #else
    private static let workspaceMaterialManifestPins: Set<String> = []
    private static let workspaceWallMaterialManifestPins: Set<String> = []
    #endif
    public nonisolated let workspaceMaterialRuntimeQualified: Bool
    public nonisolated let workspaceWallMaterialRuntimeQualified: Bool
    public nonisolated let workspaceMaterialMultimapRuntimeQualified: Bool
    private let workspaceCatalogReadRuntimeQualified: Bool
    // Add the paired manifest only after the native 036 owner path is qualified.
    #if DEBUG
    private static let workspaceFramePreparationManifestPin =
        "1c1f3cbddae02e2c0a1053da99362f0fc110558aa5b5bd4f00cded2eec948a63"
    private static let workspaceFurnishingManifestPins: Set<String> = [
        "41bda4a70ab5fd98be5d8f1fbbfa996a13acf2c3c00b81b9787b9992b11665ca",
        "a70e062ea7f1d0aa799e4dd924cfe6043bde06ffe11960e2967e60c0ab8285be",
        "df6efc23ea2d9aab790fc25fab9833db9f5b48b3cb0c5417a1bd7c5ef609ac2a",
        "c42e9657015695601ffb0c4ea493ae9ae6df9c954fce032db3212a1b20d309ee",
        "2645f013b8dcef5bb33f138dc0fac9789bbb508306cca722112f222a7476e871",
        "bdfc8202d851f9f8983440b9475da3fc3ddc6ee1f0bf4cf2c0d4bf1995dde338",
        "ebbf0aeabf013f5071151580495c9c7e5ff6812cbd995769b5e347e01ae92c0b",
        "7f76b19894fe3a9824a640cf1856ba7c828d5bd3201ede0da5d1c53a501bd1e7",
        "d31372305fd54f8d42cec1ebc76bf0ec4d47cf36cb4ece658bca08195687748e",
        "1bfd19cd28329a63e2f81527de380e65c3417f1242cdfa243b92cf87f0315fb4"
    ]
    private static let workspaceInfoStandPreparationManifestPin =
        "cfc795c35628e15a9f91b71dcca0587023a0b249b2984a2615973b72bc6ed32f"
    #else
    private static let workspaceFurnishingManifestPins: Set<String> = []
    #endif
    public nonisolated let hayesOriginalRuntimeQualified: Bool
    public nonisolated let workspaceFurnishingRuntimeQualified: Bool
    public nonisolated let workspaceFramePreparationRuntimeQualified: Bool
    public nonisolated let workspaceInfoStandPreparationRuntimeQualified: Bool
    public nonisolated let workspacePortalFinishRuntimeQualified: Bool
    private var nativeSession = false
    private var session: AuthoringSession?
    private var localRendererCredentials: LocalAuthoringSession?
    private var generation: UInt64 = 0
    private var authenticationBusy = false
    private var activeRequests = 0
    private struct BoundedExportIntent: Sendable {
        let requestId: String
        let exhibitionId: String
        let etag: String
        let generation: UInt64
    }
    private var uncertainBoundedExport: BoundedExportIntent?
    private var boundedExportBusy = false
    private var boundedCompletionObservation: (intent: BoundedExportIntent, elapsedMilliseconds: Int)?

    public init(port: UInt16, tenantId: String, nativeRuntimeManifestSHA256: String? = nil) throws {
        try self.init(port: port, tenantId: tenantId, nativeRuntimeManifestSHA256: nativeRuntimeManifestSHA256,
                      protocolClasses: nil)
    }

    init(port: UInt16, tenantId: String, nativeRuntimeManifestSHA256: String? = nil, protocolClasses: [AnyClass]?) throws {
        guard port >= 1024, let id = UUID(uuidString: tenantId) else { throw AuthoringFailure("LOCAL_SCOPE_INVALID") }
        base = URL(string: "http://127.0.0.1:\(port)")!
        tenant = id.uuidString.lowercased()
        admitsICCJPEG = NativeJPEGImportRuntime.supportsICC(manifestSHA256: nativeRuntimeManifestSHA256, ready: true)
        admitsSameOwnerArtworkReplacement = NativeJPEGImportRuntime.supportsSameOwnerArtworkReplacement(
            manifestSHA256: nativeRuntimeManifestSHA256, ready: true
        )
        self.nativeRuntimeManifestSHA256 = nativeRuntimeManifestSHA256
        let manifest = nativeRuntimeManifestSHA256 ?? ""
        largeModelRuntimeQualified = Self.supportsLargeModelRuntime(manifest: manifest)
        #if DEBUG
        hayesOriginalRuntimeQualified = NativeHayesOriginalIntent.supports(manifest: manifest)
        productImageRuntimeQualified = Self.supportsProductImageRuntime(manifest: manifest)
        let portalQualified = manifest == Self.workspacePortalFinishManifestPin
            || manifest == Self.portalHayesRuntimeManifestPin
            || manifest == Self.sceneRuntimeManifestPin
            || manifest == Self.thumbnailFreshnessRuntimeManifestPin
            || manifest == Self.completeStaticRuntimeManifestPin
            || manifest == Self.fixtureAuthoringRuntimeManifestPin
            || manifest == Self.default17RuntimeManifestPin
            || manifest == Self.furnishingThumbnail050RuntimeManifestPin
            || Self.supportsSavedHeadAuthoringRuntime(manifest: manifest)
            || Self.supportsCorrectedCurrentImageThumbnailRuntime(manifest: manifest)
            || Self.supportsCombinedThumbnailRuntime(manifest: manifest)
            || Self.requiredModelPreparationManifestPins.contains(manifest)
            || admitsSameOwnerArtworkReplacement || hayesOriginalRuntimeQualified
        let multimapQualified = portalQualified || Self.workspaceMaterialMultimapManifestPins.contains(manifest)
        #else
        hayesOriginalRuntimeQualified = false
        productImageRuntimeQualified = false
        let portalQualified = false
        let multimapQualified = false
        #endif
        let wallQualified = multimapQualified || Self.workspaceWallMaterialManifestPins.contains(manifest)
        workspaceMaterialMultimapRuntimeQualified = multimapQualified
        workspaceWallMaterialRuntimeQualified = wallQualified
        workspaceMaterialRuntimeQualified = wallQualified || productImageRuntimeQualified || Self.workspaceMaterialManifestPins.contains(manifest)
        #if DEBUG
        let framePreparationQualified = manifest == Self.workspaceFramePreparationManifestPin
        workspaceCatalogReadRuntimeQualified = manifest == Self.workspaceCatalogReadManifest
        #else
        let framePreparationQualified = false
        workspaceCatalogReadRuntimeQualified = false
        #endif
        workspaceFramePreparationRuntimeQualified = framePreparationQualified
        workspaceInfoStandPreparationRuntimeQualified = Self.supportsInfoStandPreparationRuntime(manifest: manifest)
        let partialWallPortal = Self.supportsOrdinaryPartialWallPortal(manifest: manifest)
        workspacePortalFinishRuntimeQualified = portalQualified || partialWallPortal || Self.supportsSelectedArtworkThumbnailRuntime(manifest: manifest)
            || Self.supportsStraightMiterFrameRuntime(manifest: manifest)
        workspaceFurnishingRuntimeQualified = portalQualified || framePreparationQualified || partialWallPortal
            || Self.supportsDefault119CleanFurnishingRuntime(manifest: manifest)
            || Self.supportsStraightMiterFrameRuntime(manifest: manifest)
            || workspaceInfoStandPreparationRuntimeQualified || Self.workspaceFurnishingManifestPins.contains(manifest)
            || Self.supportsBenchBaseColorPreparationRuntime(manifest: manifest)
            || Self.supportsOrdinaryNativePublicationRuntime(manifest: manifest)
            || Self.supportsDefaultSeatRuntime(manifest: manifest)
            || Self.supportsCarriedRestoreBenchRuntime(manifest: manifest) || Self.supportsWalkingCollisionRuntime(manifest: manifest)
        let configuration = URLSessionConfiguration.ephemeral
        if let protocolClasses { configuration.protocolClasses = protocolClasses }
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 120 // OEX validates approved asset bytes before returning. Per-request JSON timeout stays15s.
        configuration.connectionProxyDictionary = [:]
        transport = URLSession(configuration: configuration, delegate: LocalRedirectBlocker(), delegateQueue: nil)
    }
    deinit { transport.invalidateAndCancel() }
    private func clear() {
        localRendererCredentials = nil
        session = nil
        nativeSession = false
        for cookie in transport.configuration.httpCookieStorage?.cookies ?? [] { transport.configuration.httpCookieStorage?.deleteCookie(cookie) }
    }
    private func identifier(_ value: String) throws -> String {
        guard let id = UUID(uuidString: value) else { throw AuthoringFailure("IDENTIFIER_INVALID") }
        return id.uuidString.lowercased()
    }
    private func encoded<T: Encodable>(_ body: T) throws -> Data { try JSONEncoder().encode(body) }
    private enum CatalogThumbnailStage: String {
        case selectionRead = "selection-get"
        case selectionImage = "selection-image-get"
        case artworkRead = "artwork-get"
        case selectionWrite = "selection-post"

        enum Event: String {
            case localAuthRequired = "local-auth-required"
            case request
        }

        func record(_ event: Event) { record(event.rawValue) }

        func recordResponse(_ status: Int, code: String? = nil) {
            #if DEBUG
            let statuses = [200, 201, 400, 401, 403, 404, 409, 412, 413, 415, 422, 429, 500, 502, 503, 504]
            let codes = ["AUTH_REQUIRED", "CSRF_REJECTED", "FORBIDDEN", "INVALID_INPUT", "REVISION_CONFLICT",
                         "APPROVAL_INVALID", "RIGHTS_DENIED", "ASSET_INTEGRITY", "SELECTION_CONFLICT", "REQUEST_CONFLICT",
                         "ARTWORK_THUMBNAIL_INVALID", "NATIVE_OWNER_UNAVAILABLE", "RENDERED_PREVIEW_UNAVAILABLE",
                         "STORAGE_UNAVAILABLE", "VALIDATION_UNAVAILABLE", "BODY_TOO_LARGE", "UNSUPPORTED_MEDIA_TYPE",
                         "INTERNAL_ERROR", "REQUEST_FAILED"]
            let safeStatus = statuses.contains(status) ? String(status) : "other"
            let safeCode = code.map { codes.contains($0) ? $0 : "other" } ?? "none"
            record("response status=\(safeStatus) code=\(safeCode)")
            #endif
        }

        func recordTransportFailure(_ error: Error) {
            #if DEBUG
            let failure: String
            switch (error as? URLError)?.code {
            case .timedOut: failure = "timed-out"
            case .cannotConnectToHost: failure = "cannot-connect"
            case .networkConnectionLost: failure = "connection-lost"
            case .badServerResponse, .cannotParseResponse: failure = "invalid-response"
            case .cannotDecodeContentData: failure = "invalid-content"
            case .cancelled: failure = "cancelled"
            default: failure = "other"
            }
            record("transport failure=\(failure)")
            #endif
        }

        private func record(_ event: String) {
            #if DEBUG
            guard Bundle.main.bundleIdentifier == "org.exhibitos.manager.validation" else { return }
            let log = Logger(subsystem: "org.exhibitos.manager.validation", category: "catalog-thumbnail")
            log.notice("Catalog thumbnail stage=\(rawValue, privacy: .public) event=\(event, privacy: .public)")
            #endif
        }
    }

    private func request<T: Decodable & Sendable>(_ path: String, method: String = "GET", body: Data? = nil, bodyFile: URL? = nil, bodyLength: Int? = nil, authenticated: Bool = true, contentType: String = "application/json", ifMatch: String? = nil, chunkSHA256: String? = nil, publicationProfile: String? = nil, timeout: TimeInterval = 15, catalogThumbnail: (stage: CatalogThumbnailStage, scope: CatalogThumbnailAuthority)? = nil, expectedResponseETag: String? = nil, requiresNativeReadCSRF: Bool = false, gpuApprovalFence: (generation: UInt64, authority: NativeGPUPreviewApprovalAuthority)? = nil,
        trackSpotAimProposal: Bool = false, doorPairEditProposal: Bool = false) async throws -> T {
        guard !(authenticated && authenticationBusy && path != "/api/v1/auth/logout") else { throw AuthoringFailure("AUTH_BUSY") }
        activeRequests += 1
        defer { activeRequests -= 1 }
        let current = generation
        if authenticated && session == nil { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        guard let url = URL(string: path, relativeTo: base)?.absoluteURL, url.host == "127.0.0.1", url.port == base.port, url.scheme == "http", url.user == nil, url.password == nil else { throw AuthoringFailure("LOCAL_SCOPE_INVALID") }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method; request.httpBody = body
        if let publicationProfile {
            guard session?.nativePublicationProfile == "bounded-local-v1",
                  publicationProfile == "bounded-local-v1"
                    || (publicationProfile == "native-original-v1" && nativeSession && method == "POST") else {
                throw AuthoringFailure("PUBLICATION_STAGE_UNAVAILABLE")
            }
            request.setValue(publicationProfile, forHTTPHeaderField: "X-ExhibitOS-Publication-Profile")
        }
        if let bodyFile {
            guard body == nil, let bodyLength, bodyLength > 0, let stream = InputStream(url: bodyFile) else { throw AuthoringFailure("OEX_IMPORT_INVALID") }
            request.httpBodyStream = stream
            request.setValue(String(bodyLength), forHTTPHeaderField: "Content-Length")
        }
        if let ifMatch {
            guard ifMatch.range(of: #"^"studio-r[1-9][0-9]*-[a-f0-9]{64}"$"#, options: .regularExpression) != nil else { throw AuthoringFailure("ETAG_INVALID") }
            request.setValue(ifMatch, forHTTPHeaderField: "If-Match")
        }
        if let chunkSHA256 {
            guard method == "PUT", contentType == "application/octet-stream", body != nil,
                  chunkSHA256.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else { throw AuthoringFailure("OEX_IMPORT_INVALID") }
            request.setValue(chunkSHA256, forHTTPHeaderField: "x-exhibitos-chunk-sha256")
        }
        request.setValue(base.absoluteString, forHTTPHeaderField: "Origin")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil || bodyFile != nil { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        if method != "GET" || requiresNativeReadCSRF, authenticated, let session { request.setValue(session.csrfToken, forHTTPHeaderField: "x-csrf-token") }
        if let catalogThumbnail {
            guard catalogThumbnail.scope.isCurrent else { throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE") }
            catalogThumbnail.stage.record(.request)
        }
        let bytes: URLSession.AsyncBytes
        let response: URLResponse
        if let fence = gpuApprovalFence {
            guard method == "POST", generation == fence.generation, admitsGPUModelPreparation,
                  fence.authority.beginDispatch() else { throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED") }
        }
        do { (bytes, response) = try await transport.bytes(for: request) }
        catch {
            catalogThumbnail?.stage.recordTransportFailure(error)
            throw error
        }
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse, http.url == url else {
            catalogThumbnail?.stage.recordTransportFailure(URLError(.badServerResponse))
            throw AuthoringFailure("RESPONSE_INVALID")
        }
        var data = Data()
        do {
            for try await byte in bytes {
                try Task.checkCancellation()
                guard data.count < 2 * 1024 * 1024 else { throw AuthoringFailure("RESPONSE_LIMIT") }
                data.append(byte)
            }
        } catch {
            catalogThumbnail?.stage.recordTransportFailure(error)
            throw error
        }
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard (200..<300).contains(http.statusCode) else {
            let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data)
            let code = envelope?.code ?? "REQUEST_FAILED"
            catalogThumbnail?.stage.recordResponse(http.statusCode, code: code)
            if http.statusCode == 401 { generation &+= 1; clear() }
            let diagnostic = trackSpotAimProposal && http.statusCode == 422 && code == "AUTHORING_PROPOSAL_INVALID"
                ? NativeTrackSpotAimDiagnostic.parse((try? JSONDecoder().decode(TrackSpotAimErrorMessage.self, from: data))?.message) : nil
            let doorPairViolation = doorPairEditProposal && http.statusCode == 422 && code == "DOOR_PAIR_EDIT_INVALID"
                ? (try? JSONDecoder().decode(DoorPairErrorEnvelope.self, from: data))?.doorPairViolation : nil
            throw AuthoringFailure(AuthoringFailure.safeCode(code) ? code : "REQUEST_FAILED", status: http.statusCode,
                                   role: envelope?.role, field: envelope?.field, trackSpotAimDiagnostic: diagnostic,
                                   doorPairViolation: doorPairViolation)
        }
        catalogThumbnail?.stage.recordResponse(http.statusCode)
        if let expectedResponseETag, http.value(forHTTPHeaderField: "ETag") != expectedResponseETag {
            throw AuthoringFailure("ETAG_INVALID")
        }
        let result = try JSONDecoder().decode(T.self, from: data)
        if let studio = result as? NativeStudioResponse {
            guard studio.revision > 0, studio.revision <= 2_147_483_647,
                  studio.etag.range(of: #"^"studio-r[1-9][0-9]*-[a-f0-9]{64}"$"#, options: .regularExpression) != nil,
                  studio.etag.hasPrefix("\"studio-r\(studio.revision)-"), http.value(forHTTPHeaderField: "ETag") == studio.etag else { throw AuthoringFailure("ETAG_INVALID") }
        }
        if let editing = result as? NativeReusableEditingDraft {
            guard http.value(forHTTPHeaderField: "ETag") == editing.etag else { throw AuthoringFailure("ETAG_INVALID") }
        }
        return result
    }
    public func furnishings() async throws -> Bool {
        let value: DocumentValue = try await request("/api/v1/tenants/\(tenant)/studio/furnishings")
        return try FurnishingCatalog.checkedCatalog(value)
    }
    public func sharedFurnishings() async throws -> [DocumentValue] {
        let value: DocumentValue = try await request("/api/v1/tenants/\(tenant)/studio/furnishings")
        return try SharedFurnishingCatalog.checkedCatalog(value, articulated: admitsNativeTrackSpotAim)
    }
    public func surfaceMaterials() async throws -> NativeSurfaceMaterialCatalog {
        let value: DocumentValue = try await request("/api/v1/tenants/\(tenant)/studio/materials")
        return try NativeSurfaceMaterialCatalog(value: value, tenantId: tenant)
    }
    public func privateFloorCatalog() async throws -> NativePrivateFloorCatalog {
        let value: DocumentValue = try await request(studioPrefix + "/materials/private-floor")
        return try NativePrivateFloorCatalog(value: value, tenantId: tenant, admitsActiveRelease: admitsFloorCatalogueUpdate)
    }
    public func connect(_ credentials: LocalAuthoringSession) async throws -> AuthoringSession {
        guard !authenticationBusy, activeRequests == 0 else { throw AuthoringFailure("AUTH_BUSY") }
        guard credentials.tenantId.lowercased() == tenant, credentials.origin == base.absoluteString,
              UUID(uuidString: credentials.principalId) != nil,
              credentials.token.range(of: "^[A-Za-z0-9_-]{43}$", options: .regularExpression) != nil else { throw AuthoringFailure("LOCAL_SCOPE_INVALID") }
        authenticationBusy = true
        generation &+= 1; clear()
        defer { authenticationBusy = false; if session == nil { clear() } }
        guard let cookie = HTTPCookie(properties: [.domain: "127.0.0.1", .path: "/", .name: "exhibitos_local_session", .value: credentials.token, .discard: "TRUE"]) else { throw AuthoringFailure("LOCAL_SESSION_INVALID") }
        transport.configuration.httpCookieStorage?.setCookies([cookie], for: base, mainDocumentURL: base)
        var value: AuthoringSession = try await request("/api/v1/auth/session", authenticated: false)
        guard value.tenantId.lowercased() == tenant, value.userId.lowercased() == credentials.principalId.lowercased(), !value.csrfToken.isEmpty else { clear(); throw AuthoringFailure("ACCOUNT_BINDING_MISMATCH") }
        // Release admission comes from the bundled helper after owner binding.
        // The HTTP session must separately advertise the live image capability.
        let qualified = nativeRuntimeManifestSHA256.map {
            Self.supportsFreshImageRuntime(manifest: $0)
                || (nativeImportDigest($0) && credentials.freshImageReleaseManifestSHA256 == $0)
        } == true
        if !qualified {
            value.nativeFreshImagePreparationProfile = nil
        }
        session = value
        nativeSession = true
        localRendererCredentials = credentials
        return value
    }
    /// Recheck the existing cookie-bound session without minting credentials
    /// or clearing a live selected import's authority.
    public func verifyRetainedSession(_ expected: AuthoringSession) async throws -> AuthoringSession {
        guard let original = session, original.userId == expected.userId, original.tenantId == expected.tenantId,
              original.role == expected.role, original.csrfToken == expected.csrfToken, original.expiresAt == expected.expiresAt else {
            throw AuthoringFailure("ACCOUNT_BINDING_MISMATCH")
        }
        var current: AuthoringSession = try await request("/api/v1/auth/session")
        guard let held = session, held.userId == original.userId, held.tenantId == original.tenantId,
              held.role == original.role, held.csrfToken == original.csrfToken, held.expiresAt == original.expiresAt,
              current.userId == original.userId, current.tenantId == original.tenantId,
              current.role == original.role, current.csrfToken == original.csrfToken, current.expiresAt == original.expiresAt,
              current.nativeRenderedArtworkThumbnailProfile == original.nativeRenderedArtworkThumbnailProfile else {
            throw AuthoringFailure("ACCOUNT_BINDING_MISMATCH")
        }
        if original.nativeFreshImagePreparationProfile == nil {
            current.nativeFreshImagePreparationProfile = nil
        }
        return current
    }
    public func login(subject: String, password: String) async throws -> AuthoringSession {
        guard !authenticationBusy, activeRequests == 0 else { throw AuthoringFailure("AUTH_BUSY") }
        authenticationBusy = true
        defer { authenticationBusy = false; if session == nil { clear() } }
        generation &+= 1; clear()
        struct Login: Encodable { let subject: String; let password: String; let tenantId: String }
        struct Accepted: Decodable, Sendable { let authenticated: Bool }
        let accepted: Accepted = try await request("/api/v1/auth/login", method: "POST", body: encoded(Login(subject: subject, password: password, tenantId: tenant)), authenticated: false)
        guard accepted.authenticated else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        var value: AuthoringSession = try await request("/api/v1/auth/session", authenticated: false)
        guard value.tenantId.lowercased() == tenant, UUID(uuidString: value.userId) != nil, !value.csrfToken.isEmpty else { clear(); throw AuthoringFailure("ACCOUNT_BINDING_MISMATCH") }
        value.nativeFreshImagePreparationProfile = nil
        session = value
        return value
    }
    public func logout() async throws {
        guard !authenticationBusy, activeRequests == 0 else { throw AuthoringFailure("AUTH_BUSY") }
        authenticationBusy = true
        defer { authenticationBusy = false }
        struct Done: Decodable, Sendable { let loggedOut: Bool }
        defer { generation &+= 1; clear() }
        let _: Done = try await request("/api/v1/auth/logout", method: "POST", body: Data("{}".utf8))
    }
    private var prefix: String { "/api/v1/tenants/\(tenant)/cms" }
    public func artworks(query: String = "", cursor: String? = nil) async throws -> AuthoringPage<ArtworkSummary> {
        var components = URLComponents()
        components.path = prefix + "/artworks"
        components.queryItems = [URLQueryItem(name: "limit", value: "20"), URLQueryItem(name: "archived", value: "false"), URLQueryItem(name: "q", value: String(query.prefix(100)))]
        if let cursor { components.queryItems?.append(URLQueryItem(name: "cursor", value: try identifier(cursor))) }
        return try await request(components.string!)
    }
    public func artists() async throws -> AuthoringPage<NativeArtist> { try await request(prefix + "/artists?limit=50&archived=false") }
    public func artist(_ id: String) async throws -> NativeArtist { try await request(prefix + "/artists/" + identifier(id)) }
    public func artwork(_ id: String) async throws -> NativeArtwork { try await request(prefix + "/artworks/" + identifier(id)) }
    /// The operation-owned WK host shares this exact current API session.
    /// Calling the helper again would renew it and revoke the API cookie.
    func thumbnailRendererCredentials(for expected: AuthoringSession) throws -> LocalAuthoringSession {
        guard hasCatalogThumbnailAuthority(expected), let credentials = localRendererCredentials,
              credentials.tenantId.lowercased() == expected.tenantId.lowercased(),
              credentials.principalId.lowercased() == expected.userId.lowercased(),
              credentials.origin == base.absoluteString else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        return credentials
    }

    /// Furnishing cards use registered-workspace authority, independently of
    /// the rendered-artwork-thumbnail capability and its selection workflow.
    func furnishingThumbnailRendererCredentials(for expected: AuthoringSession) throws -> LocalAuthoringSession {
        guard hasFurnishingThumbnailAuthority(expected), let credentials = localRendererCredentials,
              credentials.tenantId.lowercased() == expected.tenantId.lowercased(),
              credentials.principalId.lowercased() == expected.userId.lowercased(),
              credentials.origin == base.absoluteString else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        return credentials
    }

    func hasFurnishingThumbnailAuthority(_ expected: AuthoringSession) -> Bool {
        guard admitsWorkspaceFurnishings, let session,
              session.advertisesWorkspaceFurnishingRoomVisual, expected.advertisesWorkspaceFurnishingRoomVisual else { return false }
        return session.userId == expected.userId && session.tenantId == expected.tenantId
            && session.role == expected.role && session.csrfToken == expected.csrfToken && session.expiresAt == expected.expiresAt
    }

    func endLocalAuthoringSession() {
        generation &+= 1
        clear()
    }

    public func hasCatalogThumbnailAuthority(_ expected: AuthoringSession) -> Bool {
        guard nativeSession, !authenticationBusy, let session,
              session.advertisesRenderedArtworkThumbnail, expected.advertisesRenderedArtworkThumbnail else { return false }
        return session.userId == expected.userId && session.tenantId == expected.tenantId
            && session.role == expected.role && session.csrfToken == expected.csrfToken && session.expiresAt == expected.expiresAt
    }

    private func requireCatalogThumbnailAuthority(_ expected: AuthoringSession, stage: CatalogThumbnailStage) throws {
        guard expected.advertisesRenderedArtworkThumbnail,
              session?.advertisesRenderedArtworkThumbnail == true else { throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE") }
        guard hasCatalogThumbnailAuthority(expected) else {
            stage.record(.localAuthRequired)
            throw AuthoringFailure("AUTH_REQUIRED", status: 401)
        }
    }

    public func artworkThumbnailSelectionVersion(artworkId: String, revision: Int, session: AuthoringSession,
                                                 authority: CatalogThumbnailAuthority) async throws -> Int {
        try await artworkThumbnailSelection(artworkId: artworkId, revision: revision, session: session, authority: authority).selectionVersion
    }
    public func artworkThumbnailSelection(artworkId: String, revision: Int, session: AuthoringSession,
                                         authority: CatalogThumbnailAuthority) async throws -> NativeArtworkThumbnailSelection {
        try requireCatalogThumbnailAuthority(session, stage: .selectionRead)
        guard (1...Int(Int32.max)).contains(revision) else { throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE") }
        let path = prefix + "/artworks/" + (try identifier(artworkId)) + "/thumbnail-selection?expectedRevision=\(revision)"
        let selection: NativeArtworkThumbnailSelection = try await request(path, catalogThumbnail: (.selectionRead, authority))
        guard (0..<Int(Int32.max)).contains(selection.selectionVersion),
              (selection.selectionVersion == 0) == (selection.bindingId == nil) else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        return selection
    }

    // Exact reviewed read-route tuple; the live session still requires current authority.
    // Existing rendered-display-preview-v1 sessions do not establish this endpoint.
    private nonisolated static let selectedArtworkThumbnailRuntimePin = "1b542833230e3f80c3850b09fb677cc119415a04b15e53c4904942eb76b5a238"
    public nonisolated static func supportsSelectedArtworkThumbnailRuntime(manifest: String?) -> Bool {
        #if DEBUG
        [selectedArtworkThumbnailRuntimePin,
         // Qualified area051 payload retains the existing selected-image/header contract.
         "a81d7ec85895c455dfeca5b67ecff5124eebb0dc43fbd703e7a9a34da164d98f"].contains(manifest ?? "")
            || supportsCombinedThumbnailRuntime(manifest: manifest ?? "")
        #else
        false
        #endif
    }
    public var admitsSelectedArtworkThumbnailRead: Bool {
        nativeSession && !authenticationBusy && session?.advertisesRenderedArtworkThumbnail == true
            && Self.supportsSelectedArtworkThumbnailRuntime(manifest: nativeRuntimeManifestSHA256)
    }

    /// Reads only the current selected image; a missing selection never renders or selects a candidate.
    public func selectedArtworkThumbnail(artworkId: String, revision: Int,
                                         selection: NativeArtworkThumbnailSelection, session expected: AuthoringSession,
                                         authority: CatalogThumbnailAuthority) async throws -> Data {
        guard admitsSelectedArtworkThumbnailRead else { throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE") }
        try requireCatalogThumbnailAuthority(expected, stage: .selectionImage)
        guard authority.isCurrent, let binding = selection.bindingId,
              (1...Int(Int32.max)).contains(revision), (1...Int(Int32.max)).contains(selection.selectionVersion) else {
            throw AuthoringFailure("CATALOG_PREVIEW_INVALID")
        }
        let held = generation
        let bindingId = binding.uuidString.lowercased()
        let path = prefix + "/artworks/" + (try identifier(artworkId)) + "/thumbnail-selection/" + bindingId
            + "/image?expectedRevision=\(revision)&expectedSelectionVersion=\(selection.selectionVersion)"
        guard let url = URL(string: path, relativeTo: base)?.absoluteURL else { throw AuthoringFailure("LOCAL_SCOPE_INVALID") }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("image/png", forHTTPHeaderField: "Accept")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        request.setValue(base.absoluteString, forHTTPHeaderField: "Origin")
        request.setValue(expected.csrfToken, forHTTPHeaderField: "x-csrf-token")
        activeRequests += 1
        defer { activeRequests -= 1 }
        let (bytes, response) = try await transport.bytes(for: request)
        defer { bytes.task.cancel() }
        func current() throws {
            guard held == generation else { throw AuthoringFailure("ACCOUNT_CHANGED") }
            guard authority.isCurrent else { throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE") }
            try requireCatalogThumbnailAuthority(expected, stage: .selectionImage)
        }
        try current()
        guard let http = response as? HTTPURLResponse, http.url == url else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        let success = http.statusCode == 200
        if success {
            try SelectedArtworkThumbnailPNG.validateHeaders(http, revision: revision, selection: selection)
        }
        let limit = success ? 512 * 1024 : 4096
        var data = Data()
        try await withTaskCancellationHandler {
            for try await byte in bytes {
                try Task.checkCancellation()
                guard data.count < limit else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
                data.append(byte)
            }
        } onCancel: { bytes.task.cancel() }
        try current()
        guard success else {
            let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data)
            let code = envelope?.code ?? "REQUEST_FAILED"
            if http.statusCode == 401 { generation &+= 1; clear() }
            throw AuthoringFailure(AuthoringFailure.safeCode(code) ? code : "REQUEST_FAILED", status: http.statusCode)
        }
        try SelectedArtworkThumbnailPNG.validate(data, response: http)
        return data
    }

    @discardableResult
    public func saveRenderedArtworkThumbnail(_ rendered: ViewportRenderedThumbnail, requestId: UUID,
                                             expectedSelectionVersion: Int, session: AuthoringSession,
                                             authority: CatalogThumbnailAuthority) async throws -> NativeRenderedArtworkThumbnailSelectionReceipt {
        try requireCatalogThumbnailAuthority(session, stage: .artworkRead)
        guard (0..<Int(Int32.max)).contains(expectedSelectionVersion) else {
            throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE")
        }
        let current = generation
        let artwork: NativeArtwork = try await request(prefix + "/artworks/" + identifier(rendered.artworkId),
                                                        catalogThumbnail: (.artworkRead, authority))
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard artwork.id == rendered.artworkId, !artwork.archived, artwork.revision == rendered.revision,
              artwork.approvedRevision == rendered.revision, artwork.approvedAssetId == rendered.sourceAssetId,
              artwork.assets.contains(where: { $0.id == rendered.sourceAssetId && $0.sha256 == rendered.sourceSha256
                  && $0.mime == "model/gltf-binary" && $0.state == "approved" }) else {
            throw AuthoringFailure("REVISION_CONFLICT", status: 409)
        }
        let payload = DocumentValue.object([
            "kind": .string("rendered-display-preview-v1"), "requestId": .string(requestId.uuidString.lowercased()),
            "expectedRevision": .integer(Int64(rendered.revision)), "expectedSelectionVersion": .integer(Int64(expectedSelectionVersion)),
            "sourceAssetId": .string(rendered.sourceAssetId), "sourceSha256": .string(rendered.sourceSha256),
            "displaySha256": .string(rendered.displaySha256), "pngSha256": .string(rendered.pngSha256),
            "pngBase64": .string(rendered.pngData.base64EncodedString()), "view": .object(["kind": .string("default")])
        ])
        try requireCatalogThumbnailAuthority(session, stage: .selectionWrite)
        let receipt: NativeRenderedArtworkThumbnailSelectionReceipt = try await request(prefix + "/artworks/" + (try identifier(rendered.artworkId)) + "/thumbnail-selection",
                                                 method: "POST", body: encoded(payload), catalogThumbnail: (.selectionWrite, authority))
        guard receipt.selected else { throw AuthoringFailure("SELECTION_CONFLICT", status: 409) }
        guard receipt.selectionVersion == expectedSelectionVersion + 1, receipt.thumbnailSha256 == rendered.pngSha256,
              receipt.thumbnailAssetId.uuidString.lowercased() != rendered.sourceAssetId.lowercased() else {
            throw AuthoringFailure("CATALOG_PREVIEW_INVALID")
        }
        return receipt
    }

    /// Populated only from the independently qualified immutable producer handoff.
    /// Older model/product-image session profiles never imply this additive route.
    static let ownerLocalOriginalRuntime = "8282013c72f052aa7eb02df120c13c2a21464343eccf36fadaac567c763b6d4b"

    nonisolated static func supportsOwnerLocalOriginalRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == ownerLocalOriginalRuntime
        #else
        false
        #endif
    }

    static let r285RoomFillExitRuntime = "01f15b2976a65500d857d90221eb1117a5d8d871b14ebee095a3fe4e51e243d3"

    nonisolated static func supportsR285RoomFillExitRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == r285RoomFillExitRuntime
        #else
        false
        #endif
    }

    static let r285SupplementalFillRuntime = "d9f6050ec49d084386f5902dad27faaeabce3c51f2c2f4de3b8b15f5ea4641bd"

    nonisolated static func supportsR285SupplementalFillRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == r285SupplementalFillRuntime
        #else
        false
        #endif
    }

    var admitsRoomSupplementalCeilingFill: Bool {
        nativeSession && !authenticationBusy
            && (Self.supportsR285SupplementalFillRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285InitialProductImageRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285ClosingArticulationRuntime(manifest: nativeRuntimeManifestSHA256))
            && session?.nativeSceneAuthoringProposalProfile == "saved-head-scene-v1"
            && session?.advertisesRoomSupplementalCeilingFill == true
    }

    static let r285InitialProductImageRuntime = "c03fb747a8c77f0e99f15bdf53cfa1c995ec3a6da51ec94b796da089f102ddf5"

    nonisolated static func supportsR285InitialProductImageRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == r285InitialProductImageRuntime
        #else
        false
        #endif
    }

    static let r285ClosingArticulationRuntime = "414ab1ba84cf3614afc956f15036b0e258755a6ce26ba8d3d1966dc66287035b"

    nonisolated static func supportsR285ClosingArticulationRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == r285ClosingArticulationRuntime
        #else
        false
        #endif
    }

    static let r285SettledHayesRuntime = "d24e9f2116ef621f3520cfd1b181b1fcce819d1d67ac85df210360c75c42083f"

    static let r285GreekThumbnailTraceRuntime = "c564d2babb40d15a98ac5beacc613923fb5bef535f790fc518eb6173d924eeff"
    static let r285GreekThumbnailTraceAbortRuntime = "543a53076964d4aac417dad5c56615e04bbe31e222f9c6d0e59d19173b2279da"
    static let r285GreekThumbnailPreviewOverlapRuntime = "9654109e975499f1d95457fed58bb80dbc1079c3febed82eaa1117811120080a"
    static let r285NativeDetailContextRuntime = "e2a219503b653a1995df732229c1ec9263d1f9f2abe9c0cf26ca727ea3a99f01"
    static let r285DetailDiagnosticsRuntime = "849dc7f88a1a47caaa3c218db69cae295f6dba5d3f3db53615062829c7537a4d"
    static let r285FinishedHayesOriginalRuntime = "62d07baaee48e74c77b2b391484df57024479bf6d2b902ad57b49fcba37f9345"
    static let r285FrameFitV11Runtime = "eb32dbb047ae2ca764d83e4d1d6c7fa4921f3f42f4b0af211ddc63f1ac332269"
    static let r285FrameV11Runtime = "1dbf08d3b1122015cea14aefc7e50f05f59eccb559632726654a2de2d5d692dd"

    nonisolated static func supportsR285FrameV11Runtime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        [r285FrameV11Runtime, r285FrameFitV11Runtime, r285FinishedHayesOriginalRuntime, r285DetailDiagnosticsRuntime, r285NativeDetailContextRuntime, "66c6bc51aae3d41bead2dad08b8375178977a8f8c798df6e8cd95cda38f00874"].contains(manifest)
        #else
        false
        #endif
    }

    static let r285GreekThumbnailAllowanceRuntime = "cf3a687a7495ad8a08a4c37fcbf56c5b7f9a54977876d14a777e1b583c5b69c2"
    static let r285GreekThumbnailV2Runtime = "d8922986b59f04227936a391c22a72cc689a35042e590b903482385395b73ae0"
    static let r285BenchAfterTerminalRuntime = "927367b6d36432b9c82eeb1f45b058b00d61a34f3ede8244f16f2a8d007ec132"
    static let r285GreekThumbnailOutcomeRuntime = "7ddbfcc82c277e4d4edf35fa1e6d18397a004c036cdf856dceba702d66807a66"

    nonisolated static func supportsR285SettledHayesRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        [r285SettledHayesRuntime, r285GreekThumbnailOutcomeRuntime, r285BenchAfterTerminalRuntime,
         r285GreekThumbnailV2Runtime, r285GreekThumbnailTraceRuntime,
         r285GreekThumbnailTraceAbortRuntime, r285GreekThumbnailPreviewOverlapRuntime, r285GreekThumbnailAllowanceRuntime, r285FrameV11Runtime, r285FrameFitV11Runtime, r285FinishedHayesOriginalRuntime, r285DetailDiagnosticsRuntime, r285NativeDetailContextRuntime, "66c6bc51aae3d41bead2dad08b8375178977a8f8c798df6e8cd95cda38f00874"].contains(manifest)
        #else
        false
        #endif
    }

    public nonisolated static func supportsCatalog057InitialProductImageRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == "cd821e1710d12ff5342431e537fde7b576426dfc1d3361ea004175ab51bc8899"
        #else
        false
        #endif
    }

    public var admitsInitialProductImagePreparation: Bool {
        nativeSession && !authenticationBusy
            && (Self.supportsR285InitialProductImageRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285ClosingArticulationRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285SettledHayesRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsCatalog057InitialProductImageRuntime(manifest: nativeRuntimeManifestSHA256))
            && session?.nativeInitialProductImagePreparationProfile == NativeProductImagePreparationIntent.profileID
    }

    func admitsProductImageIntent(_ intent: NativeProductImagePreparationIntent) -> Bool {
        if intent.isInitialProductImage { return admitsInitialProductImagePreparation }
        return intent.isFresh ? admitsFreshImagePreparation : admitsProductImagePreparation
    }

    nonisolated static func supportsCombinedThumbnailRuntime(manifest: String) -> Bool {
        #if DEBUG
        ["84a7e2f4a59f97b8e71c13b2c0cd6938121437be2113522f4bda306d5d753975",
         "7e4baad682f01ae4896b051aa24b7fc93cc971fb57d85e689e570c5a808ca902",
         "ce4d4446197c9e1c15f54cd2409517334cd8a90339da510b379d9d0b0affbb41",
         "76200d7f27776a9e0060c1f071cc66deeffe5de271d92a02ef4048c56493bdbd",
         "979489bc659e068e5cd4a24df36f500ca02e65c96c041cd2e9d88af127cb8c4c",
         "f27857e0acce017f8e9594b9b5cb6cba3a1fd9d12168cc000af8efa762f25f26",
         "4931d9d9819541a93eec26f8b0e6b49b91138fee6f324eb3577d862d23042156",
         "abe21aec0226f969d9d22bb297b17f402d7e6d0688f5a600c57088973fb33d56",
         "ac4b4c214179eb74351d1786291d8cab53f5f7b290fca33a4d1090db43b373fd",
         "899c866846127b435794ecc4b07ea8e69328a2432450189ab31eb9b88a43cb59",
         "9d122f7fc6718601c5f7dea1b332dc744c604b6f71c11b32cf6f384c2d87cbc0",
         "9cc5b33143c6fc887e405f96952a8a96c4b17cde573ebf77bc77b8f72c55651b",
         "9e18823be762d34a2f272e0e26550ac6536fb9910b99c02c1a95db7ee3d5934c",
         "227b37233443c437d8efb768b8305df2a32142029cb04f5e42e437d357570d19",
         "42477130f6e4c5d8d0e1b73da61421aac42d67e6b3073c1780ae032d5f50b319",
         "d81ad0bcbf9a3b5776059693303aabb563b166b12e9728b3266b0b63415b23f8",
         "41e741a15bedf72750de1033c3afd462503fc5901100a1660caf14ce25a980a1",
         "290fdd125f157e6a7c4578490f33aa205b355772256f1e535e574ffbcb589354",
         "7af55e9ecddb2da8a76e5985fbb184e59150ca5b7c799a058cbc7d334bd48a29",
         "09eacf46cabcc7564d0ad9dee50bf5c40f398a69667d8886e9558d6db67fdbd1",
         ownerLocalOriginalRuntime,
         r285RoomFillExitRuntime,
         r285SupplementalFillRuntime,
         r285InitialProductImageRuntime,
         r285ClosingArticulationRuntime,
         r285SettledHayesRuntime,
         r285GreekThumbnailOutcomeRuntime, r285BenchAfterTerminalRuntime, r285GreekThumbnailV2Runtime, r285GreekThumbnailTraceRuntime,
         r285GreekThumbnailTraceAbortRuntime, r285GreekThumbnailPreviewOverlapRuntime, r285GreekThumbnailAllowanceRuntime, r285FrameV11Runtime, r285FrameFitV11Runtime, r285FinishedHayesOriginalRuntime, r285DetailDiagnosticsRuntime, r285NativeDetailContextRuntime, "66c6bc51aae3d41bead2dad08b8375178977a8f8c798df6e8cd95cda38f00874",
         "9e74b420d6c2d232294443d6db1e96a5e73828dfe164c7a74cec4e638999eb02",
         "25e23515bfb51b634c34410fd3806d8e0d94443cad3c8baf57fda3335a7e8aae"].contains(manifest)
        #else
        false
        #endif
    }

    nonisolated static func supportsCorrectedCurrentImageThumbnailRuntime(manifest: String) -> Bool {
        #if DEBUG
        ["73c0878ee50623114081cfb14cc6e2f4870727c3f399519ee67e6208342af822",
         "a81d7ec85895c455dfeca5b67ecff5124eebb0dc43fbd703e7a9a34da164d98f"].contains(manifest)
        #else
        false
        #endif
    }

    nonisolated static func supportsCurrentImageThumbnailRuntime(manifest: String?) -> Bool {
        let qualified: Set<String> = [
            // API a888494b / producer e662b20c; separately qualified thumbnail-only payload.
            "0f04520a8742f9774206d12c8a2b56da8ed2a4e07c095b3cb8ad3b3e988dd988",
            // Separately qualified Frame9 payload retains this exact producer.
            "74bd7aaa8500a4bd52240827b9c6a2da0e22b2757111bb57a3b05c969ea308be",
            // Corrected dedicated051 catalog; exact immutable producer handoff.
            "73c0878ee50623114081cfb14cc6e2f4870727c3f399519ee67e6208342af822",
            // Same051 catalog, current-only area-prefilter correction.
            "a81d7ec85895c455dfeca5b67ecff5124eebb0dc43fbd703e7a9a34da164d98f"
        ]
        return (manifest.map(qualified.contains) ?? false)
            || supportsCombinedThumbnailRuntime(manifest: manifest ?? "")
    }
    private func currentImageThumbnailArtwork(_ artworkId: String, revision: Int,
        in document: NativeDocumentState) async throws -> NativeArtwork {
        guard Self.supportsCurrentImageThumbnailRuntime(manifest: nativeRuntimeManifestSHA256),
              nativeSession, !authenticationBusy, let session,
              document.tenantId == tenant, document.principalId == session.userId,
              UUID(uuidString: document.workspaceId)?.uuidString.lowercased() == document.workspaceId,
              (1...Int(Int32.max)).contains(revision) else { throw AuthoringFailure("IMAGE_THUMBNAIL_PREPARATION_UNAVAILABLE") }
        _ = try await verifyRetainedSession(session)
        let artwork = try await self.artwork(artworkId)
        guard !artwork.archived, artwork.id == artworkId, artwork.revision == revision,
              artwork.approvedRevision == revision, let assetId = artwork.approvedAssetId,
              artwork.metadata?.rights.permissions.display == true,
              artwork.metadata?.rights.permissions.export == true,
              artwork.assets.contains(where: { $0.id == assetId && $0.state == "approved" && $0.mime == "image/png" }) else {
            throw AuthoringFailure("REVISION_CONFLICT", status: 409)
        }
        return artwork
    }
    /// Read the existing selection CAS version without rendering or changing a candidate.
    public func currentImageThumbnailSelection(artworkId: String, revision: Int,
        in document: NativeDocumentState) async throws -> NativeArtworkThumbnailSelection {
        let held = generation
        _ = try await currentImageThumbnailArtwork(artworkId, revision: revision, in: document)
        let selection: NativeArtworkThumbnailSelection = try await request(prefix + "/artworks/" + identifier(artworkId)
            + "/thumbnail-selection?expectedRevision=" + String(revision), requiresNativeReadCSRF: true)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard (0..<Int(Int32.max)).contains(selection.selectionVersion),
              (selection.selectionVersion == 0) == (selection.bindingId == nil) else {
            throw AuthoringFailure("CATALOG_PREVIEW_INVALID")
        }
        return selection
    }
    public func prepareCurrentImageThumbnail(artworkId: String, revision: Int, requestId: UUID,
        in document: NativeDocumentState) async throws -> NativeCurrentImageThumbnailJob {
        let held = generation
        let artwork = try await currentImageThumbnailArtwork(artworkId, revision: revision, in: document)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let body = try encoded(NativeCurrentImageThumbnailRequest(requestId: requestId.uuidString.lowercased(), expectedRevision: revision))
        let job: NativeCurrentImageThumbnailJob = try await request(prefix + "/artworks/" + identifier(artworkId) + "/image-thumbnail-preparations", method: "POST", body: body)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try job.check(artwork: artwork, workspaceId: document.workspaceId, principalId: document.principalId, jobId: job.id)
        return job
    }
    public func currentImageThumbnailStatus(artworkId: String, revision: Int, jobId: String,
        in document: NativeDocumentState) async throws -> NativeCurrentImageThumbnailJob {
        let held = generation
        let artwork = try await currentImageThumbnailArtwork(artworkId, revision: revision, in: document)
        let job: NativeCurrentImageThumbnailJob = try await request("/api/v1/tenants/" + tenant + "/imports/" + identifier(jobId))
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try job.check(artwork: artwork, workspaceId: document.workspaceId, principalId: document.principalId, jobId: jobId)
        return job
    }
    public func currentImageThumbnailAction(artworkId: String, revision: Int, jobId: String,
        action: NativeImportAction, in document: NativeDocumentState) async throws -> NativeCurrentImageThumbnailJob {
        let held = generation
        let current = try await currentImageThumbnailStatus(artworkId: artworkId, revision: revision, jobId: jobId, in: document)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard (action == .cancel && ["queued", "processing", "failed"].contains(current.state))
            || (action == .retry && current.state == "failed" && current.thumbnailPreparation.workerDrained) else {
            throw AuthoringFailure("IMPORT_DRAIN_PENDING")
        }
        let job: NativeCurrentImageThumbnailJob = try await request("/api/v1/tenants/" + tenant + "/imports/" + identifier(jobId) + "/" + action.rawValue,
            method: "POST", body: Data("{}".utf8))
        let artwork = try await currentImageThumbnailArtwork(artworkId, revision: revision, in: document)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try job.check(artwork: artwork, workspaceId: document.workspaceId, principalId: document.principalId, jobId: jobId)
        return job
    }
    public func reviewCurrentImageThumbnail(artworkId: String, revision: Int, jobId: String,
        in document: NativeDocumentState) async throws -> NativeCurrentImageThumbnailReview {
        let held = generation
        let job = try await currentImageThumbnailStatus(artworkId: artworkId, revision: revision, jobId: jobId, in: document)
        guard job.thumbnailPreparation.status == .ready, job.thumbnailPreparation.workerDrained,
              let receipt = job.thumbnailPreparation.serverReceipt else { throw AuthoringFailure("IMAGE_THUMBNAIL_NOT_READY") }
        let image = receipt.thumbnail
        let data = try await readPreviewBytes(path: "/api/v1/tenants/" + tenant + "/assets/" + identifier(image.assetId) + "/bytes",
            expectedBytes: image.bytes, sha256: image.sha256, mime: "application/octet-stream", invalidCode: "IMAGE_THUMBNAIL_INVALID", requireDigestHeader: false)
        try SelectedArtworkThumbnailPNG.validate(data, expectedSHA256: image.sha256, expectedBytes: image.bytes,
            expectedWidth: image.width, expectedHeight: image.height)
        let current = try await currentImageThumbnailStatus(artworkId: artworkId, revision: revision, jobId: jobId, in: document)
        guard generation == held, current.thumbnailPreparation.serverReceipt?.sha256 == receipt.sha256 else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return NativeCurrentImageThumbnailReview(job: current, png: data, generation: held, issuer: currentImageThumbnailReviewIssuer,
            workspaceId: document.workspaceId, principalId: document.principalId)
    }
    public func selectCurrentImageThumbnail(_ review: NativeCurrentImageThumbnailReview, requestId: UUID,
        expectedSelectionVersion: Int, in document: NativeDocumentState) async throws -> NativeCurrentImageThumbnailSelectionReceipt {
        guard review.issuer == currentImageThumbnailReviewIssuer, review.generation == generation, review.workspaceId == document.workspaceId,
              review.principalId == document.principalId, (0..<Int(Int32.max)).contains(expectedSelectionVersion),
              let receipt = review.job.thumbnailPreparation.serverReceipt else { throw AuthoringFailure("IMAGE_THUMBNAIL_REVIEW_STALE") }
        let current = try await currentImageThumbnailStatus(artworkId: receipt.artworkId, revision: receipt.artworkRevision,
            jobId: review.job.id, in: document)
        guard current.thumbnailPreparation.serverReceipt?.sha256 == receipt.sha256,
              let candidate = current.thumbnailPreparation.selectionCandidate else { throw AuthoringFailure("IMAGE_THUMBNAIL_REVIEW_STALE") }
        let path = prefix + "/artworks/" + (try identifier(receipt.artworkId)) + "/thumbnail-selection"
        let selection: NativeArtworkThumbnailSelection = try await request(path + "?expectedRevision=" + String(receipt.artworkRevision), requiresNativeReadCSRF: true)
        guard selection.selectionVersion == expectedSelectionVersion || selection.selectionVersion == expectedSelectionVersion + 1 else { throw AuthoringFailure("SELECTION_CONFLICT", status: 409) }
        var payload = try JSONDecoder().decode(DocumentValue.self, from: encoded(candidate))
        payload["requestId"] = .string(requestId.uuidString.lowercased())
        payload["expectedSelectionVersion"] = .integer(Int64(expectedSelectionVersion))
        guard generation == review.generation else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let result: NativeCurrentImageThumbnailSelectionReceipt = try await request(path, method: "POST", body: encoded(payload))
        guard generation == review.generation, result.selected, result.selectionVersion == expectedSelectionVersion + 1 else {
            throw AuthoringFailure("SELECTION_CONFLICT", status: 409)
        }
        let selected: NativeArtworkThumbnailSelection = try await request(path + "?expectedRevision=" + String(receipt.artworkRevision), requiresNativeReadCSRF: true)
        guard selected.selectionVersion == result.selectionVersion, selected.bindingId == result.id else {
            throw AuthoringFailure("SELECTION_CONFLICT", status: 409)
        }
        let selectedPNG = try await readPreviewBytes(path: path + "/" + result.id.uuidString.lowercased()
            + "/image",
            expectedBytes: receipt.thumbnail.bytes, sha256: receipt.thumbnail.sha256, mime: "image/png",
            invalidCode: "IMAGE_THUMBNAIL_INVALID", requireDigestHeader: true, requiresNativeReadCSRF: true,
            queryItems: [URLQueryItem(name: "expectedRevision", value: String(receipt.artworkRevision)),
                         URLQueryItem(name: "expectedSelectionVersion", value: String(result.selectionVersion))])
        try SelectedArtworkThumbnailPNG.validate(selectedPNG, expectedSHA256: receipt.thumbnail.sha256,
            expectedBytes: receipt.thumbnail.bytes, expectedWidth: receipt.thumbnail.width, expectedHeight: receipt.thumbnail.height)
        guard generation == review.generation else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return result
    }

    public func createArtist(name: String, bio: String) async throws -> NativeArtist {
        struct Input: Encodable { let name: String; let bio: String }
        return try await request(prefix + "/artists", method: "POST", body: encoded(Input(name: name, bio: bio)))
    }
    public func saveArtwork(id: String?, revision: Int?, artistId: String, metadata: ArtworkMetadata) async throws -> NativeArtwork {
        guard var fields = try JSONSerialization.jsonObject(with: encoded(metadata)) as? [String: Any] else { throw AuthoringFailure("METADATA_INVALID") }
        let path: String
        if let id, let revision {
            path = prefix + "/artworks/" + (try identifier(id)); fields["revision"] = revision
        } else if id == nil && revision == nil {
            path = prefix + "/artworks"; fields["artistId"] = try identifier(artistId)
        } else { throw AuthoringFailure("REVISION_REQUIRED") }
        return try await request(path, method: id == nil ? "POST" : "PATCH", body: JSONSerialization.data(withJSONObject: fields))
    }
    private var studioPrefix: String { "/api/v1/tenants/\(tenant)/studio" }
    public func exhibitions(query: String = "", cursor: String? = nil) async throws -> AuthoringPage<NativeExhibitionSummary> {
        var components = URLComponents(); components.path = studioPrefix + "/exhibitions"
        components.queryItems = [URLQueryItem(name: "limit", value: "20"), URLQueryItem(name: "q", value: String(query.prefix(100)))]
        if let cursor { components.queryItems?.append(URLQueryItem(name: "cursor", value: try identifier(cursor))) }
        return try await request(components.string!)
    }
    public func exhibition(_ id: String) async throws -> NativeStudioResponse {
        let value: NativeStudioResponse = try await request(studioPrefix + "/exhibitions/" + identifier(id))
        guard value.draft.id.lowercased() == id.lowercased() else { throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED") }
        return value
    }
    /// Opens only the explicitly compared ordinary server draft into isolated RAM.
    func openPrivateHost(exhibitionId: String, revision: Int, etag: String,
                         requestId: String, protecting current: NativeDocumentState) async throws -> NativePrivateHost {
        let held = generation
        guard nativeSession, !authenticationBusy, let session,
              current.tenantId == tenant, current.principalId == session.userId,
              exhibitionId != current.draft?.id, revision > 0 else { throw AuthoringFailure("PRIVATE_EXHIBITION_SCOPE_CHANGED") }
        _ = try await verifyRetainedSession(session)
        let saved = try await exhibition(exhibitionId)
        guard saved.revision == revision, saved.etag == etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let policy = try await nativeViewportPolicy(exhibitionId)
        guard policy.confirmsOrdinaryDraft, policy.revision == revision, policy.etag == etag else {
            throw AuthoringFailure("PRIVATE_EXHIBITION_POLICY_UNAVAILABLE")
        }
        try saved.requireSameComparison(await exhibition(exhibitionId))
        let latest = try await nativeViewportPolicy(exhibitionId)
        guard generation == held, latest.confirmsOrdinaryDraft, latest.revision == revision, latest.etag == etag else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        return try NativePrivateHost(opening: saved, requestId: requestId, protecting: current)
    }

    /// Ordinary policy uses existing typed PUT authority; bounded provenance retains its dedicated check.
    func preparePrivateHostArchitecture(_ command: DocumentValue, in host: NativePrivateHost) async throws -> NativeExhibitionDraft {
        let held = generation
        guard let draft = host.document.draft, let etag = host.document.etag,
              host.document.pending == nil else { throw AuthoringFailure("PRIVATE_EXHIBITION_PENDING") }
        let policy = try await nativeViewportPolicy(draft.id)
        let needsCheck = try NativeAutomationSession.operatorRequiresViewportValidation(policy, etag: etag)
        let saved = try await exhibition(draft.id)
        try host.checkRemote(saved)
        guard saved.revision == policy.revision else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let next = try NativePrivateHostArchitecture.applying(command, to: draft)
        if needsCheck { try await validateNativeViewportEdit(next, etag: etag) }
        try host.checkRemote(await exhibition(draft.id))
        let latest = try await nativeViewportPolicy(draft.id)
        guard generation == held, latest.revision == saved.revision,
              try NativeAutomationSession.operatorRequiresViewportValidation(latest, etag: etag) == needsCheck else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        return next
    }

    public var admitsViewerBudgetPolicy: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeViewerBudgetPolicyProfile == "viewer-budget-policy-v1"
    }
    public func prepareViewerBudgetPolicy(_ command: DocumentValue, in document: NativeDocumentState) async throws -> ViewerBudgetPolicyRequest {
        guard admitsViewerBudgetPolicy, document.pending == nil, !document.dirty,
              document.tenantId == tenant, document.principalId == session?.userId,
              let draft = document.draft, let etag = document.etag else { throw AuthoringFailure("VIEWER_BUDGET_POLICY_UNAVAILABLE") }
        let held = generation
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let frame = ViewportFrame(epoch: UUID().uuidString.lowercased(), sequence: 1, tenantId: document.tenantId,
            principalId: document.principalId, draft: draft, selection: nil, mode: "translate", view: "isometric", disabled: false,
            workspaceId: document.workspaceId, baseETag: etag)
        let proposal = try ViewerBudgetPolicyRequest(frame: frame, command: command)
        let response = try await nativeAuthoringProposal(exhibitionId: draft.id, studioRevision: saved.revision, etag: etag, proposal: proposal.value)
        let checked = try proposal.checkedReply(response)
        try Task.checkCancellation()
        try saved.requireSameComparison(await exhibition(draft.id))
        guard generation == held, admitsViewerBudgetPolicy else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return checked
    }

    /// Inspect the original policy Save without replacing its request ID or ETag.
    /// A reply lost after commit is retried through the server's existing
    /// idempotency path; a changed head with different content is a conflict.
    public func validatePendingViewerBudgetPolicy(in document: NativeDocumentState) async throws {
        guard admitsViewerBudgetPolicy, document.tenantId == tenant,
              document.principalId == session?.userId,
              ViewerBudgetPolicyRequest.isPending(in: document), let intent = document.pending else {
            throw AuthoringFailure("VIEWER_BUDGET_POLICY_UNAVAILABLE")
        }
        let held = generation
        let saved = try await exhibition(intent.draft.id)
        if saved.etag == intent.etag {
            try ViewerBudgetPolicyRequest.requirePolicyOnlyChange(from: saved.draft, to: intent.draft)
        } else if saved.draft != intent.draft {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        try Task.checkCancellation()
        guard generation == held, admitsViewerBudgetPolicy else { throw AuthoringFailure("ACCOUNT_CHANGED") }
    }

    /// Authenticated read-only analysis of the current (possibly dirty) draft.
    /// Older runtimes return unavailable; callers retain an unknown state and
    /// keep ordinary editing/Save independent of this advisory request.
    public func viewerBudgetAnalysis(in document: NativeDocumentState, requestedProfile: String? = nil,
                                    context: String = "viewer", automaticProfile: String = "standard") async throws -> DocumentValue {
        guard nativeSession, !authenticationBusy, document.tenantId == tenant,
              document.principalId == session?.userId else { throw AuthoringFailure("AUTH_REQUIRED") }
        let input = try ViewerBudgetAnalysisRequest(document: document, requestedProfile: requestedProfile,
            context: context, automaticProfile: automaticProfile)
        let body = try encoded(input.body)
        guard body.count <= 1_048_576 else { throw AuthoringFailure("EXHIBITION_SIZE_LIMIT") }
        let value: DocumentValue = try await request(studioPrefix + "/exhibitions/" + identifier(input.draft.id) + "/viewer-budget-analysis",
            method: "POST", body: body, ifMatch: input.etag, timeout: 30, expectedResponseETag: input.etag)
        try Task.checkCancellation()
        return try input.checkedReply(value)
    }

    /// A scoped policy observation; it does not authorize a write.
    public func nativeViewportPolicy(_ id: String) async throws -> NativeViewportPolicy {
        let value: NativeViewportPolicy = try await request(studioPrefix + "/exhibitions/" + identifier(id) + "/native-viewport-policy")
        guard value.exhibitionId.lowercased() == id.lowercased(), value.revision > 0, !value.etag.isEmpty else { throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED") }
        return value
    }
    /// A read-only lookup; a 404 from an older runtime remains unsupported and
    /// never falls back to silently creating a copy.
    public func reusableEditingDraft(publicationId: String) async throws -> NativeReusableEditingDraft {
        let id = try identifier(publicationId)
        let value: NativeReusableEditingDraft = try await request(studioPrefix + "/publications/" + id + "/editing-draft")
        return try value.validated(expectedPublicationId: id)
    }
    /// Keep the same draft/requestId/ETag after uncertain replies; a conflict
    /// requires comparison. This client never obtains a fresh ETag then retries.
    public var admitsPersonalExhibitionCreation: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && ["admin", "curator", "artist"].contains(session?.role ?? "")
    }

    public func saveExhibition(_ draft: NativeExhibitionDraft, requestId: String, etag: String?) async throws -> NativeStudioResponse {
        struct Input: Encodable { let draft: NativeExhibitionDraft; let requestId: String }
        let body = try encoded(Input(draft: draft, requestId: identifier(requestId)))
        guard body.count <= 1_048_576 else { throw AuthoringFailure("EXHIBITION_SIZE_LIMIT") }
        let path = studioPrefix + "/exhibitions" + (etag == nil ? "" : "/" + (try identifier(draft.id)))
        let response: NativeStudioResponse = try await request(path, method: etag == nil ? "POST" : "PUT", body: body, ifMatch: etag)
        guard response.draft.id == draft.id, response.draft == draft else { throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED") }
        return response
    }

    public func roomAudioTracks(in document: NativeDocumentState) async throws -> [ApprovedRoomAudioTrack] {
        let draft = try await roomAudioHead(document)
        return try await approvedRoomAudioTracks(exhibitionId: draft.id)
    }

    public func prepareRoomAudio(_ settings: RoomAudioSettings, roomId: String,
                                 in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        let heldGeneration = generation
        var draft = try await roomAudioHead(document)
        var track: ApprovedRoomAudioTrack?
        if case .asset(let id) = settings.bgm {
            track = try await approvedRoomAudioTracks(exhibitionId: draft.id).first {
                $0.id.lowercased() == id.lowercased()
            }
            guard track != nil else { throw AuthoringFailure("ROOM_AUDIO_TRACK_UNAVAILABLE") }
        }
        let current = try await roomAudioHead(document)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard current == draft else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let candidate = try settings.proposedCandidate(in: draft, roomId: roomId, approvedTrack: track)
        guard candidate != draft.candidate else { return nil }
        try draft.replaceCandidate(candidate)
        return draft
    }

    /// Room audio may edit a server-confirmed ordinary-size saved head while
    /// retaining its bounded provenance. This does not grant bounded editing or
    /// change the stricter ordinary-publication/export policy.
    nonisolated static func admitsRoomAudioEdit(_ policy: NativeViewportPolicy) -> Bool {
        policy.boundedProfile != nil && policy.boundedEditRequired == false
            && !policy.boundedReadOnly && policy.editingCapability == nil
    }

    private func roomAudioHead(_ document: NativeDocumentState) async throws -> NativeExhibitionDraft {
        guard nativeSession, !authenticationBusy,
              document.tenantId == tenant, session?.userId == document.principalId,
              !document.dirty, document.pending == nil,
              let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("ROOM_AUDIO_SAVE_REQUIRED")
        }
        let heldGeneration = generation
        let policy = try await nativeViewportPolicy(draft.id)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard policy.etag == etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        guard Self.admitsRoomAudioEdit(policy) else { throw AuthoringFailure("ROOM_AUDIO_SAVE_REQUIRED") }
        let saved = try await exhibition(draft.id)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard saved.etag == etag, saved.draft == draft, saved.revision == policy.revision else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        return draft
    }

    public func preparePlacedExitDoor(_ settings: PlacedExitDoorSettings, in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard supportsPlacedExitDoors, nativeSession, session?.userId == document.principalId,
              document.tenantId == tenant, !document.dirty, document.pending == nil,
              var draft = document.draft, let etag = document.etag,
              let target = PlacedExitDoorSettings.targets(in: draft).first(where: { $0.id == settings.placementId }) else {
            throw AuthoringFailure("PLACED_EXIT_DOOR_UNAVAILABLE")
        }
        let heldGeneration = generation
        let policy = try await nativeViewportPolicy(draft.id)
        guard policy.etag == etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let needsViewportCheck = !policy.confirmsOrdinaryDraft
        if needsViewportCheck, !Self.admitsImportedExitDoorEdit(policy) {
            throw AuthoringFailure("PLACED_EXIT_DOOR_UNAVAILABLE")
        }
        let furnishing = try await workspaceFurnishing(target.furnishingId, version: 1)
        guard furnishing.details.kind == .barrier, furnishing.details.model.sha256 == PlacedExitDoorSettings.modelSHA256,
              furnishing.details.model.bytes == 8684 else { throw AuthoringFailure("PLACED_EXIT_DOOR_UNAVAILABLE") }
        let saved = try await exhibition(draft.id)
        guard generation == heldGeneration, saved.etag == etag, saved.draft == draft,
              !needsViewportCheck || saved.revision == policy.revision else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let candidate = try settings.candidate(in: draft)
        guard candidate != draft.candidate else { return nil }
        try draft.replaceCandidate(candidate)
        if needsViewportCheck {
            try await validateNativeViewportEdit(draft, etag: etag)
            let latest = try await nativeViewportPolicy(draft.id)
            guard generation == heldGeneration, latest.etag == etag, latest.revision == saved.revision else {
                throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
            }
            guard Self.admitsImportedExitDoorEdit(latest) else {
                throw AuthoringFailure("PLACED_EXIT_DOOR_UNAVAILABLE")
            }
        }
        return draft
    }

    public nonisolated var supportsPlacedExitDoorDepthCorrection: Bool {
        #if DEBUG
        nativeRuntimeManifestSHA256 == "9cc5b33143c6fc887e405f96952a8a96c4b17cde573ebf77bc77b8f72c55651b"
            || nativeRuntimeManifestSHA256 == "9e18823be762d34a2f272e0e26550ac6536fb9910b99c02c1a95db7ee3d5934c"
            || nativeRuntimeManifestSHA256 == "227b37233443c437d8efb768b8305df2a32142029cb04f5e42e437d357570d19"
            || nativeRuntimeManifestSHA256 == "42477130f6e4c5d8d0e1b73da61421aac42d67e6b3073c1780ae032d5f50b319"
            || nativeRuntimeManifestSHA256 == "d81ad0bcbf9a3b5776059693303aabb563b166b12e9728b3266b0b63415b23f8"
            || nativeRuntimeManifestSHA256 == "41e741a15bedf72750de1033c3afd462503fc5901100a1660caf14ce25a980a1"
            || nativeRuntimeManifestSHA256 == "290fdd125f157e6a7c4578490f33aa205b355772256f1e535e574ffbcb589354"
            || nativeRuntimeManifestSHA256 == "7af55e9ecddb2da8a76e5985fbb184e59150ca5b7c799a058cbc7d334bd48a29"
            || nativeRuntimeManifestSHA256 == "09eacf46cabcc7564d0ad9dee50bf5c40f398a69667d8886e9558d6db67fdbd1"
            || nativeRuntimeManifestSHA256 == "9e74b420d6c2d232294443d6db1e96a5e73828dfe164c7a74cec4e638999eb02"
        #else
        false
        #endif
    }

    public func preparePlacedExitDoorDepth(_ correction: PlacedExitDoorDepthCorrection,
                                          in document: NativeDocumentState) async throws -> NativeExhibitionDraft {
        guard supportsPlacedExitDoorDepthCorrection, nativeSession, !authenticationBusy,
              document.tenantId == tenant, session?.userId == document.principalId,
              !document.dirty, document.pending == nil, let draft = document.draft, let etag = document.etag,
              let heldSession = session else { throw AuthoringFailure("PLACED_EXIT_DOOR_UNAVAILABLE") }
        let heldGeneration = generation
        _ = try await verifyRetainedSession(heldSession)
        let policy = try await nativeViewportPolicy(draft.id)
        guard policy.etag == etag, policy.confirmsOrdinaryDraft || Self.admitsImportedExitDoorEdit(policy) else {
            throw AuthoringFailure("PLACED_EXIT_DOOR_UNAVAILABLE")
        }
        let door = try await workspaceFurnishing(correction.door.furnishingId, version: 1)
        let sign = try await workspaceFurnishing(correction.sign.furnishingId, version: 1)
        let saved = try await exhibition(draft.id)
        guard generation == heldGeneration, session == heldSession,
              saved.etag == etag, saved.draft == draft, saved.revision == policy.revision else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let next = try correction.applying(to: draft, registeredDoor: door, registeredSign: sign)
        try await validateNativeViewportEdit(next, etag: etag)
        let latest = try await nativeViewportPolicy(draft.id)
        let verified = try await verifyRetainedSession(heldSession)
        guard generation == heldGeneration, session == heldSession, verified == heldSession,
              latest.etag == etag, latest.revision == saved.revision,
              latest.confirmsOrdinaryDraft || Self.admitsImportedExitDoorEdit(latest) else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        return next
    }

    static func admitsImportedExitDoorEdit(_ policy: NativeViewportPolicy) -> Bool {
        policy.boundedProfile == true && policy.boundedEditRequired == false
            && !policy.boundedReadOnly && policy.editingCapability == nil
    }

    /// Registration and byte validation only. Approval is a separate call.
    /// Reuse requestId and immutable input after an uncertain response; never
    /// change rights on replay or infer that a track was approved.
    public func intakeRoomAudio(_ file: ImportFileSnapshot, requestId: String, rights: DocumentValue,
                                in document: NativeDocumentState) async throws -> NativeRoomAudioReceipt {
        let held = generation
        let draft = try await roomAudioHead(document)
        guard file.mime == "audio/wav", (44...12_582_912).contains(file.data.count),
              nativeImportDigest(file.sha256),
              SHA256.hash(data: file.data).map({ String(format: "%02x", $0) }).joined() == file.sha256 else {
            throw AuthoringFailure("AUDIO_INVALID")
        }
        let requestId = try identifier(requestId)
        let payload: DocumentValue = .object(["requestId": .string(requestId), "mime": .string(file.mime),
            "bytes": .integer(Int64(file.data.count)), "sha256": .string(file.sha256), "rights": rights])
        let prefix = studioPrefix + "/exhibitions/" + (try identifier(draft.id)) + "/audio"
        // Validate the declared rights before creating an immutable record.
        let placeholder = requestId
        let expected: DocumentValue = .object(["id": .string(placeholder), "path": .string("media/\(placeholder)/audio.wav"),
            "mime": .string(file.mime), "bytes": .integer(Int64(file.data.count)),
            "sha256": .string(file.sha256), "rights": rights])
        guard ApprovedRoomAudioTrack.CatalogItem(id: placeholder, state: "approved", revision: 1,
            revoked: false, mediaAsset: expected).eligible(at: Date()) != nil else {
            throw AuthoringFailure("ROOM_AUDIO_TRACK_UNAVAILABLE")
        }
        let created: DocumentValue = try await request(prefix, method: "POST", body: encoded(payload))
        let record = try NativeRoomAudioReceipt(created)
        var media = expected; media["id"] = .string(record.id); media["path"] = .string("media/\(record.id)/audio.wav")
        _ = try NativeRoomAudioReceipt(created, expectedId: record.id, expectedMedia: media)
        try record.requireAssignableRights()
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        _ = try await roomAudioHead(document)
        let uploaded: DocumentValue = try await request(prefix + "/" + record.id + "/bytes", method: "PUT",
            body: file.data, contentType: "application/octet-stream", timeout: 120)
        let validated = try NativeRoomAudioReceipt(uploaded, expectedId: record.id, expectedMedia: media)
        guard validated.state == "validated" || validated.state == "approved" else {
            throw AuthoringFailure("ROOM_AUDIO_RESPONSE_INVALID")
        }
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let current = try await roomAudioStatus(record.id, expectedMedia: media, in: document)
        guard current.state == "validated" || current.state == "approved" else {
            throw AuthoringFailure("ROOM_AUDIO_RESPONSE_INVALID")
        }
        try current.requireAssignableRights()
        return current
    }

    public func roomAudioStatus(_ id: String, expectedMedia: DocumentValue? = nil,
                                in document: NativeDocumentState) async throws -> NativeRoomAudioReceipt {
        let draft = try await roomAudioHead(document)
        let id = try identifier(id)
        let response: DocumentValue = try await request(studioPrefix + "/exhibitions/" + identifier(draft.id) + "/audio/" + id)
        return try NativeRoomAudioReceipt(response, expectedId: id, expectedMedia: expectedMedia)
    }

    /// The caller explicitly reviews this exact validated media snapshot. No
    /// intake, room assignment or Save is implied by this separate approval.
    public func approveRoomAudio(_ id: String, expectedMedia: DocumentValue,
                                 in document: NativeDocumentState) async throws -> NativeRoomAudioReceipt {
        let held = generation
        let before = try await roomAudioStatus(id, expectedMedia: expectedMedia, in: document)
        try before.requireAssignableRights()
        guard before.state == "validated" || before.state == "approved", let draft = document.draft else {
            throw AuthoringFailure("AUDIO_NOT_READY")
        }
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let response: DocumentValue = try await request(studioPrefix + "/exhibitions/" + identifier(draft.id)
            + "/audio/" + identifier(id) + "/approve", method: "POST", body: encoded(DocumentValue.object(["revision": .integer(1)])))
        let approved = try NativeRoomAudioReceipt(response, expectedId: id, expectedMedia: expectedMedia)
        guard approved.state == "approved" else { throw AuthoringFailure("ROOM_AUDIO_RESPONSE_INVALID") }
        try approved.requireAssignableRights()
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let current = try await roomAudioStatus(id, expectedMedia: expectedMedia, in: document)
        guard current.state == "approved" else { throw AuthoringFailure("AUDIO_APPROVAL_CHANGED") }
        try current.requireAssignableRights()
        return current
    }

    private func approvedRoomAudioTracks(exhibitionId: String) async throws -> [ApprovedRoomAudioTrack] {
        struct Catalog: Decodable, Sendable { let items: [ApprovedRoomAudioTrack.CatalogItem] }
        let catalog: Catalog = try await request(studioPrefix + "/exhibitions/" + identifier(exhibitionId) + "/audio")
        guard catalog.items.count <= 64, Set(catalog.items.map { $0.id.lowercased() }).count == catalog.items.count else {
            throw AuthoringFailure("RESPONSE_INVALID")
        }
        let now = Date()
        return catalog.items.compactMap { $0.eligible(at: now) }
    }
    /// Use the original comparison and request ID on replay. A historical
    /// receipt becomes a local save only if it still matches a fresh GET.
    public func replaceReviewedArtwork(
        exhibitionId: String, studioRevision: Int, etag: String, requestId: String, importJobId: String,
        intent: NativeImportIntent, expectedCoarseSHA256: String
    ) async throws -> NativeStudioResponse {
        guard admitsSameOwnerArtworkReplacement, nativeSession else {
            throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE")
        }
        guard let coarse = intent.coarsePreparation, coarse.approvalId != nil, coarse.valid, nativeImportDigest(expectedCoarseSHA256),
              (1..<2_147_483_647).contains(studioRevision),
              etag.hasPrefix("\"studio-r\(studioRevision)-") else {
            throw AuthoringFailure("IMPORT_INPUT_INVALID")
        }
        let current = generation
        let importJobId = try identifier(importJobId)
        let job = try await importJob(importJobId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard job.id.lowercased() == importJobId, job.state == "approved",
              job.imagePreparation?.matches(intent) == true,
              let prepared = job.coarsePreparation, prepared.matches(coarse, job: job),
              prepared.workerDrained, prepared.sha256 == expectedCoarseSHA256 else {
            throw AuthoringFailure("COARSE_JOB_NOT_READY")
        }
        return try await commitImageReplacement(exhibitionId: exhibitionId, studioRevision: studioRevision,
            etag: etag, requestId: requestId, importJobId: importJobId, artworkId: intent.artworkId,
            artworkRevision: coarse.artworkRevision, generation: current)
    }

    public func reviewProductImage(
        importJobId: String,
        intent: NativeImportIntent, workspaceId: String, principalId: String, expectedReceiptSHA256: String
    ) async throws -> NativeProductImagePreparationStatus.Receipt {
        guard admitsProductImagePreparation, session?.userId == principalId else {
            throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE")
        }
        guard let preparation = intent.productImagePreparation, preparation.valid, !preparation.isInitialApproval,
              nativeImportDigest(expectedReceiptSHA256) else {
            throw AuthoringFailure("IMPORT_INPUT_INVALID")
        }
        let current = generation
        let importJobId = try identifier(importJobId)
        let job = try await importJob(importJobId)
        guard generation == current, admitsProductImagePreparation else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard job.id == importJobId, let status = job.productImagePreparation,
              status.validatesReady(intent: intent, preparation: preparation, job: job,
                                    workspaceID: workspaceId, principalID: principalId),
              let receipt = status.serverReceipt, receipt.sha256 == expectedReceiptSHA256 else {
            throw AuthoringFailure("IMAGE_PREPARATION_JOB_NOT_READY")
        }
        return receipt
    }

    public func replaceProductImage(
        exhibitionId: String, studioRevision: Int, etag: String, requestId: String, importJobId: String,
        intent: NativeImportIntent, workspaceId: String, principalId: String, expectedReceiptSHA256: String
    ) async throws -> NativeStudioResponse {
        guard (1..<2_147_483_647).contains(studioRevision), etag.hasPrefix("\"studio-r\(studioRevision)-") else {
            throw AuthoringFailure("IMPORT_INPUT_INVALID")
        }
        let current = generation
        let receipt = try await reviewProductImage(importJobId: importJobId, intent: intent, workspaceId: workspaceId,
            principalId: principalId, expectedReceiptSHA256: expectedReceiptSHA256)
        let stored = try await commitImageReplacement(exhibitionId: exhibitionId, studioRevision: studioRevision,
            etag: etag, requestId: requestId, importJobId: importJobId, artworkId: intent.artworkId,
            artworkRevision: receipt.artworkRevision, generation: current)
        guard let artwork = stored.draft.artworks.first(where: { $0["id"].string == intent.artworkId }),
              artwork["revision"].integer == Int64(receipt.artworkRevision + 1),
              Self.validatesProductImageReplacementInventory(artwork, full: receipt.full, coarse: receipt.coarse,
                  admitsThumbnail: Self.supportsProductImageReplacementThumbnail(manifest: nativeRuntimeManifestSHA256)) else {
            throw AuthoringFailure("IMPORT_RECEIPT_INVALID")
        }
        return stored
    }

    nonisolated static func validatesProductImageReplacementInventory(
        _ artwork: DocumentValue, full: NativeProductImagePreparationStatus.Image,
        coarse: NativeProductImagePreparationStatus.Image?, admitsThumbnail: Bool
    ) -> Bool {
        let images = [full, coarse].compactMap { $0 }
        guard artwork["primaryAssetId"].string == full.assetId, let assets = artwork["assets"].items,
              images.allSatisfy({ image in
                  assets.contains { asset in
                      asset["id"].string == image.assetId && asset["sha256"].string == image.sha256
                          && asset["bytes"].integer == Int64(image.bytes) && asset["mime"].string == "image/png"
                  }
              }) else { return false }

        guard admitsThumbnail, case .object(let extensions) = artwork["extensions"],
              let reference = extensions["org.exhibitos.viewer/thumbnail"] else {
            return assets.count == images.count
        }
        guard assets.count == images.count + 1,
              case .object(let fields) = reference, fields.count == 2, fields["version"] == .integer(1),
              let assetId = fields["assetId"]?.string, UUID(uuidString: assetId) != nil,
              !images.contains(where: { $0.assetId.lowercased() == assetId.lowercased() }),
              let preview = assets.first(where: { $0["id"].string?.lowercased() == assetId.lowercased() }),
              preview["role"].string == "preview", preview["mime"].string == "image/png",
              preview["path"].string?.hasSuffix(".png") == true,
              let bytes = preview["bytes"].integer, (1...512 * 1024).contains(bytes),
              let sha256 = preview["sha256"].string, nativeImportDigest(sha256) else { return false }
        return true
    }

    public var admitsProductImageThumbnailRepair: Bool {
        nativeSession && !authenticationBusy && admitsRequiredModelPreparation
            && session?.nativeProductImagePreparationProfile == NativeProductImagePreparationIntent.profileID
            && session?.nativeProductImageThumbnailRepairProfile == NativeProductImageThumbnailRepair.profile
    }

    /// Read-only preflight is used only before recording a new durable attempt.
    /// An uncertain replay must retain the original revision, payload and ETag.
    func reviewProductImageThumbnailRepair(draft: NativeExhibitionDraft, command: NativeAutomationReplacementCommand,
                                           workspaceId: String, principalId: String) async throws {
        guard admitsProductImageThumbnailRepair, session?.userId == principalId else {
            throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE")
        }
        let held = generation
        try await requireLiveProductImageThumbnailRepair()
        let job = try await importJob(command.importJobId)
        let artwork = try await self.artwork(command.artworkId)
        let approved = try await studioArtwork(command.artworkId)
        guard let session else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        let selection: NativeArtworkThumbnailSelection = try await request(prefix + "/artworks/"
            + identifier(command.artworkId) + "/thumbnail-selection?expectedRevision=\(command.artworkRevision)")
        guard selection.selectionVersion == 0, selection.bindingId == nil,
              generation == held, admitsProductImageThumbnailRepair, session.userId == principalId else {
            throw AuthoringFailure("ARTWORK_REPLACEMENT_INVALID")
        }
        try NativeProductImageThumbnailRepair.review(draft: draft, artwork: artwork, approved: approved.artwork,
            job: job, command: command, workspaceId: workspaceId, principalId: principalId)
    }

    private func requireLiveProductImageThumbnailRepair() async throws {
        guard let session, admitsProductImageThumbnailRepair else { throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE") }
        let live = try await verifyRetainedSession(session)
        guard live.nativeProductImageThumbnailRepairProfile == NativeProductImageThumbnailRepair.profile,
              live.nativeProductImagePreparationProfile == NativeProductImagePreparationIntent.profileID,
              live.modelPreparationProfile == NativeModelPreparationIntent.profile else {
            throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE")
        }
    }

    func repairProductImageThumbnail(draft: NativeExhibitionDraft, command: NativeAutomationReplacementCommand,
                                     requestId: String, onOriginal: Bool) async throws -> NativeStudioResponse {
        guard admitsProductImageThumbnailRepair else { throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE") }
        let held = generation
        try await requireLiveProductImageThumbnailRepair()
        let body = try NativeProductImageThumbnailRepair.input(command: command, requestId: identifier(requestId))
        let path = studioPrefix + "/exhibitions/" + (try identifier(draft.id)) + "/native-artwork-replacement"
        try Task.checkCancellation()
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let saved: NativeStudioResponse = try await request(path, method: "POST", body: encoder.encode(body),
                                                            ifMatch: command.etag, timeout: 120)
        guard generation == held, saved.revision == command.studioRevision + 1,
              saved.etag.hasPrefix("\"studio-r\(saved.revision)-"), saved.draft.id == draft.id else {
            throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED")
        }
        if onOriginal {
            try NativeProductImageThumbnailRepair.validateChange(before: draft, after: saved.draft, command: command)
        } else {
            guard saved.draft == draft else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        }
        let reopened = try await exhibition(draft.id)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try saved.requireSameComparison(reopened)
        return reopened // Already persisted: never issue a second Studio save.
    }

    private func commitImageReplacement(exhibitionId: String, studioRevision: Int, etag: String, requestId: String,
                                        importJobId: String, artworkId: String, artworkRevision: Int,
                                        generation current: UInt64) async throws -> NativeStudioResponse {
        struct Input: Encodable {
            let requestId: String
            let artworkId: String
            let artworkRevision: Int
            let importJobId: String
        }
        let exhibitionId = try identifier(exhibitionId)
        let input = try Input(requestId: identifier(requestId), artworkId: identifier(artworkId),
                              artworkRevision: artworkRevision, importJobId: importJobId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try Task.checkCancellation()
        let path = studioPrefix + "/exhibitions/" + exhibitionId + "/native-artwork-replacement"
        let saved: NativeStudioResponse = try await request(path, method: "POST", body: encoded(input),
                                                            ifMatch: etag, timeout: 120)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard saved.revision == studioRevision + 1, saved.draft.id.lowercased() == exhibitionId else {
            throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED")
        }
        let reopened = try await exhibition(exhibitionId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try saved.requireSameComparison(reopened)
        return reopened
    }
    public var admitsApprovedModelCandidateReplacement: Bool {
        nativeSession && !authenticationBusy && admitsRequiredModelPreparation
            && session?.nativeModelCandidateReplacementProfile == NativeAutomationReplacementCommand.modelProfile
    }

    public var admitsProductImagePreparation: Bool {
        admitsWorkspaceMaterials && productImageRuntimeQualified && admitsRequiredModelPreparation
            && session?.nativeProductImagePreparationProfile == NativeProductImagePreparationIntent.profileID
    }

    public var admitsOwnerLocalOriginalImageCoarse: Bool {
        nativeSession && !authenticationBusy
            && (Self.supportsOwnerLocalOriginalRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285RoomFillExitRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285SupplementalFillRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285InitialProductImageRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285ClosingArticulationRuntime(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsR285FrameV11Runtime(manifest: nativeRuntimeManifestSHA256))
            && session?.nativeOriginalImageCoarseProfile == "viewer-png-box-512-v1"
    }

    public var admitsFreshImagePreparation: Bool {
        nativeSession && !authenticationBusy
            && session?.nativeFreshImagePreparationProfile == NativeProductImagePreparationIntent.freshProfileID
    }

    nonisolated static func supportsFreshImageRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == "257ea9d3d0ef1064494da5c68c2d9b9dd2430ac9f7882ae85e3399c49420ac96"
        #else
        false
        #endif
    }

    nonisolated static func supportsProductImageRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == productImageManifestPin || manifest == productImageFitWheatManifestPin
            || manifest == catalog45RecoveryManifestPin || manifest == catalog45SelectedRecoveryManifestPin
            || manifest == catalog45RetainedProductImageManifestPin || manifest == catalog45RetainedImageRecoveryManifestPin
            || manifest == catalog45StartupCancellationRecoveryManifestPin
        #else
        false
        #endif
    }

    nonisolated static func supportsProductImageReplacementThumbnail(manifest: String?) -> Bool {
        #if DEBUG
        manifest == catalog45RetainedProductImageManifestPin || manifest == catalog45RetainedImageRecoveryManifestPin
            || manifest == catalog45StartupCancellationRecoveryManifestPin
        #else
        return false
        #endif
    }

    private func reviewedModelCandidate(job: NativeImportJob, jobId: String, artworkId: String,
                                        artworkRevision: Int, generation current: UInt64) async throws
        -> (artwork: DocumentValue, display: NativeModelPreparationStatus.Display) {
        let artwork = try await self.artwork(artworkId)
        guard generation == current, admitsApprovedModelCandidateReplacement else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard let preparation = job.modelPreparation, let rights = artwork.metadata?.rights,
              let display = preparation.display, job.id == jobId,
              artwork.revision == artworkRevision else { throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED") }
        let intent = NativeImportIntent(artworkId: artwork.id, idempotencyKey: preparation.intent.operationID,
                                       mime: preparation.original.mime, sha256: preparation.original.sha256,
                                       bytes: preparation.original.bytes, scaleMeters: 1, rights: rights,
                                       modelPreparation: preparation.intent)
        guard preparation.permitsClearingTransfer(artwork: artwork, request: intent, job: job) else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        let approved = try await studioArtwork(artworkId)
        guard generation == current, admitsApprovedModelCandidateReplacement else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try NativeAutomationArtworkRules.checkRegistration(approved.artwork, artworkId: artworkId,
            revision: Int64(artworkRevision), tenantId: tenant)
        guard approved.artwork["primaryAssetId"].string == display.assetId,
              let asset = approved.artwork["assets"].items?.first(where: { $0["id"].string == display.assetId }),
              asset["sha256"].string == display.sha256, asset["bytes"].integer == Int64(display.bytes),
              asset["mime"].string == display.mime else { throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED") }
        return (approved.artwork, display)
    }

    public var admitsRequiredModelOriginalApproval: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeRequiredModelOriginalProfile == NativeRequiredModelCustody.profile
    }

    public func discoverRequiredModelOriginal(artworkId: String, revision: Int,
                                             in document: NativeDocumentState) async throws -> NativeRequiredModelCustody {
        guard admitsRequiredModelOriginalApproval, (1...Int(Int32.max)).contains(revision) else {
            throw AuthoringFailure("REQUIRED_MODEL_ORIGINAL_UNAVAILABLE")
        }
        let held = generation
        struct Projection: Decodable, Sendable { let requiredModelCustody: NativeRequiredModelCustody? }
        let path = studioPrefix + "/artworks/" + (try identifier(artworkId)) + "/native-model-candidate?artworkRevision=\(revision)"
        let projection: Projection = try await request(path)
        guard let custody = projection.requiredModelCustody else { throw AuthoringFailure("REQUIRED_MODEL_ORIGINAL_UNAVAILABLE") }
        let snapshot = try await studioArtwork(artworkId)
        guard generation == held, admitsRequiredModelOriginalApproval,
              custody.artworkId == artworkId, custody.artworkRevision == revision else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try custody.validate(in: document, artwork: snapshot.artwork)
        return custody
    }

    public func requiredModelOriginalApproval(_ custody: NativeRequiredModelCustody,
        in document: NativeDocumentState, approve: Bool) async throws -> NativeRequiredModelOriginalApproval {
        guard admitsRequiredModelOriginalApproval, !document.dirty, document.pending == nil,
              let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("REQUIRED_MODEL_ORIGINAL_UNAVAILABLE")
        }
        let held = generation
        let snapshot = try await studioArtwork(custody.artworkId)
        try custody.validate(in: document, artwork: snapshot.artwork)
        let saved = try await exhibition(draft.id)
        guard generation == held, saved.draft == draft, saved.etag == etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        struct Input: Encodable {
            let kind: String
            let artworkId: String
            let artworkRevision: Int
            let importJobId: String
            let serverReceiptSha256: String
        }
        let input = Input(kind: NativeRequiredModelCustody.profile, artworkId: custody.artworkId,
            artworkRevision: custody.artworkRevision, importJobId: custody.importJobId, serverReceiptSha256: custody.serverReceiptSha256)
        let base = studioPrefix + "/exhibitions/" + (try identifier(draft.id))
        let query = "?artworkId=" + (try identifier(custody.artworkId)) + "&artworkRevision=\(custody.artworkRevision)&importJobId="
            + (try identifier(custody.importJobId)) + "&serverReceiptSha256=" + custody.serverReceiptSha256
        let readPath = base + "/native-required-model-original" + query
        var approved: NativeRequiredModelOriginalApproval?
        if approve {
            let receipt: NativeRequiredModelOriginalApproval = try await request(base + "/native-original-static-approval",
                method: "POST", body: encoded(input), ifMatch: etag, timeout: 120, expectedResponseETag: etag)
            try receipt.validate(custody: custody, exhibitionId: draft.id, revision: saved.revision, etag: etag)
            guard receipt.approved else { throw AuthoringFailure("REQUIRED_MODEL_ORIGINAL_APPROVAL_INVALID") }
            approved = receipt
        }
        let readback: NativeRequiredModelOriginalApproval = try await request(readPath, expectedResponseETag: etag, requiresNativeReadCSRF: true)
        try readback.validate(custody: custody, exhibitionId: draft.id, revision: saved.revision, etag: etag)
        guard generation == held, admitsRequiredModelOriginalApproval else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        if let approved, approved != readback { throw AuthoringFailure("REQUIRED_MODEL_ORIGINAL_READBACK_UNCERTAIN") }
        return readback // An eligibility grant never stages or saves a draft.
    }

    public var admitsFinishedHayesOriginalApproval: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeFinishedHayesOriginalProfile == NativeFinishedHayesCustody.profile
    }

    public func discoverFinishedHayesOriginal(artworkId: String, revision: Int,
                                              in document: NativeDocumentState) async throws -> NativeFinishedHayesCustody {
        guard admitsFinishedHayesOriginalApproval, (1...Int(Int32.max)).contains(revision) else {
            throw AuthoringFailure("FINISHED_HAYES_ORIGINAL_UNAVAILABLE")
        }
        let held = generation
        struct Projection: Decodable, Sendable { let finishedHayesCustody: NativeFinishedHayesCustody? }
        let path = studioPrefix + "/artworks/" + (try identifier(artworkId)) + "/native-model-candidate?artworkRevision=\(revision)"
        let projection: Projection = try await request(path)
        guard let custody = projection.finishedHayesCustody else { throw AuthoringFailure("FINISHED_HAYES_ORIGINAL_UNAVAILABLE") }
        let snapshot = try await studioArtwork(artworkId)
        guard generation == held, admitsFinishedHayesOriginalApproval,
              custody.artworkId == artworkId, custody.artworkRevision == revision else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try custody.validate(in: document, artwork: snapshot.artwork)
        return custody
    }

    public func finishedHayesOriginalApproval(_ custody: NativeFinishedHayesCustody,
        in document: NativeDocumentState, approve: Bool) async throws -> NativeFinishedHayesOriginalApproval {
        guard admitsFinishedHayesOriginalApproval, !document.dirty, document.pending == nil,
              let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("FINISHED_HAYES_ORIGINAL_UNAVAILABLE")
        }
        let held = generation
        let snapshot = try await studioArtwork(custody.artworkId)
        try custody.validate(in: document, artwork: snapshot.artwork)
        let saved = try await exhibition(draft.id)
        guard generation == held, saved.draft == draft, saved.etag == etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        struct Input: Encodable {
            let kind: String
            let artworkId: String
            let artworkRevision: Int
            let importJobId: String
            let attemptId: String, receiptId: String, receiptSha256: String, completionFrameSha256: String
        }
        let release = custody.release
        let input = Input(kind: NativeFinishedHayesCustody.profile, artworkId: custody.artworkId,
            artworkRevision: custody.artworkRevision, importJobId: custody.importJobId,
            attemptId: release.attemptId, receiptId: release.receiptId,
            receiptSha256: release.receiptSha256, completionFrameSha256: release.completionFrameSha256)
        let base = studioPrefix + "/exhibitions/" + (try identifier(draft.id))
        let query = "?artworkId=" + (try identifier(custody.artworkId)) + "&artworkRevision=\(custody.artworkRevision)&importJobId="
            + (try identifier(custody.importJobId)) + "&attemptId=" + (try identifier(release.attemptId))
            + "&receiptId=" + (try identifier(release.receiptId)) + "&receiptSha256=" + release.receiptSha256
            + "&completionFrameSha256=" + release.completionFrameSha256
        var approved: NativeFinishedHayesOriginalApproval?
        if approve {
            let receipt: NativeFinishedHayesOriginalApproval = try await request(base + "/native-original-static-approval",
                method: "POST", body: encoded(input), ifMatch: etag, timeout: 120, expectedResponseETag: etag)
            try receipt.validate(custody: custody, exhibitionId: draft.id, revision: saved.revision, etag: etag)
            guard receipt.approved else { throw AuthoringFailure("FINISHED_HAYES_ORIGINAL_APPROVAL_INVALID") }
            approved = receipt
        }
        let readback: NativeFinishedHayesOriginalApproval = try await request(base + "/native-finished-hayes-original" + query,
            expectedResponseETag: etag, requiresNativeReadCSRF: true)
        try readback.validate(custody: custody, exhibitionId: draft.id, revision: saved.revision, etag: etag)
        guard generation == held, admitsFinishedHayesOriginalApproval else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        if let approved, approved != readback { throw AuthoringFailure("FINISHED_HAYES_ORIGINAL_READBACK_UNCERTAIN") }
        return readback
    }

    public func discoverApprovedModelCandidate(_ entry: ArtworkCatalogEntry, placementId: String) async throws
        -> NativeApprovedModelCandidateReplacement {
        guard admitsApprovedModelCandidateReplacement, (1...2_147_483_647).contains(entry.revision) else {
            throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE")
        }
        let current = generation
        let artworkId = try identifier(entry.id)
        let placement = try identifier(placementId)
        let path = studioPrefix + "/artworks/" + artworkId + "/native-model-candidate?artworkRevision=" + String(entry.revision)
        let job: NativeImportJob = try await request(path)
        let jobId = try identifier(job.id)
        let reviewed = try await reviewedModelCandidate(job: job, jobId: jobId, artworkId: artworkId,
                                                        artworkRevision: entry.revision, generation: current)
        guard entry.artwork["id"] == reviewed.artwork["id"],
              entry.artwork["revision"] == reviewed.artwork["revision"],
              entry.artwork["revisionId"] == reviewed.artwork["revisionId"],
              entry.artwork["primaryAssetId"].string == reviewed.display.assetId else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        return NativeApprovedModelCandidateReplacement(artworkId: artworkId, artworkRevision: entry.revision,
                                                       importJobId: jobId, placementId: placement)
    }

    public func replaceApprovedModelCandidate(
        draft: NativeExhibitionDraft, studioRevision: Int, etag: String, requestId: String,
        artworkId: String, artworkRevision: Int, importJobId: String, placementId: String
    ) async throws -> NativeStudioResponse {
        guard admitsApprovedModelCandidateReplacement else { throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE") }
        guard (1..<2_147_483_647).contains(studioRevision),
              (1...2_147_483_647).contains(artworkRevision),
              etag.hasPrefix("\"studio-r\(studioRevision)-") else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        struct Input: Encodable {
            let kind = NativeAutomationReplacementCommand.modelProfile
            let requestId: String
            let artworkId: String
            let artworkRevision: Int
            let importJobId: String
            let placementId: String
        }
        let current = generation
        let exhibitionId = try identifier(draft.id)
        let input = try Input(requestId: identifier(requestId), artworkId: identifier(artworkId),
                              artworkRevision: artworkRevision, importJobId: identifier(importJobId),
                              placementId: identifier(placementId))
        guard let placement = draft.placements.first(where: { $0["id"].string == input.placementId }) else {
            throw AuthoringFailure("PLACEMENT_INVALID")
        }
        let job = try await importJob(input.importJobId)
        let approved = try await reviewedModelCandidate(job: job, jobId: input.importJobId, artworkId: input.artworkId,
                                                        artworkRevision: input.artworkRevision, generation: current)
        guard let revisionId = approved.artwork["revisionId"].string else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        try Task.checkCancellation()
        let path = studioPrefix + "/exhibitions/" + exhibitionId + "/native-artwork-replacement"
        let saved: NativeStudioResponse = try await request(path, method: "POST", body: encoded(input),
                                                            ifMatch: etag, timeout: 120)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard saved.revision == studioRevision + 1, saved.draft.id == exhibitionId else {
            throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED")
        }
        let reopened = try await exhibition(exhibitionId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try saved.requireSameComparison(reopened)
        var expectedPlacement = placement
        expectedPlacement["artworkRevisionId"] = .string(revisionId)
        expectedPlacement["assetId"] = .string(approved.display.assetId)
        let placements = draft.placements.map { $0["id"].string == input.placementId ? expectedPlacement : $0 }
        guard reopened.draft.placements == placements,
              reopened.draft.artworks.contains(approved.artwork) else {
            throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED")
        }
        return reopened
    }

    /// One selected-session save. Persist and revalidate the exact pending
    /// request before the single PUT; uncertainty is never retried here.
    public func saveAndReopenSelectedOEX(exhibitionId: String, expectedETag: String, requestId: String,
        persistAndAuthorize: @Sendable (NativeStudioResponse, String) async throws -> Void) async throws -> NativeStudioResponse {
        let current = generation
        let original = try await exhibition(exhibitionId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard original.etag == expectedETag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE", status: 409) }
        try Task.checkCancellation()
        try await persistAndAuthorize(original, requestId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try Task.checkCancellation()
        let saved = try await saveExhibition(original.draft, requestId: requestId, etag: original.etag)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard saved.revision == original.revision + 1, saved.etag != original.etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE", status: 409) }
        try Task.checkCancellation()
        let reopened = try await exhibition(exhibitionId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try saved.requireSameComparison(reopened)
        return reopened
    }
    public func publicationReady(exhibitionId: String, etag: String? = nil, publicationProfile: String? = nil) async throws -> NativePublicationReady {
        if publicationProfile != nil, etag == nil { throw AuthoringFailure("ETAG_INVALID") }
        let result: NativePublicationReady = try await request(studioPrefix + "/exhibitions/" + identifier(exhibitionId) + "/ready", ifMatch: publicationProfile == nil ? nil : etag, publicationProfile: publicationProfile, timeout: 120)
        return try result.validated()
    }
    public func preparePublication(exhibitionId: String, etag: String, requestId: String, publicationProfile: String? = nil) async throws -> NativePublication {
        try await preparePublication(exhibitionId: exhibitionId, etag: etag, requestId: requestId,
                                     publicationProfile: publicationProfile, originalImage: nil)
    }
    func preparePublication(exhibitionId: String, etag: String, requestId: String, publicationProfile: String?,
                            originalImage: NativePublicationOriginalImage?) async throws -> NativePublication {
        guard originalImage == nil || publicationProfile == "native-original-v1" else {
            throw AuthoringFailure("NATIVE_DETAIL_UNAVAILABLE")
        }
        struct Input: Encodable {
            let requestId: String
            let originalImage: NativePublicationOriginalImage?
        }
        let input = Input(requestId: try identifier(requestId), originalImage: originalImage)
        let result: NativePublication = try await request(studioPrefix + "/exhibitions/" + identifier(exhibitionId) + "/publications", method: "POST", body: encoded(input), ifMatch: etag, publicationProfile: publicationProfile, timeout: 120)
        return try result.validated()
    }
    public func publications(exhibitionId: String) async throws -> [NativePublication] {
        struct Page: Decodable, Sendable { let items: [NativePublication] }
        let result: Page = try await request(studioPrefix + "/exhibitions/" + identifier(exhibitionId) + "/publications")
        guard result.items.count <= 100 else { throw AuthoringFailure("PUBLICATION_RESPONSE_INVALID") }
        return try result.items.map { try $0.validated() }
    }
    public func publicationViewerBudget(_ input: ViewerBudgetPublicationRequest,
                                        timeout: TimeInterval = 125) async throws -> DocumentValue {
        guard nativeSession, !authenticationBusy else { throw AuthoringFailure("AUTH_REQUIRED") }
        let path = studioPrefix + "/publications/" + (try identifier(input.publicationId))
        let value: DocumentValue = try await request(path + "/viewer-budget?revisionSha256=" + input.revisionSha256,
                                                      timeout: timeout)
        try Task.checkCancellation()
        return try input.checkedReply(value)
    }
    public func unpublish(_ expected: NativePublication) async throws -> NativePublication {
        _ = try expected.validated()
        guard expected.status == "published" else { throw AuthoringFailure("PUBLICATION_STATUS_UNCONFIRMED") }
        let result: NativePublication = try await request(studioPrefix + "/publications/" + identifier(expected.publicationId) + "/unpublish", method: "POST", body: Data("{}".utf8))
        return try expected.acceptingStatus(result, requiredStatus: "unpublished")
    }
    /// Export only a saved exact revision through the existing rights/integrity gate.
    /// Bounded streaming prevents a malformed local response from allocating an unbounded archive.
    public func floorPreview(_ preset: FloorSettings.Preset) async throws -> Data {
        try await floorPreviewFile(.forPreset(preset))
    }

    public func privateFloorPreview(_ catalog: NativePrivateFloorCatalog) async throws -> Data {
        try await floorPreviewFile(.init(path: catalog.previewPath, bytes: NativePrivateFloorCatalog.previewBytes,
                                         sha256: NativePrivateFloorCatalog.previewSHA256))
    }

    public func surfaceMaterialPreview(_ preview: NativeSurfaceMaterialCatalog.Preview) async throws -> Data {
        guard (1...2_000_000).contains(preview.bytes), preview.width <= 256, preview.height <= 256 else {
            throw AuthoringFailure("MATERIAL_PREVIEW_INVALID")
        }
        return try await floorPreviewFile(.init(path: preview.url, bytes: Int(preview.bytes), sha256: preview.sha256))
    }

    private func floorPreviewFile(_ file: NativeFloorPreview, requireDigestHeader: Bool = false) async throws -> Data {
        try await readPreviewBytes(path: file.path, expectedBytes: file.bytes, sha256: file.sha256,
            mime: "image/png", invalidCode: "FLOOR_PREVIEW_INVALID", requireDigestHeader: requireDigestHeader)
    }

    private func readPreviewBytes(path: String, expectedBytes: Int, sha256: String, mime: String,
                                  invalidCode: String, requireDigestHeader: Bool, requiresNativeReadCSRF: Bool = false,
                                  queryItems: [URLQueryItem]? = nil, requireMimeHeader: Bool = false) async throws -> Data {
        guard !authenticationBusy, session != nil else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        let current = generation
        var url = base.appendingPathComponent(path)
        if let queryItems {
            guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw AuthoringFailure(invalidCode) }
            components.queryItems = queryItems
            guard let qualifiedURL = components.url else { throw AuthoringFailure(invalidCode) }
            url = qualifiedURL
        }
        activeRequests += 1
        defer { activeRequests -= 1 }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue(mime, forHTTPHeaderField: "Accept")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if requiresNativeReadCSRF {
            guard nativeSession, let session else { throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE") }
            request.setValue(base.absoluteString, forHTTPHeaderField: "Origin")
            request.setValue(session.csrfToken, forHTTPHeaderField: "x-csrf-token")
        }
        let (bytes, response) = try await transport.bytes(for: request)
        defer { bytes.task.cancel() }
        if requiresNativeReadCSRF, generation != current { throw AuthoringFailure("ACCOUNT_CHANGED") }
        if requireDigestHeader || requiresNativeReadCSRF, let http = response as? HTTPURLResponse, http.url == url, http.statusCode == 403 {
            throw AuthoringFailure("DISPLAY_PERMISSION_REQUIRED", status: 403)
        }
        guard let http = response as? HTTPURLResponse, http.url == url, http.statusCode == 200,
              http.mimeType?.lowercased() == mime,
              !requireMimeHeader || http.value(forHTTPHeaderField: "Content-Type")?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == mime,
              !requireDigestHeader || http.value(forHTTPHeaderField: "x-exhibitos-sha256") == sha256,
              http.value(forHTTPHeaderField: "Content-Encoding").map({ $0.lowercased() == "identity" }) ?? true,
              http.expectedContentLength < 0 || http.expectedContentLength == Int64(expectedBytes) else { throw AuthoringFailure(invalidCode) }
        var data = Data(); data.reserveCapacity(expectedBytes)
        try await withTaskCancellationHandler {
            for try await byte in bytes {
                try Task.checkCancellation()
                guard data.count < expectedBytes else { throw AuthoringFailure(invalidCode) }
                data.append(byte)
            }
        } onCancel: { bytes.task.cancel() }
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard data.count == expectedBytes, nativeImportSHA256(data) == sha256 else { throw AuthoringFailure(invalidCode) }
        return data
    }
    public func exportOEX(exhibitionId: String, etag: String,
                          progress: (@MainActor @Sendable (NativeOEXExportProgress) -> Void)? = nil) async throws -> NativeOEXArchive {
        try await receiveOEXExport(exhibitionId: exhibitionId, etag: etag, bounded: false, progress: progress).archive
    }

    /// Uses only the selected native producer. Legacy export remains limited to64MiB.
    public func exportBoundedOEX(exhibitionId: String, etag: String,
                                 progress: (@MainActor @Sendable (NativeOEXExportProgress) -> Void)? = nil) async throws -> NativeBoundedOEXExport {
        guard !authenticationBusy, session != nil else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        guard session?.nativeOexExportProfile == "bounded-file-v1" else { throw AuthoringFailure("NATIVE_OEX_EXPORT_UNAVAILABLE") }
        guard !boundedExportBusy else { throw AuthoringFailure("NATIVE_OEX_EXPORT_BUSY") }
        let id = try identifier(exhibitionId), current = generation
        guard etag.range(of: #"^"studio-r[1-9][0-9]*-[a-f0-9]{64}"$"#, options: .regularExpression) != nil else { throw AuthoringFailure("ETAG_INVALID") }
        boundedExportBusy = true; activeRequests += 1
        defer { boundedExportBusy = false; activeRequests -= 1 }
        if let previous = uncertainBoundedExport {
            // An explicit retry first correlates the original operation; it never
            // starts another producer while the previous owner is unresolved.
            _ = try await boundedExportCompletion(previous, allowFailed: true)
            uncertainBoundedExport = nil
        }
        let intent = BoundedExportIntent(requestId: UUID().uuidString.lowercased(), exhibitionId: id, etag: etag, generation: current)
        uncertainBoundedExport = intent
        boundedCompletionObservation = nil
        do {
            let received = try await receiveOEXExport(exhibitionId: id, etag: etag, bounded: true,
                                                      requestId: intent.requestId, progress: progress)
            guard received.operationId == intent.requestId else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
            let result = try await boundedExportCompletion(intent)
            guard result.bytes == received.archive.count, result.sha256 == received.archive.sha256 else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
            try Task.checkCancellation()
            uncertainBoundedExport = nil
            boundedCompletionObservation = nil
            return NativeBoundedOEXExport(received.archive)
        } catch {
            // Keep the request identity even when the operation header/response
            // was lost. No error or cancellation is an owner-release assertion.
            throw error
        }
    }

    func retainedBoundedExportOperationId(exhibitionId: String, etag: String) -> String? {
        guard let intent = uncertainBoundedExport, session != nil, intent.generation == generation,
              intent.exhibitionId == exhibitionId, intent.etag == etag else { return nil }
        return intent.requestId
    }

    func retainedBoundedExportCompletionElapsedMilliseconds(exhibitionId: String, etag: String) -> Int? {
        guard let observation = boundedCompletionObservation,
              retainedBoundedExportOperationId(exhibitionId: exhibitionId, etag: etag) == observation.intent.requestId,
              observation.intent.generation == generation else { return nil }
        return observation.elapsedMilliseconds
    }

    private func boundedExportCompletion(_ intent: BoundedExportIntent, allowFailed: Bool = false) async throws -> NativeOEXExportCompletion {
        let path = studioPrefix + "/exhibitions/" + intent.exhibitionId + "/native-oex/exports/" + intent.requestId
        let clock = ContinuousClock(), deadline = ContinuousClock.now.advanced(by: .seconds(30))
        while clock.now < deadline {
            try Task.checkCancellation()
            guard generation == intent.generation, session != nil else { throw AuthoringFailure("NATIVE_OEX_EXPORT_UNCERTAIN") }
            // This endpoint revalidates the complete authority/resource set.
            // Spend only the remaining existing window; pending polls never renew it.
            let remaining = clock.now.duration(to: deadline).components
            let timeout = Double(remaining.seconds) + Double(remaining.attoseconds) / 1e18
            guard timeout > 0 else { break }
            let result: NativeOEXExportCompletion
            do {
                let began = clock.now
                defer {
                    let elapsed = began.duration(to: clock.now).components
                    let milliseconds = Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15
                    boundedCompletionObservation = (intent, Int(min(60_000, max(0, milliseconds))))
                }
                result = try await request(path, ifMatch: intent.etag, timeout: timeout)
            }
            guard clock.now < deadline else { throw AuthoringFailure("NATIVE_OEX_EXPORT_UNCERTAIN") }
            guard generation == intent.generation, session != nil else { throw AuthoringFailure("NATIVE_OEX_EXPORT_UNCERTAIN") }
            guard result.operationId == intent.requestId else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
            if result.state == "complete" {
                guard result.etag == intent.etag, let count = result.bytes, count > 0,
                      count <= NativeOEXImportFile.boundedMaximumBytes,
                      result.sha256?.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
                return result
            }
            if allowFailed, result.state == "failed", result.etag == nil, result.bytes == nil, result.sha256 == nil { return result }
            guard result.state == "pending", result.etag == nil, result.bytes == nil, result.sha256 == nil else {
                throw AuthoringFailure("NATIVE_OEX_EXPORT_UNCERTAIN")
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        throw AuthoringFailure("NATIVE_OEX_EXPORT_UNCERTAIN")
    }

    /// Optional observation uses its own read-only endpoint. Polling must not
    /// acknowledge the terminal receipt that authorizes saving the archive.
    private func observeBoundedExport(exhibitionId: String, operationId: String, etag: String, generation: UInt64,
                                      progress: @MainActor @Sendable (NativeOEXExportProgress) -> Void) async {
        let path = studioPrefix + "/exhibitions/" + exhibitionId + "/native-oex/exports/" + operationId + "/progress"
        let url = base.appendingPathComponent(path)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 3)
        request.setValue(etag, forHTTPHeaderField: "If-Match")
        request.setValue(base.absoluteString, forHTTPHeaderField: "Origin")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        while !Task.isCancelled, self.generation == generation, session != nil {
            do {
                let (bytes, response) = try await transport.bytes(for: request)
                defer { bytes.task.cancel() }
                guard let http = response as? HTTPURLResponse, http.url == url else { return }
                if http.statusCode == 200, http.mimeType == "application/json", http.expectedContentLength <= 4096 {
                    var data = Data()
                    for try await byte in bytes {
                        guard data.count < 4096 else { return }
                        data.append(byte)
                    }
                    let status = try JSONDecoder().decode(NativeOEXPreparationStatus.self, from: data)
                    if !Task.isCancelled, self.generation == generation, status.operationId == operationId,
                       let update = status.update { await progress(update) }
                } else if http.statusCode != 404 {
                    return
                }
                try await Task.sleep(for: .milliseconds(500))
            } catch {
                return
            }
        }
    }

    private func receiveOEXExport(exhibitionId: String, etag: String, bounded: Bool, requestId: String? = nil,
                                  progress: (@MainActor @Sendable (NativeOEXExportProgress) -> Void)?) async throws -> NativeOEXExportResponse {
        guard !authenticationBusy, let session else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        guard etag.range(of: #"^"studio-r[1-9][0-9]*-[a-f0-9]{64}"$"#, options: .regularExpression) != nil else { throw AuthoringFailure("ETAG_INVALID") }
        let id = try identifier(exhibitionId)
        let url = base.appendingPathComponent(studioPrefix + "/exhibitions/" + id + (bounded ? "/native-oex/export" : "/oex/export"))
        activeRequests += 1
        defer { activeRequests -= 1 }
        let current = generation
        var request = URLRequest(url: url, timeoutInterval: 120)
        request.httpMethod = "POST"
        if bounded {
            struct Input: Encodable { let requestId: String }
            request.httpBody = try encoded(Input(requestId: identifier(requestId ?? "")))
        } else { request.httpBody = Data("{}".utf8) }
        request.setValue(base.absoluteString, forHTTPHeaderField: "Origin")
        request.setValue(session.csrfToken, forHTTPHeaderField: "x-csrf-token")
        request.setValue(etag, forHTTPHeaderField: "If-Match")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/vnd.exhibitos.oex+zip", forHTTPHeaderField: "Accept")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        let observer: Task<Void, Never>?
        if bounded, let requestId, let progress {
            observer = Task { await observeBoundedExport(exhibitionId: id, operationId: requestId, etag: etag,
                                                         generation: current, progress: progress) }
        } else {
            observer = nil
        }
        defer { observer?.cancel() }
        let (bytes, response) = try await transport.bytes(for: request)
        observer?.cancel()
        defer { bytes.task.cancel() } // also cancels early header/size rejection
        guard let http = response as? HTTPURLResponse, http.url == url else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
        let success = http.statusCode == 200
        let limit = success ? (bounded ? NativeOEXImportFile.boundedMaximumBytes : NativeOEXArchive.maximumBytes) : 64 * 1024
        guard http.expectedContentLength <= Int64(limit) else { throw AuthoringFailure(success ? (bounded ? "NATIVE_OEX_EXPORT_LIMIT" : "OEX_LIMIT") : "RESPONSE_LIMIT") }
        var expectedSHA256: String?
        var operationId: String?
        if success {
            if bounded {
                let digest = http.value(forHTTPHeaderField: "X-ExhibitOS-OEX-SHA256") ?? ""
                let rawLength = http.value(forHTTPHeaderField: "Content-Length") ?? ""
                let cache = (http.value(forHTTPHeaderField: "Cache-Control") ?? "").lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                guard let length = Int64(rawLength), length > 0, String(length) == rawLength,
                      length == http.expectedContentLength, length <= Int64(limit),
                      http.value(forHTTPHeaderField: "Transfer-Encoding") == nil, cache.contains("no-store"),
                      http.value(forHTTPHeaderField: "X-ExhibitOS-OEX-Profile") == "bounded-file-v1",
                      digest.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
                let rawOperation = http.value(forHTTPHeaderField: "X-ExhibitOS-OEX-Operation") ?? ""
                guard let uuid = UUID(uuidString: rawOperation), uuid.uuidString.lowercased() == rawOperation,
                      rawOperation == requestId else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
                expectedSHA256 = digest; operationId = rawOperation
            }
            guard http.mimeType?.lowercased() == NativeOEXArchive.mime,
                  http.value(forHTTPHeaderField: "Content-Encoding").map({ $0.lowercased() == "identity" }) ?? true else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
        }
        if !success {
            var data = Data()
            for try await byte in bytes {
                try Task.checkCancellation()
                guard data.count < limit else { throw AuthoringFailure("RESPONSE_LIMIT") }
                data.append(byte)
            }
            guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
            let code = (try? JSONDecoder().decode(APIErrorEnvelope.self, from: data).code) ?? "REQUEST_FAILED"
            if bounded, (400..<500).contains(http.statusCode),
               let requestId, uncertainBoundedExport?.requestId == requestId,
               http.value(forHTTPHeaderField: "X-ExhibitOS-OEX-Operation") == requestId,
               http.value(forHTTPHeaderField: "X-ExhibitOS-OEX-Admission") == "attempt-not-admitted" {
                uncertainBoundedExport = nil
            }
            if http.statusCode == 401 { generation &+= 1; clear() }
            throw AuthoringFailure(code.range(of: "^[A-Z0-9_]{1,80}$", options: .regularExpression) == nil ? "REQUEST_FAILED" : code, status: http.statusCode)
        }
        let writer = try OEXArchiveWriter(limit: limit)
        let total = http.expectedContentLength > 0 ? Int(http.expectedContentLength) : nil
        let clock = ContinuousClock()
        var lastUpdate = clock.now
        await progress?(.receiving(bytes: 0, total: total))
        var chunk = Data(); chunk.reserveCapacity(256 * 1024)
        try await withTaskCancellationHandler {
            for try await byte in bytes {
                try Task.checkCancellation()
                guard writer.count + chunk.count < limit else { throw AuthoringFailure(bounded ? "NATIVE_OEX_EXPORT_LIMIT" : "OEX_LIMIT") }
                chunk.append(byte)
                if chunk.count == 256 * 1024 {
                    try writer.append(chunk); chunk.removeAll(keepingCapacity: true)
                    if progress != nil, total.map({ writer.count <= $0 }) ?? true,
                       lastUpdate.duration(to: clock.now) >= .milliseconds(125) {
                        lastUpdate = clock.now
                        await progress?(.receiving(bytes: writer.count, total: total))
                    }
                }
            }
            if !chunk.isEmpty { try writer.append(chunk) }
        } onCancel: { bytes.task.cancel() }
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard http.expectedContentLength < 0 || Int64(writer.count) == http.expectedContentLength else { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
        await progress?(.receiving(bytes: writer.count, total: total))
        await progress?(.verifying)
        let staged = try writer.finish()
        if bounded, staged.sha256 != expectedSHA256 { throw AuthoringFailure("OEX_RESPONSE_INVALID") }
        return NativeOEXExportResponse(archive: staged, operationId: operationId)
    }

    /// Reuses the server's scoped OEX import and idempotent request ID. No
    /// credentials, local file paths or archive bytes enter the native helper.
    public func createOEXImport(requestId: String, bytes: Int, sha256: String) async throws -> NativeOEXImportJob {
        struct Body: Encodable { let requestId: String; let bytes: Int; let sha256: String }
        guard bytes > 0, bytes <= NativeOEXArchive.maximumBytes,
              sha256.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else { throw AuthoringFailure("OEX_IMPORT_INVALID") }
        let body = Body(requestId: try identifier(requestId), bytes: bytes, sha256: sha256)
        let job: NativeOEXImportJob = try await request("/api/v1/tenants/\(tenant)/oex/imports", method: "POST", body: encoded(body))
        return try job.checked()
    }
    public func oexImportJob(_ id: String) async throws -> NativeOEXImportJob {
        let job: NativeOEXImportJob = try await request("/api/v1/tenants/\(tenant)/oex/imports/\(identifier(id))")
        return try job.checked()
    }
    /// Preserve the supported importer's full receipt/idMap without inventing
    /// fields absent from older runtimes or exposing local session credentials.
    public func oexImportReceipt(_ id: String) async throws -> DocumentValue {
        try await request("/api/v1/tenants/\(tenant)/oex/imports/\(identifier(id))")
    }
    public func uploadOEXImport(_ id: String, archive: NativeOEXArchive) async throws {
        struct Receipt: Decodable { let received: Int }
        let receipt: Receipt = try await request("/api/v1/tenants/\(tenant)/oex/imports/\(identifier(id))/bytes", method: "PUT", bodyFile: archive.fileURL, bodyLength: archive.count, contentType: "application/octet-stream", timeout: 120)
        guard receipt.received == archive.count else { throw AuthoringFailure("OEX_IMPORT_RESPONSE_INVALID") }
    }
    /// Inactive selected-profile client. A live Session capability and server
    /// writer exclusion must be established before a caller may use this.
    public func createBoundedOEXImport(requestId: String, archive: NativeOEXArchive) async throws -> NativeBoundedOEXJob {
        struct Body: Encodable { let requestId: String; let bytes: Int; let sha256: String }
        guard archive.count > 0, archive.count <= NativeOEXImportFile.boundedMaximumBytes,
              archive.sha256.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else { throw AuthoringFailure("OEX_IMPORT_INVALID") }
        let body = Body(requestId: try identifier(requestId), bytes: archive.count, sha256: archive.sha256)
        let job: NativeBoundedOEXJob = try await request("/api/v1/tenants/\(tenant)/native-oex/imports", method: "POST", body: encoded(body))
        guard try identifier(job.id) == job.id, job.state == "uploading" else { throw AuthoringFailure("OEX_IMPORT_RESPONSE_INVALID") }
        return job
    }
    /// Each immutable retry resends the exact same snapshot segment. A verified
    /// upload is not an import, commit, or permission to release its resources.
    public func uploadBoundedOEXImport(_ id: String, archive: NativeOEXArchive) async throws {
        try await uploadBoundedOEXImport(id, archive: archive, observe: nil)
    }
    public func uploadBoundedOEXImport(_ id: String, archive: NativeOEXArchive, observe: NativeOEXUploadObservation?) async throws {
        struct ChunkReceipt: Decodable { let index: Int; let received: Int }
        let job = try identifier(id), current = generation, chunkSize = 16 * 1024 * 1024
        guard archive.count > 0, archive.count <= NativeOEXImportFile.boundedMaximumBytes, session != nil else { throw AuthoringFailure("OEX_IMPORT_INVALID") }
        let chunks = (archive.count + chunkSize - 1) / chunkSize
        var verifiedBytes = 0
        for index in 0..<chunks {
            try Task.checkCancellation()
            guard generation == current, session != nil else { throw AuthoringFailure("OEX_IMPORT_SCOPE_CHANGED") }
            let bytes = try archive.boundedChunk(index: index)
            let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            let receipt: ChunkReceipt = try await request("/api/v1/tenants/\(tenant)/native-oex/imports/\(job)/chunks/\(index)", method: "PUT", body: bytes, contentType: "application/octet-stream", chunkSHA256: hash, timeout: 120)
            guard generation == current, receipt.index == index, receipt.received == bytes.count else { throw AuthoringFailure("OEX_IMPORT_RESPONSE_INVALID") }
            verifiedBytes += receipt.received
            await observe?(verifiedBytes, archive.count)
        }
    }
    public func queueBoundedOEXImport(_ id: String) async throws -> NativeBoundedOEXJob {
        let job = try identifier(id), current = generation
        let result: NativeBoundedOEXJob = try await request("/api/v1/tenants/\(tenant)/native-oex/imports/\(job)/queue", method: "POST", body: Data("{}".utf8), timeout: 120)
        guard generation == current, (try identifier(result.id)) == job, result.state == "queued" else { throw AuthoringFailure("OEX_IMPORT_RESPONSE_INVALID") }
        return result
    }
    public func oexImportAction(_ id: String, action: String) async throws -> NativeOEXImportJob {
        guard ["complete", "retry", "cancel"].contains(action) else { throw AuthoringFailure("OEX_IMPORT_INVALID") }
        let job: NativeOEXImportJob = try await request("/api/v1/tenants/\(tenant)/oex/imports/\(identifier(id))/\(action)", method: "POST", body: Data("{}".utf8))
        return try job.checked()
    }
    public func studioArtwork(_ id: String) async throws -> NativeStudioArtwork {
        let id = try identifier(id)
        let response: NativeStudioArtwork = try await request(studioPrefix + "/artworks/" + id)
        guard response.artwork["id"].string?.lowercased() == id,
              response.artwork["extensions"]["org.exhibitos.studio/cms"]["tenantId"].string?.lowercased() == tenant,
              response.previewUrl == prefix + "/artworks/" + id + "/preview" else { throw AuthoringFailure("ARTWORK_SCOPE_CHANGED") }
        return response
    }
    /// The independently verified B049 payload; discovery is not admission.
    public nonisolated static func supportsGPUModelPreparationRuntime(manifestSHA256: String?, ready: Bool) -> Bool {
        ready && manifestSHA256 == "0b56a5e6701f2f4f6eccf08ba89d552dea9fac9a28bc3513b92a09418cb51b8e"
    }

    public var admitsGPUModelPreparation: Bool {
        nativeSession && !authenticationBusy
            && Self.supportsGPUModelPreparationRuntime(manifestSHA256: nativeRuntimeManifestSHA256, ready: true)
            && session?.nativeGpuModelPreparationProfile == NativeGPUModelPreparation.profile
    }

    private var canObserveOwnedGPUModelPreparation: Bool {
        nativeSession && !authenticationBusy && session != nil
    }

    /// Shares the already-authenticated cookie only with an admitted, freshly
    /// reviewed GPU preview; never requests or rotates a second local session.
    public func gpuPreviewCredentials(for expected: AuthoringSession, transfer: NativeGPUModelPreparationTransfer) async throws -> LocalAuthoringSession {
        guard admitsGPUModelPreparation, let current = session, let id = transfer.jobId,
              current.userId == expected.userId, current.tenantId == expected.tenantId,
              current.role == expected.role, current.csrfToken == expected.csrfToken, current.expiresAt == expected.expiresAt,
              transfer.tenantId.lowercased() == current.tenantId.lowercased(), transfer.principalId.lowercased() == current.userId.lowercased(),
              let credentials = localRendererCredentials, credentials.tenantId.lowercased() == current.tenantId.lowercased(),
              credentials.principalId.lowercased() == current.userId.lowercased(), credentials.origin == base.absoluteString else {
            throw AuthoringFailure("GPU_MODEL_PREPARATION_UNAVAILABLE")
        }
        let heldGeneration = generation
        _ = try await reviewGPUModelPreparation(id, artworkId: transfer.artworkId, input: transfer.request)
        guard generation == heldGeneration, admitsGPUModelPreparation, let held = session,
              held.userId == current.userId, held.tenantId == current.tenantId, held.role == current.role,
              held.csrfToken == current.csrfToken, held.expiresAt == current.expiresAt else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return credentials
    }

    private func checkedGPUJob(_ raw: DocumentValue, artworkId: String,
                               input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelPreparationJob {
        let current = generation
        var verified: String?
        if raw["gpuPreparation"]["status"] == .string("ready") {
            guard let jobID = raw["id"].string else { throw NativeGPUModelPreparation.invalid() }
            let review: DocumentValue = try await request(prefix + "/artworks/" + (try identifier(artworkId))
                + "/gpu-preparations/" + (try identifier(jobID)) + "/review")
            guard generation == current, review["serverReceipt"] == raw["gpuPreparation"]["serverReceipt"],
                  review["source"] == raw["gpuPreparation"]["source"], review["candidate"] == raw["gpuPreparation"]["candidate"],
                  review["jobId"] == raw["id"], review["artworkId"].string?.lowercased() == artworkId.lowercased(),
                  review["receiptSHA256"] == review["serverReceipt"]["sha256"] else { throw NativeGPUModelPreparation.invalid() }
            verified = review["receiptSHA256"].string
        }
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try NativeGPUModelPreparationJob(raw, artworkId: artworkId, request: input, verifiedReceiptSHA256: verified)
    }

    public func createGPUModelPreparation(artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelPreparationJob {
        guard admitsGPUModelPreparation else { throw AuthoringFailure("GPU_MODEL_PREPARATION_UNAVAILABLE") }
        let current = generation, artworkId = try identifier(artworkId)
        let full = try await artwork(artworkId)
        guard generation == current, admitsGPUModelPreparation, input.matchesApprovedSource(full, artworkId: artworkId) else {
            throw AuthoringFailure("GPU_MODEL_PREPARATION_CONTEXT_CHANGED")
        }
        let raw: DocumentValue = try await request(prefix + "/artworks/" + artworkId + "/compact-preparations", method: "POST", body: encoded(input))
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try await checkedGPUJob(raw, artworkId: artworkId, input: input)
    }

    /// Submit a newly journaled intent; the returned ID alone is not a receipt.
    public func createGPUModelPreparationIdentity(artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelJobIdentity {
        guard admitsGPUModelPreparation, input.valid else { throw AuthoringFailure("GPU_MODEL_PREPARATION_UNAVAILABLE") }
        let current = generation, artworkId = try identifier(artworkId)
        let full = try await artwork(artworkId)
        guard generation == current, admitsGPUModelPreparation, input.matchesApprovedSource(full, artworkId: artworkId) else {
            throw AuthoringFailure("GPU_MODEL_PREPARATION_CONTEXT_CHANGED")
        }
        let raw: DocumentValue = try await request(prefix + "/artworks/" + artworkId + "/compact-preparations", method: "POST", body: encoded(input))
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try NativeGPUModelJobIdentity(raw, input: input)
    }

    /// A server-enforced read-only lookup for an already-journaled request.
    /// Nil is only a point-in-time absence, never a worker-drain receipt.
    public func recoverGPUModelPreparationIdentity(artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelJobIdentity? {
        guard canObserveOwnedGPUModelPreparation, input.valid else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        let current = generation, artworkId = try identifier(artworkId)
        let raw: DocumentValue = try await request(prefix + "/artworks/" + artworkId + "/gpu-preparations/recover", method: "POST", body: encoded(input))
        guard generation == current,
              NativeGPUModelPreparation.exact(raw, ["artworkId", "operationID", "generation", "job"]),
              NativeGPUModelPreparation.sameID(raw["artworkId"].string, artworkId),
              raw["operationID"] == .string(input.idempotencyKey), raw["generation"] == .string(input.generation) else {
            throw NativeGPUModelPreparation.invalid()
        }
        return raw["job"] == .null ? nil : try NativeGPUModelJobIdentity(raw["job"], input: input, observesHistoricalFailed: true)
    }

    public func gpuModelPreparationJob(_ id: String, artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelPreparationJob {
        guard canObserveOwnedGPUModelPreparation else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        let current = generation, id = try identifier(id), artworkId = try identifier(artworkId)
        let raw: DocumentValue = try await request("/api/v1/tenants/\(tenant)/imports/" + id)
        guard generation == current, raw["id"].string?.lowercased() == id else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try await checkedGPUJob(raw, artworkId: artworkId, input: input)
    }

    public func cancelGPUModelPreparation(_ id: String, artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelPreparationJob {
        // Server permits owner cancellation even when source authority is lost;
        // requiring a preflight status read would defeat that recovery path.
        guard canObserveOwnedGPUModelPreparation else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        let current = generation
        let raw: DocumentValue = try await request("/api/v1/tenants/\(tenant)/imports/" + (try identifier(id)) + "/cancel", method: "POST", body: Data("{}".utf8))
        guard generation == current, raw["id"].string?.lowercased() == id.lowercased() else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let job = try await checkedGPUJob(raw, artworkId: artworkId, input: input)
        guard job.value["state"] == .string("cancelled") else { throw NativeGPUModelPreparation.invalid() }
        return job
    }

    public func retryGPUModelPreparation(_ id: String, artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelPreparationJob {
        guard admitsGPUModelPreparation else { throw AuthoringFailure("GPU_MODEL_PREPARATION_UNAVAILABLE") }
        let current = generation
        let prior = try await gpuModelPreparationJob(id, artworkId: artworkId, input: input)
        guard prior.value["state"] == .string("failed"), prior.value["gpuPreparation"]["workerDrained"] == .bool(true),
              let attempts = prior.value["attempts"].integer, attempts < 5 else { throw AuthoringFailure("IMPORT_DRAIN_PENDING") }
        let raw: DocumentValue = try await request("/api/v1/tenants/\(tenant)/imports/" + (try identifier(id)) + "/retry", method: "POST", body: Data("{}".utf8))
        guard generation == current, admitsGPUModelPreparation, raw["id"].string?.lowercased() == id.lowercased() else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try await checkedGPUJob(raw, artworkId: artworkId, input: input)
    }

    public func reviewGPUModelPreparation(_ id: String, artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelReview {
        guard admitsGPUModelPreparation else { throw AuthoringFailure("GPU_MODEL_PREPARATION_UNAVAILABLE") }
        let current = generation
        let job = try await gpuModelPreparationJob(id, artworkId: artworkId, input: input)
        let raw: DocumentValue = try await request(prefix + "/artworks/" + (try identifier(artworkId)) + "/gpu-preparations/" + (try identifier(id)) + "/review")
        guard generation == current, admitsGPUModelPreparation else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try NativeGPUModelReview(raw, artworkId: artworkId, request: input, job: job)
    }

    public func gpuModelSelection(artworkId: String) async throws -> NativeGPUModelSelectionReadback {
        guard canObserveOwnedGPUModelPreparation else { throw AuthoringFailure("AUTH_REQUIRED", status: 401) }
        let raw: DocumentValue = try await request(prefix + "/artworks/" + (try identifier(artworkId)) + "/gpu-preparations/selection")
        return try NativeGPUModelSelectionReadback(raw, artworkId: artworkId)
    }

    public func gpuModelCandidate(_ id: String, artworkId: String, input: NativeGPUModelPreparationRequest) async throws -> NativeGPUModelCandidate {
        let current = generation
        let review = try await reviewGPUModelPreparation(id, artworkId: artworkId, input: input)
        guard let receipt = review.value["receiptSHA256"].string, let hash = review.value["candidate"]["sha256"].string,
              let count = review.value["candidate"]["bytes"].integer, (28...33_554_432).contains(count) else { throw NativeGPUModelPreparation.invalid() }
        let path = prefix + "/artworks/" + (try identifier(artworkId)) + "/gpu-preparations/" + (try identifier(id))
            + "/model?receiptSHA256=" + receipt + "&candidateSHA256=" + hash
        guard let url = URL(string: path, relativeTo: base)?.absoluteURL, url.host == "127.0.0.1", url.port == base.port,
              url.scheme == "http", generation == current, admitsGPUModelPreparation else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        activeRequests += 1
        defer { activeRequests -= 1 }
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.setValue("model/gltf-binary", forHTTPHeaderField: "Accept")
        req.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        req.setValue(base.absoluteString, forHTTPHeaderField: "Origin")
        let (bytes, response) = try await transport.bytes(for: req)
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse, http.url == url, http.statusCode == 200,
              http.mimeType?.lowercased() == "model/gltf-binary", http.value(forHTTPHeaderField: "x-exhibitos-sha256") == hash,
              http.value(forHTTPHeaderField: "x-exhibitos-receipt-sha256") == receipt,
              http.value(forHTTPHeaderField: "Content-Encoding").map({ $0.lowercased() == "identity" }) ?? true,
              http.expectedContentLength < 0 || http.expectedContentLength == count else { throw NativeGPUModelPreparation.invalid() }
        var data = Data(); data.reserveCapacity(Int(count))
        try await withTaskCancellationHandler {
            for try await byte in bytes {
                try Task.checkCancellation()
                guard data.count < Int(count) else { throw NativeGPUModelPreparation.invalid() }
                data.append(byte)
            }
        } onCancel: { bytes.task.cancel() }
        guard generation == current, admitsGPUModelPreparation, data.count == Int(count), nativeImportSHA256(data) == hash else { throw NativeGPUModelPreparation.invalid() }
        return NativeGPUModelCandidate(artworkId: artworkId, jobId: id, receiptSHA256: receipt, candidateSHA256: hash, data: data)
    }

    /// The package-only authority is minted by the currently visible preview
    /// after a verified draw. It cannot be reconstructed from a CLI or JSON.
    package func approveGPUModelPreparation(transfer: NativeGPUModelPreparationTransfer,
        authority: NativeGPUPreviewApprovalAuthority) async throws -> NativeGPUModelApprovalResult {
        defer { authority.finish() }
        guard admitsGPUModelPreparation, let session, let id = transfer.jobId,
              let manifest = nativeRuntimeManifestSHA256 else { throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED") }
        let current = generation
        let job = try await gpuModelPreparationJob(id, artworkId: transfer.artworkId, input: transfer.request)
        let review = try await reviewGPUModelPreparation(id, artworkId: transfer.artworkId, input: transfer.request)
        let approval = try NativeGPUModelApprovalRequest(review: review, request: transfer.request)
        guard generation == current, admitsGPUModelPreparation, let live = self.session,
              live.userId == session.userId, live.tenantId == session.tenantId, live.role == session.role,
              live.csrfToken == session.csrfToken, live.expiresAt == session.expiresAt,
              authority.matches(transfer: transfer, session: live, manifest: manifest, review: review) else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        do {
            let raw: DocumentValue = try await request(prefix + "/artworks/" + (try identifier(transfer.artworkId)) + "/gpu-preparations/approve",
                method: "POST", body: encoded(approval), gpuApprovalFence: (current, authority))
            guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
            let result = try NativeGPUModelApprovalResult(raw, artworkId: transfer.artworkId, job: job, request: transfer.request)
            let readback = try await gpuModelSelection(artworkId: transfer.artworkId)
            guard generation == current, readback.selection == result.selection,
                  transfer.permitsClearingSelected(job, selection: readback.selection) else { throw AuthoringFailure("GPU_MODEL_PREPARATION_CONTEXT_CHANGED") }
            let full = try await artwork(transfer.artworkId)
            guard generation == current, full.approvedRevision == transfer.request.revision + 1,
                  full.approvedAssetId?.lowercased() == transfer.request.assetId.lowercased() else { throw AuthoringFailure("GPU_MODEL_PREPARATION_CONTEXT_CHANGED") }
            return result
        } catch {
            if authority.wasDispatched { throw AuthoringFailure("GPU_APPROVAL_OUTCOME_UNKNOWN") }
            throw error
        }
    }

    /// Readback after a lost response never dispatches another mutation.
    package func reconcileGPUModelApproval(transfer: NativeGPUModelPreparationTransfer) async throws -> Bool {
        guard let id = transfer.jobId else { throw AuthoringFailure("GPU_MODEL_PREPARATION_CONTEXT_CHANGED") }
        let current = generation
        let job = try await gpuModelPreparationJob(id, artworkId: transfer.artworkId, input: transfer.request)
        let selection = try await gpuModelSelection(artworkId: transfer.artworkId)
        guard generation == current, transfer.permitsClearingSelected(job, selection: selection.selection) else { return false }
        let full = try await artwork(transfer.artworkId)
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return full.approvedRevision == transfer.request.revision + 1
            && full.approvedAssetId?.lowercased() == transfer.request.assetId.lowercased()
    }

    public var admitsCompactModelVariant: Bool {
        nativeSession && !authenticationBusy && admitsRequiredModelPreparation
            && session?.compactModelVariantProfile == NativeCompactModelVariantRequest.profile
    }

    /// Persist the exact request before calling create. Repeating the same
    /// operation and generation observes the same server job without upload.
    public func createCompactModelVariant(artworkId: String, input: NativeCompactModelVariantRequest) async throws
        -> NativeCompactModelVariantJob {
        guard admitsCompactModelVariant else { throw AuthoringFailure("IMPORT_MODEL_UNAVAILABLE") }
        let current = generation, artworkId = try identifier(artworkId)
        let full = try await artwork(artworkId)
        let approved = try await studioArtwork(artworkId).artwork
        guard generation == current, admitsCompactModelVariant else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard input.matchesFull(full, artworkId: artworkId, revision: input.revision),
              approved["revision"].integer == Int64(input.revision),
              approved["primaryAssetId"].string == input.assetId,
              approved["extensions"]["org.exhibitos.viewer/lod"] == .null else {
            throw AuthoringFailure("COMPACT_VARIANT_CONTEXT_CHANGED")
        }
        let path = prefix + "/artworks/" + artworkId + "/compact-preparations"
        let job: NativeCompactModelVariantJob = try await request(path, method: "POST", body: encoded(input))
        guard generation == current else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try job.check(request: input, artworkId: artworkId)
        return job
    }

    public func compactModelVariantJob(_ id: String, artworkId: String, input: NativeCompactModelVariantRequest) async throws
        -> NativeCompactModelVariantJob {
        guard admitsCompactModelVariant else { throw AuthoringFailure("IMPORT_MODEL_UNAVAILABLE") }
        let current = generation, id = try identifier(id), artworkId = try identifier(artworkId)
        let job: NativeCompactModelVariantJob = try await request("/api/v1/tenants/\(tenant)/imports/\(id)")
        guard generation == current, job.id == id else { throw AuthoringFailure("COMPACT_VARIANT_RECEIPT_INVALID") }
        try job.check(request: input, artworkId: artworkId)
        return job
    }

    public func changeCompactModelVariant(_ action: NativeImportAction, jobId: String, artworkId: String,
                                          input: NativeCompactModelVariantRequest) async throws -> NativeCompactModelVariantJob {
        let current = generation
        let prior = try await compactModelVariantJob(jobId, artworkId: artworkId, input: input)
        switch action {
        case .retry:
            guard prior.state == "failed", prior.modelPreparation.workerDrained, prior.attempts < 5 else {
                throw AuthoringFailure("IMPORT_DRAIN_PENDING")
            }
        case .cancel:
            if prior.state == "cancelled" { return prior }
            guard ["queued", "processing", "failed"].contains(prior.state) else {
                throw AuthoringFailure("IMPORT_ACTIVE")
            }
        case .complete:
            throw AuthoringFailure("IMPORT_MODEL_UNAVAILABLE")
        }
        guard generation == current, admitsCompactModelVariant else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let result: NativeCompactModelVariantJob = try await request(
            "/api/v1/tenants/\(tenant)/imports/\(prior.id)/" + action.rawValue,
            method: "POST", body: Data("{}".utf8))
        guard generation == current, result.id == prior.id else { throw AuthoringFailure("COMPACT_VARIANT_RECEIPT_INVALID") }
        try result.check(request: input, artworkId: artworkId)
        return result
    }

    public func verifyApprovedCompactModelVariant(artworkId: String, jobId: String,
                                                   input: NativeCompactModelVariantRequest) async throws -> NativeArtwork {
        let current = generation
        let job = try await compactModelVariantJob(jobId, artworkId: artworkId, input: input)
        let refreshed = try await artwork(artworkId)
        let studio = try await studioArtwork(artworkId)
        guard generation == current, let receipt = job.modelPreparation.serverReceipt,
              input.matchesFull(refreshed, artworkId: artworkId, revision: input.revision + 1),
              refreshed.assets.contains(where: receipt.coarse.matches) else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        let artwork = studio.artwork
        let lod = artwork["extensions"]["org.exhibitos.viewer/lod"]
        let variants = lod["variants"].items ?? []
        guard artwork["id"].string == artworkId, artwork["revision"].integer == Int64(refreshed.revision),
              artwork["primaryAssetId"].string == input.assetId, lod["profile"].string == receipt.publicationProfile,
              variants.count == 2, variants.contains(where: { $0["detail"] == .string("full") && $0["assetId"].string == input.assetId }),
              variants.contains(where: { $0["detail"] == .string("coarse") && $0["assetId"].string == receipt.coarse.assetId })
        else { throw AuthoringFailure("COMPACT_VARIANT_RECEIPT_INVALID") }
        return refreshed
    }

    public func approveCompactModelVariant(artworkId: String, jobId: String, input: NativeCompactModelVariantRequest) async throws
        -> NativeCompactModelVariantApproval {
        guard admitsCompactModelVariant else { throw AuthoringFailure("IMPORT_MODEL_UNAVAILABLE") }
        struct Approval: Encodable { let revision: Int; let jobId: String }
        let current = generation, artworkId = try identifier(artworkId)
        let job = try await compactModelVariantJob(jobId, artworkId: artworkId, input: input)
        let full = try await artwork(artworkId)
        guard generation == current, admitsCompactModelVariant else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard let receipt = job.modelPreparation.serverReceipt,
              (full.revision == input.revision || full.revision == input.revision + 1),
              input.matchesFull(full, artworkId: artworkId, revision: full.revision),
              full.assets.contains(where: receipt.coarse.matches) else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        let path = prefix + "/artworks/" + artworkId + "/compact-preparations/approve"
        let approval: NativeCompactModelVariantApproval = try await request(
            path, method: "POST", body: encoded(Approval(revision: input.revision, jobId: job.id)))
        let refreshed = try await verifyApprovedCompactModelVariant(artworkId: artworkId, jobId: job.id, input: input)
        guard generation == current, approval.artworkId == artworkId, approval.jobId == job.id,
              approval.revision == input.revision + 1, approval.receiptSHA256 == receipt.sha256,
              refreshed.metadata == full.metadata else {
            throw AuthoringFailure("COMPACT_VARIANT_RECEIPT_INVALID")
        }
        return approval
    }

    public func importJob(_ id: String) async throws -> NativeImportJob {
        try await request("/api/v1/tenants/\(tenant)/imports/" + identifier(id))
    }
    public var admitsRequiredModelPreparation: Bool {
        session?.modelPreparationProfile == NativeModelPreparationIntent.profile
    }
    public var admitsModelOriginalInspection: Bool {
        admitsRequiredModelPreparation && session?.modelOriginalInspectionProfile == NativeModelOriginalInspection.profile
    }

    nonisolated static func supportsLargeModelRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == "d9ccc2d90985981279b5e3d49835cd5675a91589aabedc838d100c63e95da8fa"
            || manifest == "31d6f02f26aab8ce736d41ccf4148139587f9880336471afd4beaca995dfbc7d"
        #else
        false
        #endif
    }

    public var admitsLargeModelPreparation: Bool {
        nativeSession && !authenticationBusy && largeModelRuntimeQualified && admitsRequiredModelPreparation
            && session?.nativeLargeModelPreparationProfile == NativeModelPreparationIntent.largeProfile
    }

    public func inspectModelOriginal(_ file: ImportFileSnapshot) async throws -> NativeModelOriginalInspection {
        let large = file.data.count > ImportFileSnapshot.limit
        guard admitsModelOriginalInspection, file.mime == "model/gltf-binary", file.data.count >= 28,
              !large || (admitsLargeModelPreparation && file.data.count <= NativeModelPreparationIntent.largeSourceLimit) else {
            throw AuthoringFailure("IMPORT_MODEL_UNAVAILABLE")
        }
        let route = large ? "large-model-inspection" : "model-inspection"
        let inspection: NativeModelOriginalInspection = try await request(
            "/api/v1/tenants/\(tenant)/imports/" + route,
            method: "POST", body: file.data, contentType: "application/octet-stream")
        try inspection.check(file: file, large: large)
        return inspection
    }

    public func createImport(_ input: NativeImportIntent) async throws -> NativeImportJob {
        if let preparation = input.productImagePreparation {
            return try await createProductImageImport(input, preparation: preparation)
        }
        if let hayes = input.hayesOriginal {
            guard nativeSession, hayesOriginalRuntimeQualified, hayes.matches(input) else {
                throw AuthoringFailure("HAYES_OPERATION_UNAVAILABLE")
            }
            struct Create: Encodable {
                let artworkId: String
                let artworkRevision: Int
                let displayReferenceSha256: String
                let idempotencyKey: String
            }
            struct Created: Decodable, Sendable { let id: String; let state: String }
            let requestGeneration = generation
            let result: Created = try await request("/api/v1/tenants/\(tenant)/imports/native-hayes-original", method: "POST",
                body: encoded(Create(artworkId: try identifier(input.artworkId), artworkRevision: hayes.artworkRevision,
                                     displayReferenceSha256: hayes.displayReferenceSha256, idempotencyKey: try identifier(input.idempotencyKey))))
            let id = try identifier(result.id)
            let job = try await importJob(id)
            guard generation == requestGeneration, try identifier(job.id) == id else {
                throw AuthoringFailure("IMPORT_RECEIPT_INVALID")
            }
            return job
        }
        let ownerLocalCoarse = input.coarsePreparation.map { $0.approvalId == nil } ?? false
        if input.derived?.recipe.colourConversion != nil, !(await admitsICCJPEG(for: input)) {
            throw AuthoringFailure("IMPORT_ICC_UNAVAILABLE")
        }
        if let preparation = input.modelPreparation {
            guard preparation.isLarge ? admitsLargeModelPreparation : admitsRequiredModelPreparation else {
                throw AuthoringFailure("IMPORT_MODEL_UNAVAILABLE")
            }
            guard preparation.matches(input) else { throw AuthoringFailure("IMPORT_INPUT_INVALID") }
        }
        if let coarse = input.coarsePreparation {
            guard nativeSession, ownerLocalCoarse ? admitsOwnerLocalOriginalImageCoarse : admitsSameOwnerArtworkReplacement else {
                throw AuthoringFailure("ARTWORK_REPLACEMENT_UNAVAILABLE")
            }
            guard coarse.valid, input.mime == "image/jpeg", input.scaleMeters == 1,
                  input.derived?.recipe.colourConversion != nil, input.modelDerivation == nil else {
                throw AuthoringFailure("IMPORT_INPUT_INVALID")
            }
        }
        let maximumBytes = input.modelPreparation?.isLarge == true
            ? NativeModelPreparationIntent.largeSourceLimit : ImportFileSnapshot.limit
        guard input.bytes > 0, input.bytes <= maximumBytes,
              input.scaleMeters.isFinite, input.scaleMeters > 0, input.scaleMeters <= 1_000_000,
              ((["model/gltf-binary", "image/png"].contains(input.mime) && input.derived == nil)
                || (input.mime == "image/jpeg" && input.derived?.valid == true)),
              input.modelDerivation == nil || (input.mime == "model/gltf-binary" && input.derived == nil
                && input.modelDerivation?.valid == true && input.modelDerivation?.operationID == input.idempotencyKey),
              input.sha256.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil,
              UUID(uuidString: input.idempotencyKey) != nil else { throw AuthoringFailure("IMPORT_INPUT_INVALID") }
        _ = try identifier(input.artworkId)
        let job: NativeImportJob = try await request("/api/v1/tenants/\(tenant)/imports", method: "POST", body: encoded(input))
        if let coarse = input.coarsePreparation {
            guard job.coarsePreparation?.matches(coarse, job: job) == true,
                  job.imagePreparation?.matches(input) == true else {
                throw AuthoringFailure("IMPORT_RECEIPT_INVALID")
            }
        }
        return job
    }
    private func createProductImageImport(_ input: NativeImportIntent,
                                          preparation: NativeProductImagePreparationIntent) async throws -> NativeImportJob {
        guard admitsProductImageIntent(preparation) else {
            throw AuthoringFailure(preparation.isInitialApproval ? "IMAGE_PREPARATION_UNAVAILABLE" : "ARTWORK_REPLACEMENT_UNAVAILABLE")
        }
        guard preparation.matches(input) else { throw AuthoringFailure("IMPORT_INPUT_INVALID") }
        struct Input: Encodable {
            let artworkId: String
            let idempotencyKey: String
            let mime: String
            let sha256: String
            let bytes: Int
            let scaleMeters: Double
            let rights: ArtworkMetadata.Rights
            let coarsePreparation: NativeProductImagePreparationIntent?
            let imagePreparation: NativeProductImagePreparationIntent?
        }
        let current = generation
        let wire = try Input(artworkId: identifier(input.artworkId), idempotencyKey: identifier(input.idempotencyKey),
                             mime: input.mime, sha256: input.sha256, bytes: input.bytes, scaleMeters: input.scaleMeters,
                             rights: input.rights, coarsePreparation: preparation.isFresh ? nil : preparation,
                             imagePreparation: preparation.isFresh ? preparation : nil)
        let job: NativeImportJob = try await request("/api/v1/tenants/\(tenant)/imports", method: "POST", body: encoded(wire))
        guard generation == current, admitsProductImageIntent(preparation),
              job.productImagePreparation?.matches(preparation, job: job) == true else {
            throw AuthoringFailure("IMPORT_RECEIPT_INVALID")
        }
        return job
    }
    public func uploadImport(_ id: String, bytes: Data) async throws {
        guard !bytes.isEmpty, bytes.count <= 32 * 1024 * 1024 else { throw AuthoringFailure("IMPORT_SIZE_INVALID") }
        struct Received: Decodable, Sendable { let received: Int }
        let value: Received = try await request("/api/v1/tenants/\(tenant)/imports/" + identifier(id) + "/bytes", method: "PUT", body: bytes, contentType: "application/octet-stream")
        guard value.received == bytes.count else { throw AuthoringFailure("IMPORT_RECEIPT_INVALID") }
    }
    public func uploadLargeModelImport(_ id: String, bytes: Data) async throws {
        guard admitsLargeModelPreparation, (28...NativeModelPreparationIntent.largeSourceLimit).contains(bytes.count) else {
            throw AuthoringFailure("IMPORT_MODEL_UNAVAILABLE")
        }
        struct Received: Decodable, Sendable { let received: Int }
        let value: Received = try await request("/api/v1/tenants/\(tenant)/imports/" + identifier(id) + "/large-model-bytes",
            method: "PUT", body: bytes, contentType: "application/octet-stream")
        guard value.received == bytes.count else { throw AuthoringFailure("IMPORT_RECEIPT_INVALID") }
    }
    public func uploadDerivedImport(_ id: String, bytes: Data) async throws {
        guard !bytes.isEmpty, bytes.count <= 8_388_608 else { throw AuthoringFailure("IMPORT_SIZE_INVALID") }
        struct Received: Decodable, Sendable { let received: Int }
        let value: Received = try await request("/api/v1/tenants/\(tenant)/imports/" + identifier(id) + "/derived-bytes", method: "PUT", body: bytes, contentType: "application/octet-stream")
        guard value.received == bytes.count else { throw AuthoringFailure("IMPORT_RECEIPT_INVALID") }
    }
    public func importAction(_ id: String, action: NativeImportAction) async throws -> NativeImportJob {
        try await request("/api/v1/tenants/\(tenant)/imports/" + identifier(id) + "/" + action.rawValue, method: "POST", body: Data("{}".utf8))
    }

    private var hasWorkspaceMaterialSession: Bool {
        nativeSession && !authenticationBusy && session?.workspaceMaterialProfile == "workspace-material-intake-v1"
    }

    public var admitsWorkspaceMaterials: Bool {
        workspaceMaterialRuntimeQualified && hasWorkspaceMaterialSession
    }

    var admitsWorkspaceMaterialCatalog: Bool {
        (workspaceMaterialRuntimeQualified || workspaceCatalogReadRuntimeQualified) && hasWorkspaceMaterialSession
    }

    private func workspaceMaterialPath(_ suffix: String, catalogRead: Bool = false) throws -> String {
        guard catalogRead ? admitsWorkspaceMaterialCatalog : admitsWorkspaceMaterials else {
            throw AuthoringFailure("WORKSPACE_MATERIAL_UNAVAILABLE")
        }
        return "/api/v1/tenants/\(tenant)/workspace/" + suffix
    }

    public func createWorkspaceMaterial(_ declaration: WorkspaceMaterialDeclaration) async throws -> WorkspaceMaterialIntake {
        try declaration.check()
        let status: WorkspaceMaterialIntake = try await request(workspaceMaterialPath("material-intakes"),
            method: "POST", body: encoded(declaration))
        try status.check(declaration: declaration)
        return status
    }

    public func workspaceMaterialIntake(_ id: String) async throws -> WorkspaceMaterialIntake {
        let id = try identifier(id)
        let status: WorkspaceMaterialIntake = try await request(workspaceMaterialPath("material-intakes/" + id))
        try status.check(id: id)
        return status
    }

    public func uploadWorkspaceMaterial(_ id: String, role: WorkspaceMaterialRole, snapshot: ImportFileSnapshot) async throws -> WorkspaceMaterialIntake {
        let id = try identifier(id)
        let map = try WorkspaceMaterialMap(snapshot: snapshot, role: role)
        let path = try workspaceMaterialPath("material-intakes/" + id + "/maps/" + role.rawValue)
        let status: WorkspaceMaterialIntake = try await request(path, method: "PUT", body: snapshot.data,
            contentType: "application/octet-stream")
        try status.check(id: id)
        guard status.received[role.rawValue]?.bytes == map.bytes, status.received[role.rawValue]?.sha256 == map.sha256 else {
            throw AuthoringFailure("MATERIAL_RESPONSE_INVALID")
        }
        return status
    }

    public func workspaceMaterialAction(_ id: String, _ action: WorkspaceMaterialIntakeAction) async throws -> WorkspaceMaterialIntake {
        let id = try identifier(id)
        let path = try workspaceMaterialPath("material-intakes/" + id + "/" + action.rawValue)
        let status: WorkspaceMaterialIntake = try await request(path, method: "POST", body: Data("{}".utf8))
        try status.check(id: id)
        return status
    }

    public func workspaceMaterials(cursor: String? = nil) async throws -> AuthoringPage<WorkspaceMaterialSummary> {
        func validCursor(_ value: String) -> Bool {
            value.range(of: "^[A-Za-z0-9_-]{1,128}$", options: .regularExpression) != nil
        }
        guard cursor.map(validCursor) ?? true else { throw AuthoringFailure("INVALID_CURSOR") }
        let path = try workspaceMaterialPath("materials" + (cursor.map { "?cursor=" + $0 } ?? ""), catalogRead: true)
        let page: AuthoringPage<WorkspaceMaterialSummary> = try await request(path)
        guard page.items.count <= 50, page.nextCursor.map(validCursor) ?? true,
              page.items.allSatisfy({ UUID(uuidString: $0.id)?.uuidString.lowercased() == $0.id
                  && (1...2_147_483_647).contains($0.version) && (1...256).contains($0.name.unicodeScalars.count) }) else {
            throw AuthoringFailure("MATERIAL_RESPONSE_INVALID")
        }
        return page
    }

    public func workspaceMaterial(_ id: String, version: Int) async throws -> WorkspaceMaterial {
        let id = try identifier(id)
        let path = try workspaceMaterialVersionPath(id, version: version, catalogRead: true)
        let material: WorkspaceMaterial = try await request(path)
        try material.check()
        guard material.id == id, material.version == version else { throw AuthoringFailure("MATERIAL_RESPONSE_INVALID") }
        return material
    }

    public func workspaceMaterialPreview(_ material: WorkspaceMaterial, role: WorkspaceMaterialRole) async throws -> Data {
        try material.check()
        guard let map = material.maps[role.rawValue] else { throw AuthoringFailure("MATERIAL_MAP_NOT_FOUND") }
        let path = try workspaceMaterialVersionPath(material.id, version: material.version) + "/maps/" + role.rawValue
        return try await floorPreviewFile(.init(path: path, bytes: map.bytes, sha256: map.sha256), requireDigestHeader: true)
    }

    public func prepareWorkspaceFloorMaterial(_ binding: WorkspaceFloorMaterialBinding, in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        try await prepareWorkspaceSurfaceMaterial(binding.surface, in: document)
    }

    public func prepareWorkspaceSurfaceMaterial(_ binding: WorkspaceSurfaceMaterialBinding, in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard binding.surfaceKind == .floor || workspaceWallMaterialRuntimeQualified else {
            throw AuthoringFailure("WORKSPACE_MATERIAL_BINDING_UNSUPPORTED")
        }
        guard admitsWorkspaceMaterials, document.tenantId == tenant, document.principalId == session?.userId else {
            throw AuthoringFailure("WORKSPACE_MATERIAL_UNAVAILABLE")
        }
        guard !document.dirty, let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("WORKSPACE_MATERIAL_SAVED_DRAFT_REQUIRED")
        }
        let heldGeneration = generation
        let policy = try await nativeViewportPolicy(draft.id)
        try SurfaceMaterialTextureRequest.requireEditingPolicy(policy, document: document)
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let material = try await workspaceMaterial(binding.materialId, version: binding.materialVersion)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let multimap = workspaceMaterialMultimapRuntimeQualified
        let next = try binding.applying(material, to: draft, multimap: multimap)
        if let next, policy.boundedProfile == true {
            try await validateNativeViewportEdit(next, etag: etag)
        }
        if multimap || next == nil || policy.boundedProfile != true {
            // The descriptor alone may carry a future or expired display grant.
            // Recheck each 040 map's bytes even when the Studio check verified the descriptor.
            for role in WorkspaceSurfaceMaterialBinding.supportedMapRoles(multimap: multimap)
                where material.maps[role.rawValue] != nil {
                guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
                _ = try await workspaceMaterialPreview(material, role: role)
            }
        }
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    private func workspaceMaterialVersionPath(_ id: String, version: Int, catalogRead: Bool = false) throws -> String {
        guard (1...2_147_483_647).contains(version) else { throw AuthoringFailure("MATERIAL_DECLARATION") }
        return try workspaceMaterialPath("materials/" + identifier(id) + "/versions/" + String(version), catalogRead: catalogRead)
    }
    nonisolated static func supportsOrdinaryPartialWallPortal(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == "803ce4960489551e1a2ac9c84ca7f3a804c2f5e0324e719a590661c457ff2918"
            || supportsCurrentDefaultCatalogueRuntime(manifest: manifest)
        #else
        false
        #endif
    }

    nonisolated static func supportsCurrentDefaultCatalogueRuntime(manifest: String?) -> Bool {
        #if DEBUG && os(macOS)
        manifest == "91833cef7d7cba12423e8feff506dc1fb072d107c1eb63b395d071b3f84e1b98"
            || manifest == "eee0808ab66919d15341327acb80f0055d00224ca12d984926efa526827a4109"
            || manifest == "cd821e1710d12ff5342431e537fde7b576426dfc1d3361ea004175ab51bc8899"
            || manifest == "1afcb72faf53cfc69b22c6460f4457dcd32abd45cb01f470a8594e689af77af9"
            || manifest == "173961831db2972e72d39a94f3bb3f93618fbd576a0c94b4efd944d9e2c3fced"
        #else
        return false
        #endif
    }

    public nonisolated var currentDefaultCatalogueRuntimeQualified: Bool {
        Self.supportsCurrentDefaultCatalogueRuntime(manifest: nativeRuntimeManifestSHA256)
    }

    nonisolated static func supportsDefault119CleanFurnishingRuntime(manifest: String) -> Bool {
        #if DEBUG && os(macOS)
        manifest == "222baa86a2febe5f3129a1adaccc5d554e9d8a92d073c01f875f570d1103a9e7"
        #else
        false
        #endif
    }

    public var admitsWorkspaceFurnishings: Bool {
        workspaceFurnishingRuntimeQualified && nativeSession && !authenticationBusy
            && session?.workspaceFurnishingProfile == "workspace-furnishing-intake-v1"
            && ["admin", "artist", "curator"].contains(session?.role ?? "")
    }

    public nonisolated static func supportsPassiveCeilingRailRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == "f27857e0acce017f8e9594b9b5cb6cba3a1fd9d12168cc000af8efa762f25f26" || manifest == "4931d9d9819541a93eec26f8b0e6b49b91138fee6f324eb3577d862d23042156" || manifest == "abe21aec0226f969d9d22bb297b17f402d7e6d0688f5a600c57088973fb33d56" || manifest == "ac4b4c214179eb74351d1786291d8cab53f5f7b290fca33a4d1090db43b373fd" || manifest == "899c866846127b435794ecc4b07ea8e69328a2432450189ab31eb9b88a43cb59" || manifest == "9d122f7fc6718601c5f7dea1b332dc744c604b6f71c11b32cf6f384c2d87cbc0" || manifest == "9cc5b33143c6fc887e405f96952a8a96c4b17cde573ebf77bc77b8f72c55651b" || manifest == "9e18823be762d34a2f272e0e26550ac6536fb9910b99c02c1a95db7ee3d5934c" || manifest == "227b37233443c437d8efb768b8305df2a32142029cb04f5e42e437d357570d19"
            || manifest == "42477130f6e4c5d8d0e1b73da61421aac42d67e6b3073c1780ae032d5f50b319"
            || manifest == "d81ad0bcbf9a3b5776059693303aabb563b166b12e9728b3266b0b63415b23f8"
            || manifest == "41e741a15bedf72750de1033c3afd462503fc5901100a1660caf14ce25a980a1"
            || manifest == "290fdd125f157e6a7c4578490f33aa205b355772256f1e535e574ffbcb589354"
            || manifest == "7af55e9ecddb2da8a76e5985fbb184e59150ca5b7c799a058cbc7d334bd48a29"
            || manifest == "09eacf46cabcc7564d0ad9dee50bf5c40f398a69667d8886e9558d6db67fdbd1"
            || manifest == "9e74b420d6c2d232294443d6db1e96a5e73828dfe164c7a74cec4e638999eb02"
            || supportsR285ClosingArticulationRuntime(manifest: manifest)
            || supportsR285SettledHayesRuntime(manifest: manifest)
            || supportsCurrentDefaultCatalogueRuntime(manifest: manifest)
        #else
        false
        #endif
    }

    public nonisolated var workspaceCeilingRailRuntimeQualified: Bool {
        Self.supportsPassiveCeilingRailRuntime(manifest: nativeRuntimeManifestSHA256 ?? "")
    }

    public var admitsWorkspaceCeilingRail: Bool {
        admitsWorkspaceFurnishings && session?.advertisesWorkspaceCeilingRail == true
            && Self.supportsPassiveCeilingRailRuntime(manifest: nativeRuntimeManifestSHA256 ?? "")
    }

    public var admitsWorkspaceArtworkFrames: Bool {
        admitsWorkspaceFurnishings && session?.advertisesWorkspaceArtworkFrame == true
    }

    public nonisolated static func supportsStraightMiterFrameRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == "74bd7aaa8500a4bd52240827b9c6a2da0e22b2757111bb57a3b05c969ea308be"
            || supportsCorrectedCurrentImageThumbnailRuntime(manifest: manifest)
            || supportsCombinedThumbnailRuntime(manifest: manifest)
        #else
        false
        #endif
    }

    public var admitsWorkspaceStraightMiterFrameFit: Bool {
        admitsWorkspaceArtworkFrames && session?.advertisesWorkspaceArtworkFrameModels == true
            && session?.workspaceFurnishingReusableFitProfile == "source-bound-fit-v1"
            && (Self.supportsStraightMiterFrameRuntime(manifest: nativeRuntimeManifestSHA256 ?? "")
                || Self.supportsDefault119CleanFurnishingRuntime(manifest: nativeRuntimeManifestSHA256 ?? ""))
    }

    private var admitsWorkspaceArtworkFramePreparation: Bool {
        workspaceFramePreparationRuntimeQualified && admitsWorkspaceFurnishings
            && session?.advertisesWorkspaceArtworkFramePreparation == true
    }

    public var admitsWorkspaceInfoStandPreparation: Bool {
        workspaceInfoStandPreparationRuntimeQualified && admitsWorkspaceFurnishings
            && session?.advertisesWorkspaceInfoStandPreparation == true
    }

    var infoStandPreparationManifest: String? {
        admitsWorkspaceInfoStandPreparation ? nativeRuntimeManifestSHA256 : nil
    }

    nonisolated static func supportsBenchBaseColorPreparationRuntime(manifest: String) -> Bool {
        #if DEBUG && os(macOS)
        [r285BenchAfterTerminalRuntime, r285GreekThumbnailV2Runtime,
         r285GreekThumbnailTraceRuntime, r285GreekThumbnailTraceAbortRuntime,
         r285GreekThumbnailPreviewOverlapRuntime, r285GreekThumbnailAllowanceRuntime, r285FrameV11Runtime, r285FrameFitV11Runtime, r285FinishedHayesOriginalRuntime, r285DetailDiagnosticsRuntime, r285NativeDetailContextRuntime, "66c6bc51aae3d41bead2dad08b8375178977a8f8c798df6e8cd95cda38f00874"].contains(manifest)
            || manifest == "50e589965a3fa68f70d85b0a10ac345f810cb371851e1e79f8636e05d6d956dd"
        #elseif DEBUG
        manifest == "50e589965a3fa68f70d85b0a10ac345f810cb371851e1e79f8636e05d6d956dd"
        #else
        false
        #endif
    }

    private func benchPreparationManifests(allowRetained: Bool) -> Set<String> {
        guard admitsWorkspaceFurnishings, let manifest = nativeRuntimeManifestSHA256,
              session?.workspaceBenchBaseColorPreparationProfile == WorkspaceFurnishingPreparationPolicy.benchBaseColor512.rawValue
        else { return [] }
        return Self.benchPreparationReceiptManifests(runtime: manifest, allowRetained: allowRetained)
    }

    nonisolated static func benchPreparationReceiptManifests(runtime: String, allowRetained: Bool) -> Set<String> {
        guard supportsBenchBaseColorPreparationRuntime(manifest: runtime) else { return [] }
        #if DEBUG && os(macOS)
        if allowRetained && [r285FinishedHayesOriginalRuntime, r285DetailDiagnosticsRuntime, r285NativeDetailContextRuntime, "66c6bc51aae3d41bead2dad08b8375178977a8f8c798df6e8cd95cda38f00874"].contains(runtime) {
            return [runtime, r285FinishedHayesOriginalRuntime, r285FrameFitV11Runtime, r285FrameV11Runtime, r285GreekThumbnailAllowanceRuntime,
                    r285GreekThumbnailPreviewOverlapRuntime, r285GreekThumbnailTraceAbortRuntime,
                    r285GreekThumbnailTraceRuntime, r285GreekThumbnailV2Runtime, r285BenchAfterTerminalRuntime]
        }
        if allowRetained && runtime == r285FrameFitV11Runtime {
            return [runtime, r285FrameV11Runtime, r285GreekThumbnailAllowanceRuntime,
                    r285GreekThumbnailPreviewOverlapRuntime, r285GreekThumbnailTraceAbortRuntime,
                    r285GreekThumbnailTraceRuntime, r285GreekThumbnailV2Runtime, r285BenchAfterTerminalRuntime]
        }
        if allowRetained && runtime == r285FrameV11Runtime {
            return [runtime, r285GreekThumbnailAllowanceRuntime, r285GreekThumbnailPreviewOverlapRuntime,
                    r285GreekThumbnailTraceAbortRuntime, r285GreekThumbnailTraceRuntime,
                    r285GreekThumbnailV2Runtime, r285BenchAfterTerminalRuntime]
        }
        if allowRetained && runtime == r285GreekThumbnailAllowanceRuntime {
            return [runtime, r285GreekThumbnailPreviewOverlapRuntime, r285GreekThumbnailTraceAbortRuntime, r285GreekThumbnailTraceRuntime,
                    r285GreekThumbnailV2Runtime, r285BenchAfterTerminalRuntime]
        }
        if allowRetained && runtime == r285GreekThumbnailPreviewOverlapRuntime {
            return [runtime, r285GreekThumbnailTraceAbortRuntime, r285GreekThumbnailTraceRuntime,
                    r285GreekThumbnailV2Runtime, r285BenchAfterTerminalRuntime]
        }
        if allowRetained && runtime == r285GreekThumbnailTraceAbortRuntime {
            return [runtime, r285GreekThumbnailTraceRuntime, r285GreekThumbnailV2Runtime, r285BenchAfterTerminalRuntime]
        }
        if allowRetained && runtime == r285GreekThumbnailTraceRuntime {
            return [runtime, r285GreekThumbnailV2Runtime, r285BenchAfterTerminalRuntime]
        }
        if allowRetained && runtime == r285GreekThumbnailV2Runtime { return [runtime, r285BenchAfterTerminalRuntime] }
        #endif
        return [runtime]
    }

    public var admitsWorkspacePortalFinish: Bool {
        workspacePortalFinishRuntimeQualified && admitsWorkspaceFurnishings && session?.advertisesWorkspacePortalFinish == true
    }

    public var admitsWorkspaceModularPortalFit: Bool {
        admitsWorkspacePortalFinish
            && (Self.supportsOrdinaryPartialWallPortal(manifest: nativeRuntimeManifestSHA256)
                || Self.supportsSavedHeadAuthoringRuntime(manifest: nativeRuntimeManifestSHA256 ?? "")
                || Self.supportsStraightMiterFrameRuntime(manifest: nativeRuntimeManifestSHA256 ?? ""))
            && session?.workspaceFurnishingReusableFitProfile == "source-bound-fit-v1"
            && session?.workspacePortalModularFitProfile == WorkspaceFurnishingFitProfile.modularPortal.rawValue
    }

    public var admitsWorkspaceRectangularPortalFit: Bool {
        admitsWorkspacePortalFinish && session?.advertisesWorkspaceRectangularPortalFit == true
    }

    private var supportedFurnishingExtensionVersion: Int64 {
        guard admitsWorkspaceFurnishings, let session else { return 0 }
        if admitsWorkspaceCeilingRail { return 11 }
        if admitsFrameImageFitReconciliation { return 10 }
        if admitsWorkspaceStraightMiterFrameFit { return 9 }
        if admitsWorkspaceModularPortalFit || admitsWorkspaceRectangularPortalFit { return 7 }
        if admitsWorkspacePortalFinish { return 6 }
        if session.advertisesWorkspaceArtworkFrameModels { return 5 }
        if session.advertisesWorkspaceArtworkFrame { return 4 }
        if session.advertisesWorkspaceFurnishingRoomVisual { return 3 }
        return session.advertisesWorkspaceFurnishingStool ? 2 : 1
    }

    private func workspaceFurnishingPath(_ suffix: String) throws -> String {
        guard admitsWorkspaceFurnishings else { throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE") }
        return "/api/v1/tenants/\(tenant)/workspace/" + suffix
    }

    private func furnishingIntakePath(_ id: String) throws -> String {
        guard workspaceFurnishingID(id) else { throw AuthoringFailure("IDENTIFIER_INVALID") }
        return try workspaceFurnishingPath("furnishing-intakes/" + id)
    }

    public func createWorkspaceFurnishing(requestId: String, details: WorkspaceFurnishingDetails,
                                          preparationPolicy: WorkspaceFurnishingPreparationPolicy? = nil,
                                          fitProfile: WorkspaceFurnishingFitProfile? = nil) async throws -> WorkspaceFurnishingIntake {
        guard workspaceFurnishingID(requestId), details.isValid else { throw AuthoringFailure("FURNISHING_DECLARATION") }
        guard details.kind.minimumExtensionVersion <= supportedFurnishingExtensionVersion else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        if let fitProfile {
            guard details.kind != .ceilingRail else { throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE") }
            let admitted = fitProfile == .straightMiterRing ? admitsWorkspaceStraightMiterFrameFit
                : fitProfile == .modularPortal ? admitsWorkspaceModularPortalFit
                : fitProfile == .rectangularPortal && admitsWorkspaceRectangularPortalFit
            guard admitted, fitProfile.matches(details.kind), preparationPolicy == nil else {
                throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
            }
        }
        if details.kind == .artworkFrame {
            let version = try fitProfile?.minimumExtensionVersion
                ?? WorkspaceArtworkFrameAttachment.extensionVersion(for: details.model)
            guard version <= supportedFurnishingExtensionVersion else {
                throw AuthoringFailure("FRAME_ASSET_UNSUPPORTED")
            }
        }
        let policy = preparationPolicy ?? (admitsWorkspaceInfoStandPreparation && details.canRequestInfoStandPreparation
            ? .normalizeLegacySignTexture : nil)
        switch policy {
        case .omitUnusedInvalidTangent:
            guard admitsWorkspaceArtworkFramePreparation else { throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE") }
            guard details.kind == .artworkFrame,
                  WorkspaceArtworkFramePreparationPolicy.matching(details.model) == policy else {
                throw AuthoringFailure("FRAME_PREPARATION_SOURCE_UNSUPPORTED")
            }
        case .normalizeLegacySignTexture:
            guard admitsWorkspaceInfoStandPreparation, details.canRequestInfoStandPreparation else {
                throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
            }
        case .benchBaseColor512:
            guard !benchPreparationManifests(allowRetained: false).isEmpty, details.kind == .bench,
                  (28...WorkspaceFurnishingPreparationPolicy.benchBaseColorSourceByteLimit).contains(details.model.bytes) else {
                throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
            }
        case nil:
            break
        }
        let body = try encoded(WorkspaceFurnishingRequest(requestId: requestId, details: details,
                                                         preparationPolicy: policy, fitProfile: fitProfile))
        let intake: WorkspaceFurnishingIntake = try await request(workspaceFurnishingPath("furnishing-intakes"), method: "POST", body: body)
        try intake.check(requestId: requestId, details: details, expectedPolicy: policy, expectedFit: fitProfile,
                         supportedExtensionVersion: supportedFurnishingExtensionVersion,
                         admitsRectangularFit: admitsWorkspaceRectangularPortalFit, admitsPreparation: admitsWorkspaceArtworkFramePreparation,
                         infoStandPreparationManifest: infoStandPreparationManifest, benchPreparationManifests: benchPreparationManifests(allowRetained: false))
        return intake
    }

    public func workspaceFurnishingIntake(_ id: String, requireCurrentInfoStandProducer: Bool = false) async throws -> WorkspaceFurnishingIntake {
        let intake: WorkspaceFurnishingIntake = try await request(furnishingIntakePath(id))
        try intake.check(id: id, supportedExtensionVersion: supportedFurnishingExtensionVersion,
                         admitsRectangularFit: admitsWorkspaceRectangularPortalFit, admitsPreparation: admitsWorkspaceArtworkFramePreparation, infoStandPreparationManifest: infoStandPreparationManifest,
                         requireCurrentInfoStandProducer: requireCurrentInfoStandProducer, benchPreparationManifests: benchPreparationManifests(allowRetained: true))
        if requireCurrentInfoStandProducer && intake.preparationPolicy != .normalizeLegacySignTexture {
            throw AuthoringFailure("FURNISHING_RESPONSE_INVALID")
        }
        return intake
    }

    func registeredFrameLineage(_ history: WorkspaceFurnishingIntake, workspaceId: String,
                                original: ImportFileSnapshot? = nil) async throws -> WorkspaceRegisteredFrameLineage {
        guard admitsWorkspaceFurnishings, let session, session.advertisesWorkspaceArtworkFramePreparation,
              session.workspaceRegisteredFrameLineageProfile == WorkspaceRegisteredFrameLineage.profile else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        let path = try furnishingIntakePath(history.intakeId) + "/original-lineage"
        let heldGeneration = generation
        var state: WorkspaceRegisteredFrameLineage = try await request(path)
        try state.check(history: history, workspace: workspaceId, tenant: tenant, principal: session.userId)
        guard let original else { return state }
        let model = try WorkspaceFurnishingModel(snapshot: original)
        guard model == state.sourceModel else { throw AuthoringFailure("UPLOAD_INTEGRITY") }
        let baseline = state
        if state.phase == .notStarted {
            guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
            state = try await request(path, method: "POST", body: encoded(state.begin))
            try state.check(history: history, workspace: workspaceId, tenant: tenant, principal: session.userId, previous: baseline)
        }
        if state.phase == .awaitingOriginal {
            guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
            state = try await request(path + "/model", method: "PUT", body: original.data, contentType: "application/octet-stream")
            try state.check(history: history, workspace: workspaceId, tenant: tenant, principal: session.userId, previous: baseline)
        }
        if state.phase == .readyToPrepare {
            guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
            state = try await request(path + "/complete", method: "POST", body: Data("{}".utf8), timeout: 120)
            try state.check(history: history, workspace: workspaceId, tenant: tenant, principal: session.userId, previous: baseline)
        }
        guard state.phase == .registered else { throw AuthoringFailure("FRAME_LINEAGE_RESPONSE_INVALID") }
        return state
    }

    public func uploadWorkspaceFurnishing(_ previous: WorkspaceFurnishingIntake,
                                          snapshot: ImportFileSnapshot) async throws -> WorkspaceFurnishingIntake {
        try previous.check(supportedExtensionVersion: supportedFurnishingExtensionVersion,
                           admitsRectangularFit: admitsWorkspaceRectangularPortalFit, admitsPreparation: admitsWorkspaceArtworkFramePreparation, infoStandPreparationManifest: infoStandPreparationManifest, benchPreparationManifests: benchPreparationManifests(allowRetained: false))
        let model = try WorkspaceFurnishingModel(snapshot: snapshot)
        guard model == previous.declaration.model else { throw AuthoringFailure("MODEL_CONFLICT") }
        let intake: WorkspaceFurnishingIntake = try await request(furnishingIntakePath(previous.intakeId) + "/model",
            method: "PUT", body: snapshot.data, contentType: "application/octet-stream", timeout: 120)
        try intake.check(id: previous.intakeId, requestId: previous.requestId, details: previous.declaration,
                         expectedPolicy: previous.preparationPolicy, expectedFit: previous.fitProfile,
                         supportedExtensionVersion: supportedFurnishingExtensionVersion,
                         admitsRectangularFit: admitsWorkspaceRectangularPortalFit, admitsPreparation: admitsWorkspaceArtworkFramePreparation, infoStandPreparationManifest: infoStandPreparationManifest, benchPreparationManifests: benchPreparationManifests(allowRetained: false))
        guard intake.received != nil else { throw AuthoringFailure("FURNISHING_RESPONSE_INVALID") }
        return intake
    }

    public func workspaceFurnishingAction(_ previous: WorkspaceFurnishingIntake,
                                          _ action: WorkspaceFurnishingIntakeAction) async throws -> WorkspaceFurnishingIntake {
        try previous.check(supportedExtensionVersion: supportedFurnishingExtensionVersion,
                           admitsRectangularFit: admitsWorkspaceRectangularPortalFit, admitsPreparation: admitsWorkspaceArtworkFramePreparation, infoStandPreparationManifest: infoStandPreparationManifest, benchPreparationManifests: benchPreparationManifests(allowRetained: previous.phase == .registered))
        let intake: WorkspaceFurnishingIntake = try await request(furnishingIntakePath(previous.intakeId) + "/" + action.rawValue,
            method: "POST", body: Data("{}".utf8))
        try intake.check(id: previous.intakeId, requestId: previous.requestId, details: previous.declaration,
                         expectedPolicy: previous.preparationPolicy, expectedFit: previous.fitProfile,
                         supportedExtensionVersion: supportedFurnishingExtensionVersion,
                         admitsRectangularFit: admitsWorkspaceRectangularPortalFit, admitsPreparation: admitsWorkspaceArtworkFramePreparation, infoStandPreparationManifest: infoStandPreparationManifest,
                         requireCurrentInfoStandProducer: previous.phase != .registered, benchPreparationManifests: benchPreparationManifests(allowRetained: previous.phase == .registered))
        try intake.checkRegisteredBenchAction(from: previous)
        return intake
    }

    private func furnishingPage<Item: Decodable & Sendable>(_ suffix: String, cursor: String?) async throws -> AuthoringPage<Item> {
        func valid(_ cursor: String) -> Bool {
            cursor.range(of: "^[A-Za-z0-9_-]{1,128}$", options: .regularExpression) != nil
        }
        guard cursor.map(valid) ?? true else { throw AuthoringFailure("INVALID_CURSOR") }
        let page: AuthoringPage<Item> = try await request(workspaceFurnishingPath(suffix + (cursor.map { "?cursor=" + $0 } ?? "")))
        guard page.items.count <= 50, page.nextCursor.map(valid) ?? true,
              page.nextCursor == nil || (!page.items.isEmpty && page.nextCursor != cursor) else {
            throw AuthoringFailure("FURNISHING_RESPONSE_INVALID")
        }
        return page
    }

    public func workspaceFurnishingIntakes(cursor: String? = nil) async throws -> AuthoringPage<WorkspaceFurnishingIntake> {
        let page: AuthoringPage<WorkspaceFurnishingIntake> = try await furnishingPage("furnishing-intakes", cursor: cursor)
        for intake in page.items {
            try intake.check(supportedExtensionVersion: supportedFurnishingExtensionVersion,
                             admitsRectangularFit: admitsWorkspaceRectangularPortalFit, admitsPreparation: admitsWorkspaceArtworkFramePreparation, infoStandPreparationManifest: infoStandPreparationManifest, benchPreparationManifests: benchPreparationManifests(allowRetained: true))
        }
        guard Set(page.items.map(\.intakeId)).count == page.items.count else { throw AuthoringFailure("FURNISHING_RESPONSE_INVALID") }
        return page
    }

    public var admitsDefaultCatalogueUpdate: Bool {
        currentDefaultCatalogueRuntimeQualified && admitsWorkspaceFurnishings
            && session?.advertisesCurrentDefaultCatalogueUpdate == true
    }

    public func checkDefaultCatalogueUpdate() async throws -> DefaultCatalogueUpdateCheck {
        guard admitsDefaultCatalogueUpdate else { throw AuthoringFailure("DEFAULT_CATALOGUE_UNAVAILABLE") }
        let path = try workspaceFurnishingPath("default-catalogue/check")
        let result: DefaultCatalogueUpdateCheck = try await request(path, method: "POST", body: Data("{}".utf8), timeout: 60)
        return try result.checked()
    }

    public func installDefaultCatalogueUpdate(_ check: DefaultCatalogueUpdateCheck) async throws -> DefaultCatalogueUpdateReceipt {
        guard admitsDefaultCatalogueUpdate, let plan = try check.checked().update else {
            throw AuthoringFailure("DEFAULT_CATALOGUE_UNAVAILABLE")
        }
        struct Input: Encodable {
            let activeManifestSha256: String
            let candidateManifestSha256: String
            let planSha256: String
        }
        let input = Input(activeManifestSha256: check.active.manifestSha256,
                          candidateManifestSha256: plan.manifestSha256, planSha256: plan.planSha256)
        let path = try workspaceFurnishingPath("default-catalogue/install")
        let receipt: DefaultCatalogueUpdateReceipt = try await request(path, method: "POST", body: encoded(input), timeout: 180)
        return try receipt.checked(previous: check.active, plan: plan)
    }

    public var admitsFloorCatalogueUpdate: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256.map(nativeImportDigest) == true
            && session?.advertisesFloorCatalogueUpdate == true
    }

    private func floorCatalogueUpdatePath(_ action: String) throws -> String {
        guard admitsFloorCatalogueUpdate else { throw AuthoringFailure("FLOOR_RELEASE_UNAVAILABLE") }
        return "/api/v1/tenants/\(tenant)/workspace/default-catalogue/floor/" + action
    }

    public func checkFloorCatalogueUpdate(tag: String) async throws -> FloorCatalogueUpdateCheck {
        guard FloorCatalogueUpdateCheck.acceptsTag(tag) else { throw AuthoringFailure("FLOOR_RELEASE_INVALID") }
        let path = try floorCatalogueUpdatePath("check")
        let result: FloorCatalogueUpdateCheck = try await request(path, method: "POST", body: encoded(["tag": tag]), timeout: 60)
        return try result.checked(tag: tag)
    }

    public func installFloorCatalogueUpdate(_ check: FloorCatalogueUpdateCheck) async throws -> FloorCatalogueUpdateReceipt {
        let path = try floorCatalogueUpdatePath("install")
        guard let plan = try check.checked(tag: check.tag).update else { throw AuthoringFailure("FLOOR_RELEASE_UNAVAILABLE") }
        let pins = ["tag": check.tag, "activeManifestSha256": check.active.manifestSha256,
                    "candidateManifestSha256": plan.manifestSha256, "planSha256": plan.planSha256]
        let result: FloorCatalogueUpdateReceipt = try await request(path, method: "POST", body: encoded(pins), timeout: 180)
        return try result.checked(check: check, plan: plan)
    }

    public func floorCatalogueUpdateState() async throws -> FloorCatalogueUpdateState {
        let state: FloorCatalogueUpdateState = try await request(floorCatalogueUpdatePath("active"))
        return try state.checked()
    }

    public func restoreFloorCatalogueUpdate(_ state: FloorCatalogueUpdateState) async throws -> FloorCatalogueUpdateState {
        let path = try floorCatalogueUpdatePath("restore")
        guard let previous = try state.checked().previousManifestSha256 else { throw AuthoringFailure("FLOOR_RELEASE_UNAVAILABLE") }
        let pins = ["activeManifestSha256": state.activeManifestSha256, "previousManifestSha256": previous]
        let restored: FloorCatalogueUpdateState = try await request(path, method: "POST", body: encoded(pins), timeout: 180)
        guard try restored.checked().activeManifestSha256 == previous,
              restored.previousManifestSha256 == state.activeManifestSha256 else {
            throw AuthoringFailure("FLOOR_RELEASE_INVALID")
        }
        return restored
    }

    public func workspaceFurnishings(cursor: String? = nil) async throws -> AuthoringPage<WorkspaceFurnishingSummary> {
        let page: AuthoringPage<WorkspaceFurnishingSummary> = try await furnishingPage("furnishings", cursor: cursor)
        let version = supportedFurnishingExtensionVersion
        guard page.items.allSatisfy({ $0.isValid && $0.kind.minimumExtensionVersion <= version }),
              Set(page.items.map(\.id)).count == page.items.count else {
            throw AuthoringFailure("FURNISHING_RESPONSE_INVALID")
        }
        return page
    }

    private func workspaceFurnishingVersionPath(_ id: String, version: Int) throws -> String {
        guard workspaceFurnishingID(id), version == 1 else { throw AuthoringFailure("FURNISHING_DECLARATION") }
        return try workspaceFurnishingPath("furnishings/" + id + "/versions/1")
    }

    public func workspaceFurnishing(_ id: String, version: Int) async throws -> WorkspaceFurnishing {
        let furnishing: WorkspaceFurnishing = try await request(workspaceFurnishingVersionPath(id, version: version))
        guard furnishing.id == id, furnishing.details.kind.minimumExtensionVersion <= supportedFurnishingExtensionVersion,
              furnishing.fit.map({ supportedFurnishingExtensionVersion >= ($0.profile?.minimumExtensionVersion ?? Int64.max) }) ?? true,
              furnishing.fit?.profile != .rectangularPortal || admitsWorkspaceRectangularPortalFit else {
            throw AuthoringFailure("FURNISHING_RESPONSE_INVALID")
        }
        return furnishing
    }

    public func workspaceFurnishingModel(_ furnishing: WorkspaceFurnishing) async throws -> Data {
        guard furnishing.details.kind.minimumExtensionVersion <= supportedFurnishingExtensionVersion,
              furnishing.fit.map({ supportedFurnishingExtensionVersion >= ($0.profile?.minimumExtensionVersion ?? Int64.max) }) ?? true,
              furnishing.fit?.profile != .rectangularPortal || admitsWorkspaceRectangularPortalFit else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        let path = try workspaceFurnishingVersionPath(furnishing.id, version: furnishing.version) + "/model"
        let model = furnishing.details.model
        return try await readPreviewBytes(path: path, expectedBytes: model.bytes, sha256: model.sha256,
            mime: model.mime, invalidCode: "FURNISHING_RESPONSE_INVALID", requireDigestHeader: true)
    }

    public var admitsWorkspaceFurnishingThumbnails: Bool {
        nativeSession && !authenticationBusy
            && Self.supportsWorkspaceFurnishingThumbnailRuntime(manifest: nativeRuntimeManifestSHA256 ?? "")
            && admitsWorkspaceFurnishings
            && session?.workspaceFurnishingThumbnailProfile == WorkspaceFurnishingThumbnailSubmission.kind
    }

    private func checkFurnishingThumbnailScope(_ document: NativeDocumentState, generation held: UInt64) throws {
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard admitsWorkspaceFurnishingThumbnails, document.tenantId == tenant, session?.tenantId == document.tenantId,
              session?.userId == document.principalId,
              [document.workspaceId, document.tenantId, document.principalId].allSatisfy({ UUID(uuidString: $0) != nil }) else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_THUMBNAIL_UNAVAILABLE")
        }
    }

    private func thumbnailFurnishing(_ id: String, version: Int, document: NativeDocumentState,
                                     generation held: UInt64) async throws -> WorkspaceFurnishing {
        try checkFurnishingThumbnailScope(document, generation: held)
        let item = try await workspaceFurnishing(id, version: version)
        try checkFurnishingThumbnailScope(document, generation: held)
        try NativeFurnishingThumbnailRules.requireDisplay(item.details.rights)
        return item
    }

    private func recheckThumbnailFurnishing(_ item: WorkspaceFurnishing, document: NativeDocumentState,
                                            generation held: UInt64) async throws {
        let latest = try await thumbnailFurnishing(item.id, version: item.version, document: document, generation: held)
        guard latest == item else { throw AuthoringFailure("MODEL_CONFLICT") }
    }

    public func prepareWorkspaceFurnishingThumbnail(_ submission: WorkspaceFurnishingThumbnailSubmission,
                                                    in document: NativeDocumentState) async throws -> WorkspaceFurnishingThumbnailCandidate {
        let held = generation
        try checkFurnishingThumbnailScope(document, generation: held)
        guard submission.workspaceId == document.workspaceId, submission.request.tenantId == document.tenantId,
              submission.request.principalId == document.principalId else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        let item = try await thumbnailFurnishing(submission.request.furnishingId, version: submission.request.furnishingVersion,
                                               document: document, generation: held)
        // A capture can outlive unrelated scene edits, but never a source change.
        _ = try WorkspaceFurnishingThumbnailSubmission.checkedRenderRequest(submission.value["renderRequest"], document: document, furnishing: item)
        let path = try workspaceFurnishingVersionPath(item.id, version: item.version) + "/thumbnail-candidates"
        let raw: DocumentValue
        do {
            raw = try await request(path, method: "POST", body: submission.body)
        } catch let failure as AuthoringFailure where [400, 403, 404, 409, 422].contains(failure.status) {
            throw WorkspaceFurnishingThumbnailPreparationRejection(requestId: submission.request.requestId, failure: failure)
        }
        try checkFurnishingThumbnailScope(document, generation: held)
        let candidate = try WorkspaceFurnishingThumbnailCandidate(value: raw, document: document, furnishing: item, submission: submission)
        try await recheckThumbnailFurnishing(item, document: document, generation: held)
        return candidate
    }

    public func workspaceFurnishingThumbnailCandidates(_ id: String, version: Int,
                                                       in document: NativeDocumentState) async throws -> WorkspaceFurnishingThumbnailCandidatePage {
        let held = generation
        let item = try await thumbnailFurnishing(id, version: version, document: document, generation: held)
        let raw: DocumentValue = try await request(workspaceFurnishingVersionPath(id, version: version) + "/thumbnail-candidates", requiresNativeReadCSRF: true)
        try checkFurnishingThumbnailScope(document, generation: held)
        guard case .object(let fields) = raw, Set(fields.keys) == ["source", "items", "nextCursor"],
              raw["nextCursor"] == .null, let rows = raw["items"].items, rows.count <= 16 else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        let source = try WorkspaceFurnishingThumbnailSource(value: raw["source"], furnishing: item)
        let candidates = try rows.map { try WorkspaceFurnishingThumbnailCandidate(value: $0, document: document, furnishing: item) }
        guard candidates.allSatisfy({ $0.source == source }), Set(candidates.map { $0.candidateId.lowercased() }).count == candidates.count else {
            throw AuthoringFailure("CATALOG_PREVIEW_INVALID")
        }
        try await recheckThumbnailFurnishing(item, document: document, generation: held)
        return WorkspaceFurnishingThumbnailCandidatePage(source: source, items: candidates, nextCursor: nil)
    }

    private func readFurnishingThumbnailCandidate(_ item: WorkspaceFurnishing, candidateId: String,
                                                   document: NativeDocumentState, generation held: UInt64) async throws -> WorkspaceFurnishingThumbnailCandidate {
        try checkFurnishingThumbnailScope(document, generation: held)
        let id = try identifier(candidateId)
        guard UUID(uuidString: id) != nil else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        let raw: DocumentValue = try await request(workspaceFurnishingVersionPath(item.id, version: item.version) + "/thumbnail-candidates/" + id,
                                                    requiresNativeReadCSRF: true)
        try checkFurnishingThumbnailScope(document, generation: held)
        let candidate = try WorkspaceFurnishingThumbnailCandidate(value: raw, document: document, furnishing: item)
        guard candidate.candidateId == id else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        return candidate
    }

    public func workspaceFurnishingThumbnailCandidate(_ id: String, version: Int, candidateId: String,
                                                      in document: NativeDocumentState) async throws -> WorkspaceFurnishingThumbnailCandidate {
        let held = generation
        let item = try await thumbnailFurnishing(id, version: version, document: document, generation: held)
        let candidate = try await readFurnishingThumbnailCandidate(item, candidateId: candidateId, document: document, generation: held)
        try await recheckThumbnailFurnishing(item, document: document, generation: held)
        return candidate
    }

    private func readFurnishingThumbnailSelection(_ item: WorkspaceFurnishing, document: NativeDocumentState,
                                                   generation held: UInt64) async throws -> WorkspaceFurnishingThumbnailSelection {
        try checkFurnishingThumbnailScope(document, generation: held)
        let raw: DocumentValue = try await request(workspaceFurnishingVersionPath(item.id, version: item.version) + "/thumbnail-selection", requiresNativeReadCSRF: true)
        try checkFurnishingThumbnailScope(document, generation: held)
        return try WorkspaceFurnishingThumbnailSelection(value: raw, document: document, furnishing: item)
    }

    public func workspaceFurnishingThumbnailSelection(_ id: String, version: Int,
                                                      in document: NativeDocumentState) async throws -> WorkspaceFurnishingThumbnailSelection {
        let held = generation
        let item = try await thumbnailFurnishing(id, version: version, document: document, generation: held)
        let selection = try await readFurnishingThumbnailSelection(item, document: document, generation: held)
        try await recheckThumbnailFurnishing(item, document: document, generation: held)
        return selection
    }

    public func selectWorkspaceFurnishingThumbnail(_ candidate: WorkspaceFurnishingThumbnailCandidate,
                                                   expectedSelectionVersion: Int64, requestId: String,
                                                   in document: NativeDocumentState) async throws -> WorkspaceFurnishingThumbnailSelectionResult {
        let held = generation
        try checkFurnishingThumbnailScope(document, generation: held)
        guard (0...2_147_483_646).contains(expectedSelectionVersion), UUID(uuidString: requestId) != nil else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        let item = try await thumbnailFurnishing(candidate.source.furnishingId, version: candidate.source.furnishingVersion, document: document, generation: held)
        _ = try WorkspaceFurnishingThumbnailCandidate(value: candidate.value, document: document, furnishing: item)
        let body: DocumentValue = .object(["requestId": .string(requestId), "candidateId": .string(candidate.candidateId),
            "receiptSha256": .string(candidate.receiptSha256), "expectedSelectionVersion": .integer(expectedSelectionVersion)])
        // Send the caller's original CAS and nonce once. A replay can be older
        // than current selection; preflighting current version would break it.
        let raw: DocumentValue
        do {
            raw = try await request(workspaceFurnishingVersionPath(item.id, version: item.version) + "/thumbnail-selection",
                                    method: "POST", body: encoded(body))
        } catch let failure as AuthoringFailure where [400, 403, 404, 409, 422].contains(failure.status) {
            throw WorkspaceFurnishingThumbnailSelectionRejection(requestId: requestId, failure: failure)
        }
        try checkFurnishingThumbnailScope(document, generation: held)
        let recorded = try WorkspaceFurnishingThumbnailSelection(value: raw, document: document, furnishing: item)
        guard recorded.matches(candidate), recorded.selectionVersion == expectedSelectionVersion + 1 else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        let current = try await readFurnishingThumbnailSelection(item, document: document, generation: held)
        try await recheckThumbnailFurnishing(item, document: document, generation: held)
        return WorkspaceFurnishingThumbnailSelectionResult(recorded: recorded, current: current)
    }

    /// Review a ready candidate without selecting it. Issued PNG and source
    /// are rechecked on both sides of the bounded native read.
    public func workspaceFurnishingThumbnailImage(_ candidate: WorkspaceFurnishingThumbnailCandidate,
                                                 in document: NativeDocumentState) async throws -> Data {
        let held = generation
        let item = try await thumbnailFurnishing(candidate.source.furnishingId, version: candidate.source.furnishingVersion,
                                                document: document, generation: held)
        let current = try await readFurnishingThumbnailCandidate(item, candidateId: candidate.candidateId, document: document, generation: held)
        guard current == candidate else { throw AuthoringFailure("FURNISHING_THUMBNAIL_CONFLICT") }
        let path = try workspaceFurnishingVersionPath(item.id, version: item.version) + "/thumbnail-candidates/" + candidate.candidateId + "/image"
        let data = try await readPreviewBytes(path: path, expectedBytes: candidate.thumbnail.bytes, sha256: candidate.thumbnail.sha256,
                                             mime: "image/png", invalidCode: "CATALOG_PREVIEW_INVALID", requireDigestHeader: false,
                                             requiresNativeReadCSRF: true)
        try checkFurnishingThumbnailScope(document, generation: held)
        _ = try candidate.checkedPNG(data)
        let latest = try await readFurnishingThumbnailCandidate(item, candidateId: candidate.candidateId, document: document, generation: held)
        guard latest == candidate else { throw AuthoringFailure("FURNISHING_THUMBNAIL_CONFLICT") }
        try await recheckThumbnailFurnishing(item, document: document, generation: held)
        return data
    }

    public func selectedWorkspaceFurnishingThumbnail(_ id: String, version: Int,
                                                     in document: NativeDocumentState) async throws -> WorkspaceFurnishingThumbnailImage? {
        let held = generation
        let item = try await thumbnailFurnishing(id, version: version, document: document, generation: held)
        let selection = try await readFurnishingThumbnailSelection(item, document: document, generation: held)
        guard let selected = selection.selected else {
            try await recheckThumbnailFurnishing(item, document: document, generation: held)
            return nil
        }
        let candidate = try await readFurnishingThumbnailCandidate(item, candidateId: selected.candidateId, document: document, generation: held)
        guard selection.matches(candidate) else { throw AuthoringFailure("CATALOG_PREVIEW_INVALID") }
        let path = try workspaceFurnishingVersionPath(id, version: version) + "/thumbnail-candidates/" + candidate.candidateId + "/image"
        let data = try await readPreviewBytes(path: path, expectedBytes: candidate.thumbnail.bytes, sha256: candidate.thumbnail.sha256,
                                             mime: "image/png", invalidCode: "CATALOG_PREVIEW_INVALID", requireDigestHeader: false,
                                             requiresNativeReadCSRF: true)
        try checkFurnishingThumbnailScope(document, generation: held)
        _ = try candidate.checkedPNG(data)
        let latest = try await readFurnishingThumbnailSelection(item, document: document, generation: held)
        guard latest == selection else { throw AuthoringFailure("FURNISHING_THUMBNAIL_CONFLICT") }
        try await recheckThumbnailFurnishing(item, document: document, generation: held)
        return WorkspaceFurnishingThumbnailImage(selection: selection, candidate: candidate, data: data)
    }

    private func checkInstalledFurnishingThumbnailScope(_ document: NativeDocumentState, generation held: UInt64) throws {
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard nativeSession, !authenticationBusy, admitsWorkspaceFurnishings,
              Self.supportsWorkspaceFurnishingThumbnailRuntime(manifest: nativeRuntimeManifestSHA256 ?? ""),
              document.tenantId == tenant, session?.tenantId == document.tenantId,
              session?.userId == document.principalId,
              [document.workspaceId, document.tenantId, document.principalId].allSatisfy({ UUID(uuidString: $0) != nil }) else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_THUMBNAIL_UNAVAILABLE")
        }
    }

    /// Read only an explicitly advertised installed card. Missing or invalid
    /// bindings fail; never fall back to a tenant selection or a new capture.
    public func installedWorkspaceFurnishingThumbnail(_ summary: WorkspaceFurnishingSummary,
                                                      in document: NativeDocumentState) async throws -> InstalledFurnishingThumbnailImage {
        let held = generation
        try checkInstalledFurnishingThumbnailScope(document, generation: held)
        guard summary.isValid, summary.installedThumbnailProfile == InstalledFurnishingThumbnail.profile,
              summary.rightsAvailability.display else { throw AuthoringFailure("CATALOG_PREVIEW_UNAVAILABLE") }
        let path = try workspaceFurnishingVersionPath(summary.id, version: summary.version)
        func descriptor() async throws -> (DocumentValue, WorkspaceFurnishing) {
            try checkInstalledFurnishingThumbnailScope(document, generation: held)
            let raw: DocumentValue = try await request(path)
            try checkInstalledFurnishingThumbnailScope(document, generation: held)
            let item = try JSONDecoder().decode(WorkspaceFurnishing.self, from: JSONEncoder().encode(raw))
            guard item.id == summary.id, item.version == summary.version, item.details.kind == summary.kind,
                  item.details.name == summary.name,
                  item.details.kind.minimumExtensionVersion <= supportedFurnishingExtensionVersion,
                  item.fit.map({ supportedFurnishingExtensionVersion >= ($0.profile?.minimumExtensionVersion ?? Int64.max) }) ?? true,
                  item.fit?.profile != .rectangularPortal || admitsWorkspaceRectangularPortalFit else {
                throw AuthoringFailure("FURNISHING_RESPONSE_INVALID")
            }
            try NativeFurnishingThumbnailRules.requireDisplay(item.details.rights)
            return (raw, item)
        }
        let (raw, item) = try await descriptor()
        let wire: DocumentValue = try await request(path + "/installed-thumbnail", requiresNativeReadCSRF: true)
        try checkInstalledFurnishingThumbnailScope(document, generation: held)
        let binding = try InstalledFurnishingThumbnail(value: wire, descriptor: raw, furnishing: item)
        let data = try await readPreviewBytes(path: path + "/installed-thumbnail/image", expectedBytes: binding.png.bytes,
                                             sha256: binding.png.sha256, mime: "image/png", invalidCode: "CATALOG_PREVIEW_INVALID",
                                             requireDigestHeader: true, requiresNativeReadCSRF: true, requireMimeHeader: true)
        try checkInstalledFurnishingThumbnailScope(document, generation: held)
        _ = try binding.png.checkedData(data)
        let latest: DocumentValue = try await request(path + "/installed-thumbnail", requiresNativeReadCSRF: true)
        try checkInstalledFurnishingThumbnailScope(document, generation: held)
        let (latestRaw, latestItem) = try await descriptor()
        guard latest == wire, latestRaw == raw, latestItem == item else { throw AuthoringFailure("MODEL_CONFLICT") }
        return InstalledFurnishingThumbnailImage(furnishing: item, binding: binding, data: data)
    }

    private func checkInfoStandApproval(_ furnishing: WorkspaceFurnishing, intakeId: String) async throws {
        guard let manifest = infoStandPreparationManifest else { throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE") }
        let intake = try await workspaceFurnishingIntake(intakeId)
        try intake.checkInfoStandApproval(furnishing, currentProducer: manifest)
    }

    public func reviewWorkspaceInfoStand(intakeId: String, furnishingId: String, version: Int) async throws -> WorkspaceFurnishing {
        let furnishing = try await workspaceFurnishing(furnishingId, version: version)
        try await checkInfoStandApproval(furnishing, intakeId: intakeId)
        _ = try await workspaceFurnishingModel(furnishing)
        return furnishing
    }

    public func prepareWorkspaceFurnishingPlacement(_ placement: WorkspaceFurnishingPlacement,
                                                   in document: NativeDocumentState,
                                                   expectedModelSHA256: String? = nil,
                                                   infoStandIntakeId: String? = nil) async throws -> NativeExhibitionDraft? {
        guard document.pending == nil, document.tenantId == tenant, session?.userId == document.principalId,
              let draft = document.draft else { throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE") }
        let heldGeneration = generation
        let furnishing = try await workspaceFurnishing(placement.furnishingId, version: placement.furnishingVersion)
        if furnishing.details.kind == .infoStand && admitsWorkspaceInfoStandPreparation {
            guard expectedModelSHA256 != nil, let infoStandIntakeId else {
                throw AuthoringFailure("FURNISHING_MODEL_APPROVAL_REQUIRED")
            }
            try await checkInfoStandApproval(furnishing, intakeId: infoStandIntakeId)
        } else if infoStandIntakeId != nil {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        if let expectedModelSHA256, furnishing.details.model.sha256 != expectedModelSHA256 {
            throw AuthoringFailure("MODEL_CONFLICT")
        }
        let next = try placement.applying(furnishing, to: draft, supportedExtensionVersion: supportedFurnishingExtensionVersion)
        _ = try await workspaceFurnishingModel(furnishing)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        if let next, admitsWorkspaceDefaultSeatProposal {
            let installedBackedBench = WorkspaceDefaultSeatProposal.isInstalledBackedBench(placement)
            if installedBackedBench || BenchSettings.isDefaultSeatModel(furnishing.details.model, kind: furnishing.details.kind) {
                let seated = try await defaultSeatProposal(placementIds: [placement.id], prospective: next, base: draft,
                                                           requireInstalledBackedBench: installedBackedBench)
                if seated == nil && !installedBackedBench { throw BenchSettings.invalid() }
                return seated ?? next
            }
        }
        return next
    }

    public func prepareWorkspaceCeilingRail(_ attachment: WorkspaceCeilingRailAttachment, furnishingId: String,
                                            in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        try await prepareWorkspaceCeilingRailInsertion([attachment], furnishingId: furnishingId, expectedModelSHA256: nil, in: document)
    }

    public func verifyOrdinaryCeilingRailFit(_ attachment: WorkspaceCeilingRailAttachment,
                                             furnishingId: String, in document: NativeDocumentState) async throws {
        guard !document.dirty, document.pending == nil, let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("EXHIBITION_EXPORT_SAVE_REQUIRED")
        }
        let held = generation
        let saved = try await exhibition(draft.id)
        let policy = try await nativeViewportPolicy(draft.id)
        guard saved.draft == draft, saved.etag == etag, policy.revision == saved.revision, policy.etag == etag,
              policy.confirmsOrdinaryDraft, generation == held else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let candidate = try await prepareWorkspaceCeilingRail(attachment, furnishingId: furnishingId, in: document)
        try await validateNativeViewportEdit(candidate ?? draft, etag: etag)
        try saved.requireSameComparison(await exhibition(draft.id))
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
    }

    func prepareWorkspaceCeilingRailInsertion(_ attachments: [WorkspaceCeilingRailAttachment], furnishingId: String,
                                              expectedModelSHA256: String?, in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard admitsWorkspaceCeilingRail, document.pending == nil, document.tenantId == tenant,
              session?.userId == document.principalId, let draft = document.draft else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        let held = generation
        let furnishing = try await workspaceFurnishing(furnishingId, version: 1)
        if let expectedModelSHA256, furnishing.details.model.sha256 != expectedModelSHA256 {
            throw AuthoringFailure("MODEL_CONFLICT")
        }
        let next = try WorkspaceCeilingRail.applying(attachments, furnishing: furnishing, to: draft,
                                                     supportedExtensionVersion: supportedFurnishingExtensionVersion)
        _ = try await workspaceFurnishingModel(furnishing)
        guard generation == held, admitsWorkspaceCeilingRail else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    public var admitsWorkspaceInfoStandReplacement: Bool {
        admitsWorkspaceFurnishings && session?.advertisesWorkspaceInfoStandReplacement == true
    }

    public func prepareWorkspaceCeilingRailReplacement(_ replacement: WorkspaceCeilingRailReplacement,
                                                       in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard admitsWorkspaceCeilingRail, document.pending == nil, !document.dirty,
              document.tenantId == tenant, session?.userId == document.principalId,
              let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        let held = generation
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let furnishing = try await workspaceFurnishing(replacement.furnishingId, version: 1)
        guard furnishing.details.kind == .ceilingRail, furnishing.details.model.sha256 == replacement.modelSHA256 else {
            throw AuthoringFailure("MODEL_CONFLICT")
        }
        let next = try WorkspaceCeilingRail.replacing(replacement, furnishing: furnishing, in: draft,
                                                     supportedExtensionVersion: supportedFurnishingExtensionVersion)
        _ = try await workspaceFurnishingModel(furnishing)
        // The authenticated existing validator owns both ordinary and bounded
        // editing authority. An ordinary-policy false is never an edit permit.
        try await validateNativeViewportEdit(next ?? draft, etag: etag)
        guard generation == held, admitsWorkspaceCeilingRail else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    public func prepareWorkspaceInfoStandReplacement(_ replacement: WorkspaceInfoStandReplacement,
                                                     in document: NativeDocumentState,
                                                     expectedModelSHA256: String,
                                                     intakeId: String) async throws -> NativeExhibitionDraft? {
        guard admitsWorkspaceInfoStandReplacement, document.pending == nil, document.tenantId == tenant,
              session?.userId == document.principalId, let draft = document.draft,
              document.savedEditVersion == draft.document["editVersion"].integer, let etag = document.etag,
              nativeImportDigest(expectedModelSHA256), workspaceFurnishingID(intakeId), UUID(uuidString: intakeId) != nil else {
            throw AuthoringFailure("WORKSPACE_INFO_STAND_REPLACEMENT_UNAVAILABLE")
        }
        let heldGeneration = generation
        let policy = try await nativeViewportPolicy(draft.id)
        try SurfaceMaterialTextureRequest.requireEditingPolicy(policy, document: document)
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let furnishing = try await workspaceFurnishing(replacement.placement.furnishingId, version: replacement.placement.furnishingVersion)
        guard furnishing.details.kind == .infoStand, furnishing.details.model.sha256 == expectedModelSHA256 else {
            throw AuthoringFailure("MODEL_CONFLICT")
        }
        // Keep the existing producer/approval rules; the replacement profile is
        // not a substitute for approval of a prepared registration.
        let intake = try await workspaceFurnishingIntake(intakeId)
        guard intake.phase == .registered, intake.declaration.kind == .infoStand, intake.furnishing == furnishing else {
            throw AuthoringFailure("FURNISHING_MODEL_APPROVAL_REQUIRED")
        }
        if intake.preparation != nil {
            guard let manifest = infoStandPreparationManifest else { throw AuthoringFailure("FURNISHING_MODEL_APPROVAL_REQUIRED") }
            try intake.checkInfoStandApproval(furnishing, currentProducer: manifest)
        }
        let next = try replacement.applying(furnishing, to: draft, supportedExtensionVersion: supportedFurnishingExtensionVersion)
        _ = try await workspaceFurnishingModel(furnishing)
        try await validateNativeViewportEdit(next ?? draft, etag: etag)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    var admitsWorkspaceDefaultSeatProposal: Bool {
        admitsWorkspaceFurnishings && session?.nativeDefaultSeatProposalProfile == "default-seat-proposal-v1"
    }

    private func defaultSeatProposal(placementIds: [String], prospective: NativeExhibitionDraft,
                                     base: NativeExhibitionDraft,
                                     requireInstalledBackedBench: Bool = false) async throws -> NativeExhibitionDraft? {
        let heldGeneration = generation
        let proposal = try WorkspaceDefaultSeatProposal(draft: prospective, placementIds: placementIds)
        var installedBackedBenchAuthorized = false
        if try proposal.needsInstalledBackedBenchAuthorization() {
            installedBackedBenchAuthorized = try await hasInstalledBackedBench()
        }
        try Task.checkCancellation()
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        if requireInstalledBackedBench && !installedBackedBenchAuthorized { return nil }
        let body = try encoded(proposal)
        guard body.count <= 1_048_576 else { throw AuthoringFailure("EXHIBITION_SIZE_LIMIT") }
        let response: DocumentValue = try await request(studioPrefix + "/native-default-seat-proposal", method: "POST", body: body)
        try Task.checkCancellation()
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try proposal.applying(response, to: base, installedBackedBenchAuthorized: installedBackedBenchAuthorized)
    }

    private func hasInstalledBackedBench() async throws -> Bool {
        var cursor: String?
        var seen = Set<String>()
        repeat {
            let page = try await workspaceFurnishings(cursor: cursor)
            if let item = page.items.first(where: { $0.id == WorkspaceDefaultSeatProposal.installedBackedBenchId }) {
                return item.installedCatalog == true && item.version == 1 && item.kind == .bench && item.rightsAvailability.display
            }
            cursor = page.nextCursor
            if let cursor, !seen.insert(cursor).inserted { throw AuthoringFailure("FURNISHING_RESPONSE_INVALID") }
        } while cursor != nil
        return false
    }

    func prepareWorkspaceDefaultSeatRetrofit(placementIds: [String], in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard admitsWorkspaceDefaultSeatProposal, let draft = document.draft else {
            throw AuthoringFailure("WORKSPACE_BENCH_SEAT_UNAVAILABLE")
        }
        let heldGeneration = generation
        let policy = try await workspaceBenchSeatPolicy(in: document)
        let saved = try await exhibition(draft.id)
        guard saved.etag == policy.etag, saved.draft == draft else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let next = try await defaultSeatProposal(placementIds: placementIds, prospective: draft, base: draft)
        try saved.requireSameComparison(await exhibition(draft.id))
        try Task.checkCancellation()
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    private func furnishingWalkingCollisionDraft(_ document: NativeDocumentState) throws -> NativeExhibitionDraft {
        guard nativeSession, !authenticationBusy, document.tenantId == tenant, session?.userId == document.principalId,
              session?.advertisesFurnishingWalkingCollision == true,
              document.pending == nil, let draft = document.draft else {
            throw AuthoringFailure("FURNISHING_WALKING_COLLISION_UNAVAILABLE")
        }
        return draft
    }

    private func furnishingWalkingCollisionRequest(_ operation: String, input: some Encodable) async throws -> DocumentValue {
        let heldGeneration = generation
        let body = try encoded(input)
        guard body.count <= 1_048_576 else { throw AuthoringFailure("EXHIBITION_SIZE_LIMIT") }
        let response: DocumentValue = try await request(studioPrefix + "/native-furnishing-walking-collision-" + operation,
                                                       method: "POST", body: body)
        try Task.checkCancellation()
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return response
    }

    private func furnishingWalkingCollisionEvaluation(in document: NativeDocumentState) async throws -> FurnishingWalkingCollisionEvaluation {
        struct Input: Encodable { let draft: NativeExhibitionDraft }
        let draft = try furnishingWalkingCollisionDraft(document)
        let response = try await furnishingWalkingCollisionRequest("evaluation", input: Input(draft: draft))
        return try FurnishingWalkingCollisionEvaluation(response, in: draft)
    }

    func evaluateFurnishingWalkingCollision(in document: NativeDocumentState) async throws -> DocumentValue {
        try await furnishingWalkingCollisionEvaluation(in: document).value
    }

    public func furnishingWalkingCollisionTargets(in document: NativeDocumentState) async throws -> [FurnishingWalkingCollisionState] {
        try await furnishingWalkingCollisionEvaluation(in: document).targets
    }

    public func prepareFurnishingWalkingCollision(target: FurnishingWalkingCollisionTarget, setting: FurnishingWalkingCollisionSetting,
                                                 in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        let draft = try furnishingWalkingCollisionDraft(document)
        let proposal = FurnishingWalkingCollisionProposal(draft: draft, target: target, setting: setting)
        let response = try await furnishingWalkingCollisionRequest("proposal", input: proposal)
        return try proposal.applying(response)
    }

    public func workspaceBenchSeatPolicy(in document: NativeDocumentState) async throws -> NativeViewportPolicy {
        guard admitsWorkspaceFurnishings, document.tenantId == tenant, session?.userId == document.principalId,
              !document.dirty, document.pending == nil, let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("WORKSPACE_BENCH_SEAT_UNAVAILABLE")
        }
        let heldGeneration = generation
        let policy = try await nativeViewportPolicy(draft.id)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard policy.etag == etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        guard policy.workspaceBenchSeatProfile == "workspace-bench-seat-v1",
              !policy.boundedReadOnly, policy.boundedEditRequired == false,
              policy.boundedProfile != nil, policy.editingCapability == nil else {
            throw AuthoringFailure("WORKSPACE_BENCH_SEAT_UNAVAILABLE")
        }
        return policy
    }

    /// A registered, reviewed replacement changes only the existing backed
    /// bench visual link. Validation is repeated for check and Apply; Save is
    /// still a separate normal server operation.
    public func prepareWorkspaceBenchVisualReplacement(_ replacement: WorkspaceBenchVisualReplacement,
                                                        intakeId: String,
                                                        in document: NativeDocumentState) async throws -> NativeExhibitionDraft {
        let held = generation
        let policy = try await workspaceBenchSeatPolicy(in: document)
        guard let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("WORKSPACE_BENCH_SEAT_UNAVAILABLE")
        }
        let saved = try await exhibition(draft.id)
        guard saved.draft == draft, saved.etag == etag, saved.revision == policy.revision else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let intake = try await workspaceFurnishingIntake(intakeId)
        let furnishing = try await workspaceFurnishing(replacement.furnishingId, version: 1)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard intake.approvesBenchReplacement(furnishing),
              furnishing.details.rights.permissions.display, furnishing.details.rights.permissions.export else {
            throw AuthoringFailure("FURNISHING_MODEL_APPROVAL_REQUIRED")
        }
        let next = try replacement.applying(furnishing, to: draft,
            supportedExtensionVersion: supportedFurnishingExtensionVersion)
        _ = try await workspaceFurnishingModel(furnishing)
        try await validateNativeViewportEdit(next, etag: etag)
        let latest = try await workspaceBenchSeatPolicy(in: document)
        let current = try await exhibition(draft.id)
        let registered = try await workspaceFurnishingIntake(intakeId)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard latest.etag == etag, latest.revision == policy.revision, current.etag == etag,
              current.revision == saved.revision, current.draft == draft,
              registered.approvesBenchReplacement(furnishing), registered.requestId == intake.requestId,
              registered.declaration == intake.declaration, registered.preparation == intake.preparation else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        return next
    }

    public func prepareWorkspaceBenchModelForward(_ command: WorkspaceBenchModelForward,
                                                  in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard session?.workspaceBenchModelForwardProfile == WorkspaceBenchModelForward.profile else {
            throw AuthoringFailure("BENCH_MODEL_FORWARD_UNAVAILABLE")
        }
        let held = generation
        let policy = try await workspaceBenchSeatPolicy(in: document)
        guard let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("WORKSPACE_BENCH_SEAT_UNAVAILABLE")
        }
        let saved = try await exhibition(draft.id)
        guard saved.draft == draft, saved.etag == etag, saved.revision == policy.revision else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let next = try command.applying(to: draft)
        let furnishing = try await workspaceFurnishing(command.furnishingId, version: 1)
        let descriptor = try JSONDecoder().decode(DocumentValue.self, from: JSONEncoder().encode(furnishing))
        guard furnishing.details.kind == .bench, furnishing.details.model.sha256 == command.modelSha256,
              furnishing.details.rights.permissions.display,
              draft.candidate["extensions"][WorkspaceFurnishingPlacement.namespace]["furnishings"].items?
                  .filter({ $0["id"].string == command.furnishingId }) == [descriptor] else {
            throw AuthoringFailure("BENCH_MODEL_FORWARD_REFERENCE")
        }
        _ = try await workspaceFurnishingModel(furnishing)
        try await validateNativeViewportEdit(next ?? draft, etag: etag)
        let latest = try await workspaceBenchSeatPolicy(in: document)
        let current = try await exhibition(draft.id)
        guard generation == held, session?.workspaceBenchModelForwardProfile == WorkspaceBenchModelForward.profile else {
            throw AuthoringFailure("ACCOUNT_CHANGED")
        }
        guard latest.revision == policy.revision, current.revision == saved.revision,
              current.etag == etag, current.draft == draft else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        return next
    }

    public func prepareWorkspaceBenchSeat(_ attachment: WorkspaceBenchSeatAttachment,
                                         in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        let heldGeneration = generation
        let policy = try await workspaceBenchSeatPolicy(in: document)
        guard let draft = document.draft else { throw AuthoringFailure("WORKSPACE_BENCH_SEAT_UNAVAILABLE") }
        let saved = try await exhibition(draft.id)
        guard saved.etag == policy.etag, saved.draft == draft else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let furnishing = try await workspaceFurnishing(attachment.furnishingId, version: attachment.furnishingVersion)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let next = try attachment.applying(furnishing, to: draft)
        if try BenchSettings.list(in: draft).contains(where: { $0.id == attachment.benchId && $0.kind == .backed }) {
            _ = try await workspaceFurnishingModel(furnishing)
            guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        }
        try await validateNativeViewportEdit(next ?? draft, etag: policy.etag)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    /// Validates the fixed typed proposal against the current saved owner/head.
    /// The server check is repeated at Apply; ordinary Save remains separate.
    func validateProceduralFrameClear(_ proposal: NativeProceduralFrameClear.Proposal,
                                      in document: NativeDocumentState) async throws {
        guard admitsWorkspaceArtworkFrames, nativeSession, !authenticationBusy, let session,
              document.tenantId == tenant, document.principalId == session.userId,
              !document.dirty, document.pending == nil, let draft = document.draft,
              let etag = document.etag else { throw AuthoringFailure("PROCEDURAL_FRAME_CLEAR_UNAVAILABLE") }
        let held = generation
        let live = try await verifyRetainedSession(session)
        guard live.workspaceFurnishingProfile == "workspace-furnishing-intake-v1",
              live.advertisesWorkspaceArtworkFrame else { throw AuthoringFailure("PROCEDURAL_FRAME_CLEAR_UNAVAILABLE") }
        let policy = try await nativeViewportPolicy(draft.id)
        let saved = try await exhibition(draft.id)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        guard saved.draft == draft, saved.etag == etag, policy.etag == etag,
              policy.revision == saved.revision, policy.exhibitionId == draft.id else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        guard policy.confirmsOrdinaryDraft || (policy.boundedProfile == true
            && !policy.boundedReadOnly && policy.boundedEditRequired == false
            && policy.editingCapability == nil) else {
            throw AuthoringFailure("PROCEDURAL_FRAME_CLEAR_UNAVAILABLE")
        }
        let next = try proposal.apply(to: draft)
        try await validateNativeViewportEdit(next, etag: etag)
        guard generation == held else { throw AuthoringFailure("ACCOUNT_CHANGED") }
    }

    func validateNativeViewportEdit(_ draft: NativeExhibitionDraft, etag: String) async throws {
        struct Input: Encodable { let requestId: String; let draft: NativeExhibitionDraft }
        struct Validation: Decodable { let valid: Bool }
        let body = try encoded(Input(requestId: UUID().uuidString.lowercased(), draft: draft))
        guard body.count <= 1_048_576 else { throw AuthoringFailure("EXHIBITION_SIZE_LIMIT") }
        let path = studioPrefix + "/exhibitions/" + (try identifier(draft.id)) + "/native-viewport-check"
        let response: Validation = try await request(path, method: "POST", body: body, ifMatch: etag)
        guard response.valid else { throw AuthoringFailure("DRAFT_INVALID") }
    }

    private nonisolated static func supportsR285PlainBaseboardRuntime(manifest: String) -> Bool {
        #if DEBUG && os(macOS)
        manifest == "f5f135851f2729bece3e7c89f3e1ea5c5d5d6580d85a399e078beb5827d2c13c"
        #else
        false
        #endif
    }

    nonisolated static func supportsSavedHeadAuthoringRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == savedHeadModularRuntimeManifestPin || manifest == savedHeadMuseumCaptionManifestPin
            || manifest == savedHeadPreparedSignAudioManifestPin || manifest == placedExitDoorRuntimePin
            || supportsR285PlainBaseboardRuntime(manifest: manifest)
        #else
        false
        #endif
    }

    nonisolated static func supportsPinnedStartupDrain(manifest: String) -> Bool {
        #if DEBUG
        supportsOwnerLocalOriginalRuntime(manifest: manifest) || supportsR285RoomFillExitRuntime(manifest: manifest)
            || supportsR285SupplementalFillRuntime(manifest: manifest)
            || supportsR285InitialProductImageRuntime(manifest: manifest)
            || supportsR285ClosingArticulationRuntime(manifest: manifest)
            || supportsR285SettledHayesRuntime(manifest: manifest)
            || supportsR285PlainBaseboardRuntime(manifest: manifest)
            || manifest == savedHeadPreparedSignAudioManifestPin || manifest == placedExitDoorRuntimePin
            || supportsDefaultSeatRuntime(manifest: manifest)
            || supportsCarriedRestoreBenchRuntime(manifest: manifest)
            || supportsPreReadyPreservationReadback(manifest: manifest)
            || manifest == selectedArtworkThumbnailRuntimePin
            || manifest == "979489bc659e068e5cd4a24df36f500ca02e65c96c041cd2e9d88af127cb8c4c"
            || manifest == "f27857e0acce017f8e9594b9b5cb6cba3a1fd9d12168cc000af8efa762f25f26" || manifest == "4931d9d9819541a93eec26f8b0e6b49b91138fee6f324eb3577d862d23042156" || manifest == "abe21aec0226f969d9d22bb297b17f402d7e6d0688f5a600c57088973fb33d56" || manifest == "ac4b4c214179eb74351d1786291d8cab53f5f7b290fca33a4d1090db43b373fd" || manifest == "899c866846127b435794ecc4b07ea8e69328a2432450189ab31eb9b88a43cb59" || manifest == "9d122f7fc6718601c5f7dea1b332dc744c604b6f71c11b32cf6f384c2d87cbc0" || manifest == "9cc5b33143c6fc887e405f96952a8a96c4b17cde573ebf77bc77b8f72c55651b" || manifest == "9e18823be762d34a2f272e0e26550ac6536fb9910b99c02c1a95db7ee3d5934c" || manifest == "227b37233443c437d8efb768b8305df2a32142029cb04f5e42e437d357570d19"
            || manifest == "42477130f6e4c5d8d0e1b73da61421aac42d67e6b3073c1780ae032d5f50b319"
            || manifest == "d81ad0bcbf9a3b5776059693303aabb563b166b12e9728b3266b0b63415b23f8"
            || manifest == "41e741a15bedf72750de1033c3afd462503fc5901100a1660caf14ce25a980a1"
            || manifest == "290fdd125f157e6a7c4578490f33aa205b355772256f1e535e574ffbcb589354"
            || manifest == "7af55e9ecddb2da8a76e5985fbb184e59150ca5b7c799a058cbc7d334bd48a29"
            || manifest == "09eacf46cabcc7564d0ad9dee50bf5c40f398a69667d8886e9558d6db67fdbd1"
            || manifest == "9e74b420d6c2d232294443d6db1e96a5e73828dfe164c7a74cec4e638999eb02"
            || manifest == "25e23515bfb51b634c34410fd3806d8e0d94443cad3c8baf57fda3335a7e8aae"
        #else
        false
        #endif
    }

    nonisolated static func supportsDefaultSeatRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == defaultSeatRuntimePin || manifest == backedBenchRuntimePin || manifest == bottomCatalogRuntimePin
        #else
        false
        #endif
    }

    nonisolated static func supportsCarriedRestoreBenchRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == carriedRestoreBenchRuntimePin
        #else
        false
        #endif
    }

    nonisolated static func supportsWalkingCollisionRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == walkingCollisionRuntimePin
        #else
        false
        #endif
    }

    nonisolated static func supportsPreReadyPreservationReadback(manifest: String) -> Bool {
        #if DEBUG
        manifest == preparedSignPreReadyPreservationManifestPin
            || manifest == preparedSignPreReadyHayesPreservationManifestPin
        #else
        false
        #endif
    }

    nonisolated static func supportsInfoStandPreparationRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == workspaceInfoStandPreparationManifestPin
        #else
        false
        #endif
    }

    nonisolated static func supportsPrivateRoomIndirectRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == "4e89c5f57c1d1efaa302e829b7347f3c569e8ae167ec8412e77f4f3abf72fa9b"
            || manifest == "1d37aacf445158da7398db3af7705731a7fac1876d962b7d45b16b1914730582"
        #else
        false
        #endif
    }

    nonisolated static func supportsOrdinarySavedHeadStaticRuntime(manifest: String) -> Bool {
        #if DEBUG
        // Its debug admission is scoped to the ordinary catalogue and thumbnails.
        guard manifest != "25e23515bfb51b634c34410fd3806d8e0d94443cad3c8baf57fda3335a7e8aae" else { return false }
        return manifest == workspaceInfoStandPreparationManifestPin
            || supportsOrdinaryPartialWallPortal(manifest: manifest)
            || supportsPrivateRoomIndirectRuntime(manifest: manifest)
            || supportsR285PlainBaseboardRuntime(manifest: manifest)
            || supportsBenchBaseColorPreparationRuntime(manifest: manifest)
            || supportsSelectedArtworkThumbnailRuntime(manifest: manifest)
            || supportsCurrentImageThumbnailRuntime(manifest: manifest)
            || NativeFloorRuntime.supportsRecordedDefault(manifestSHA256: manifest)
        #else
        false
        #endif
    }

    nonisolated static func supportsWorkspaceFurnishingThumbnailRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == furnishingThumbnail050RuntimeManifestPin
            || supportsCombinedThumbnailRuntime(manifest: manifest)
        #else
        false
        #endif
    }

    nonisolated static func supportsOrdinaryNativePublicationRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == nativePublicationCapacityManifestPin
            || manifest == "22d253f8928d7dee5e2d01e8ce65e20cd24f10b7bfa0251b1eb8371aca8e8fc9"
            || manifest == "49f05729bfe39c7e2a228888c6541f5e22e08057f1e07bf04a66055a2016e861"
            || manifest == "e41df146d7097fd6964564de3d2f82b4bb766dba5377ec7f938896955fea39b0"
            || manifest == "3e05e41286c517d5304299bdd987b8e5b6fe08ab8396dee3804feeb0f0c4f670"
            || manifest == "eac64ed106bdac283c1aa0c6c3dee5541c98919ed4a67bd9e5509b21496b5bce"
            || manifest == portalHayesRuntimeManifestPin
            || manifest == sceneRuntimeManifestPin
            || manifest == thumbnailFreshnessRuntimeManifestPin
            || manifest == completeStaticRuntimeManifestPin
            || manifest == fixtureAuthoringRuntimeManifestPin
            || manifest == default17RuntimeManifestPin
            || manifest == default111RuntimeManifestPin
            || manifest == selectedArtworkThumbnailRuntimePin
            || manifest == furnishingThumbnail050RuntimeManifestPin
        #else
        false
        #endif
    }

    var admitsSavedHeadAuthoring: Bool { hasSavedHeadAuthoringAdmission() }

    private func hasSavedHeadAuthoringAdmission(forCarriedPlaqueUpdate: Bool = false) -> Bool {
        // The helper already binds this native session to its verified runtime.
        // The live server advertises the operation it actually implements;
        // dated validation-build hashes must not replace that capability.
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeAuthoringProposalProfile == "saved-head-v1"
    }

    nonisolated static func supportsRenderedSculptureThumbnailOexRuntime(manifest: String) -> Bool {
        #if DEBUG
        manifest == renderedSculptureThumbnailOexRuntimeManifestPin
        #else
        false
        #endif
    }

    var admitsRenderedSculptureThumbnailOex: Bool {
        nativeSession && !authenticationBusy
            && Self.supportsRenderedSculptureThumbnailOexRuntime(manifest: nativeRuntimeManifestSHA256 ?? "")
            && session?.nativeOexExportProfile == "bounded-file-v1"
    }

    var admitsNativeFixtureAuthoringProposal: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeSceneAuthoringProposalProfile == "saved-head-scene-v1"
            && session?.nativeFixtureAuthoringProposalProfile == "saved-head-fixture-v1"
    }

    var admitsNativeDoorPairProposal: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeSceneAuthoringProposalProfile == "saved-head-scene-v1"
            && session?.nativeDoorPairAuthoringProfile == NativeDoorPairProposal.profile
    }

    private var admitsReciprocalDoorEdit: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeSceneAuthoringProposalProfile == "saved-head-scene-v1"
            && session?.nativeDoorPairEditProfile == NativeReciprocalDoorEdit.profile
    }

    public func prepareReciprocalDoorEdit(_ edit: NativeReciprocalDoorEdit, in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard admitsReciprocalDoorEdit, let session, document.tenantId == tenant,
              document.principalId == session.userId, !document.dirty, document.pending == nil,
              let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
        let held = generation
        let live = try await verifyRetainedSession(session)
        guard generation == held, live.nativeSceneAuthoringProposalProfile == "saved-head-scene-v1",
              live.nativeDoorPairEditProfile == NativeReciprocalDoorEdit.profile,
              !edit.frame.changes || (live.advertisesWorkspacePortalFinish && admitsWorkspacePortalFinish) else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft, generation == held else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        var registered: WorkspaceFurnishing?
        if case .select(let id) = edit.frame { registered = try await workspaceFurnishing(id, version: 1) }
        guard generation == held, admitsReciprocalDoorEdit else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let proposal = try edit.request(in: document, requestId: UUID().uuidString.lowercased())
        let reply = try await nativeAuthoringProposal(exhibitionId: draft.id, studioRevision: saved.revision, etag: etag, proposal: proposal)
        guard generation == held, admitsReciprocalDoorEdit else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return try edit.checkedReply(reply, request: proposal, draft: draft, approvedFrame: registered)
    }

    public var admitsFrameImageFitReconciliation: Bool {
        admitsWorkspaceArtworkFrames && nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeAuthoringProposalProfile == "saved-head-v1"
            && session?.nativeFrameImageFitProposalProfile == FrameImageFitReconciliationRequest.profile
    }

    private func requireLiveFrameImageFitReconciliation() async throws {
        guard admitsFrameImageFitReconciliation, let session else { throw AuthoringFailure("FRAME_IMAGE_FIT_UNAVAILABLE") }
        let live = try await verifyRetainedSession(session)
        guard live.nativeAuthoringProposalProfile == "saved-head-v1", live.advertisesWorkspaceArtworkFrame,
              live.nativeFrameImageFitProposalProfile == FrameImageFitReconciliationRequest.profile else {
            throw AuthoringFailure("FRAME_IMAGE_FIT_UNAVAILABLE")
        }
    }

    public func prepareFrameImageFitReconciliation(placementId: String,
                                                    in document: NativeDocumentState) async throws -> FrameImageFitReconciliationPreview {
        guard admitsFrameImageFitReconciliation, document.tenantId == tenant,
              document.principalId == session?.userId else { throw AuthoringFailure("FRAME_IMAGE_FIT_UNAVAILABLE") }
        guard !document.dirty, document.pending == nil, let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("FRAME_SAVED_DRAFT_REQUIRED")
        }
        let heldGeneration = generation
        try await requireLiveFrameImageFitReconciliation()
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft else { throw AuthoringFailure("REMOTE_CONFLICT", status: 412) }
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let frame = ViewportFrame(epoch: UUID().uuidString.lowercased(), sequence: 1,
            tenantId: document.tenantId, principalId: document.principalId, draft: saved.draft,
            selection: .init(kind: "placement", id: placementId), mode: "select", view: "front", disabled: false,
            workspaceId: document.workspaceId, baseETag: etag)
        let proposal = try FrameImageFitReconciliationRequest(placementId: placementId, frame: frame)
        let reply = try await nativeAuthoringProposal(exhibitionId: draft.id, studioRevision: saved.revision,
                                                     etag: etag, proposal: proposal.value)
        let preview = try proposal.checkedReply(reply)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try await validateNativeViewportEdit(try preview.apply(to: saved.draft) ?? saved.draft, etag: etag)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        try await requireLiveFrameImageFitReconciliation()
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return preview
    }

    public func validateFrameImageFitReconciliation(_ preview: FrameImageFitReconciliationPreview,
                                                     in document: NativeDocumentState) async throws {
        let fresh = try await prepareFrameImageFitReconciliation(placementId: preview.placementId, in: document)
        guard fresh.base == preview.base, fresh.candidate == preview.candidate, fresh.changed == preview.changed else {
            throw AuthoringFailure("FRAME_TARGET_STALE")
        }
    }

    public var admitsNativeLightObjectAuthoringProposal: Bool {
        nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
            && session?.nativeSceneAuthoringProposalProfile == "saved-head-scene-v1"
            && session?.nativeLightObjectAuthoringProposalProfile == LightObjectAuthoring.profile
    }

    public var admitsNativeFixtureFirstAuthoring: Bool {
        admitsNativeLightObjectAuthoringProposal && session?.advertisesFixtureFirstAuthoring == true
    }

    public var admitsNativeSpotBeamFit: Bool {
        admitsNativeLightObjectAuthoringProposal && session?.advertisesSpotBeamFit == true
    }

    public var admitsNativeTrackSpotAim: Bool {
        admitsNativeLightObjectAuthoringProposal && session?.nativeTrackSpotAimProfile == NativeTrackSpotAim.profile
    }

    /// Reuse the existing typed saved-head SDK transport for a Native preview.
    /// This is a pure proposal: it never writes the draft or saves an exhibition.
    public func prepareNativeLightObject(_ proposal: LightObjectRequest, in document: NativeDocumentState,
                                        saved: NativeStudioResponse) async throws -> LightObjectPreview {
        guard admitsNativeLightObjectAuthoringProposal, let session,
              (NativeTrackSpotAim.binding(in: proposal.frame.draft, lightId: proposal.sourceLightId) == .null || admitsNativeTrackSpotAim),
              !document.dirty, document.pending == nil, let draft = document.draft,
              document.tenantId == tenant, document.principalId == session.userId,
              proposal.frame.tenantId == document.tenantId, proposal.frame.principalId == document.principalId,
              proposal.frame.workspaceId == document.workspaceId, proposal.frame.baseETag == document.etag,
              draft == proposal.frame.draft, saved.draft == draft, saved.etag == document.etag else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
        let reply = try await nativeAuthoringProposal(exhibitionId: draft.id, studioRevision: saved.revision,
            etag: saved.etag, proposal: proposal.value)
        return try proposal.checkedReply(reply)
    }

    nonisolated static func checkLightCreationProposal(_ operation: String, fixtureFirst: Bool,
                                                       supplementalFill: Bool) throws {
        if fixtureFirst && operation == "add-light" {
            throw AuthoringFailure("LIGHT_FIXTURE_REQUIRED", status: 422)
        }
        guard operation != LightObjectAuthoring.addWithFixture || fixtureFirst,
              operation != NativeAutomationScene.supplementalCeilingFillCommand || supplementalFill else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
    }

    public func recordedFloorReadiness(in document: NativeDocumentState) async throws -> [RecordedFloorStatus] {
        guard let session, session.advertisesRecordedFloorDefault, session.nativePublicationProfile == "bounded-local-v1",
              !document.dirty, document.pending == nil, let draft = document.draft, let etag = document.etag,
              document.tenantId == tenant, document.principalId == session.userId else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
        let heldGeneration = generation
        let comparison = try await exhibition(draft.id)
        guard comparison.draft == draft, comparison.etag == etag else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let path = studioPrefix + "/exhibitions/" + (try identifier(draft.id)) + "/ready"
        let reply: DocumentValue = try await request(path, ifMatch: etag, publicationProfile: "bounded-local-v1", timeout: 120)
        try comparison.requireSameComparison(await exhibition(draft.id))
        guard generation == heldGeneration, reply["etag"] == .string(etag), let records = reply["floorRecordings"].items else {
            throw AuthoringFailure("FLOOR_RECORDING_RESPONSE_INVALID")
        }
        let targets = try FloorSettings.targets(in: draft.candidate).filter { FloorSettings.isActive($0, in: draft.candidate) }
        let status = try records.map(RecordedFloorStatus.init)
        let byKey = status.map { record in
            FloorSettings.Target(kind: record.surfaceId == nil ? .roomBase : .surface,
                                 id: record.surfaceId ?? record.roomId).key
        }
        guard byKey.count == targets.count, Set(byKey) == Set(targets.map(\.key)),
              status.allSatisfy({ record in
                  if let id = record.surfaceId {
                      return draft.candidate["surfaces"].items?.contains {
                          $0["id"].string?.lowercased() == id.lowercased() && $0["roomId"].string?.lowercased() == record.roomId.lowercased()
                      } == true
                  }
                  return draft.rooms.contains { $0["id"].string?.lowercased() == record.roomId.lowercased() }
              }) else { throw AuthoringFailure("FLOOR_RECORDING_RESPONSE_INVALID") }
        return status
    }

    public func prepareRecordedFloor(_ command: RecordedFloorCommand, in document: NativeDocumentState) async throws -> RecordedFloorPreview {
        guard nativeSession, !authenticationBusy, nativeRuntimeManifestSHA256 != nil,
              let session, session.advertisesRecordedFloorDefault,
              !document.dirty, document.pending == nil, let draft = document.draft, let etag = document.etag,
              document.tenantId == tenant, document.principalId == session.userId else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
        let heldGeneration = generation
        let saved = try await exhibition(draft.id)
        let policy = try await nativeViewportPolicy(draft.id)
        guard saved.draft == draft, saved.etag == etag, policy.etag == etag, policy.revision == saved.revision,
              policy.exhibitionId == draft.id, policy.confirmsOrdinaryDraft, generation == heldGeneration else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        let proposal = try RecordedFloorProposal(command: command, document: document)
        let live = try await verifyRetainedSession(session)
        guard live.advertisesRecordedFloorDefault, generation == heldGeneration else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
        let reply = try await nativeAuthoringProposal(exhibitionId: draft.id, studioRevision: saved.revision,
                                                     etag: etag, proposal: proposal.value)
        let preview = try proposal.checkedReply(reply)
        let latest = try await exhibition(draft.id)
        let latestPolicy = try await nativeViewportPolicy(draft.id)
        try saved.requireSameComparison(latest)
        guard latestPolicy.exhibitionId == draft.id, latestPolicy.revision == saved.revision, latestPolicy.etag == etag,
              latestPolicy.confirmsOrdinaryDraft, generation == heldGeneration else {
            throw AuthoringFailure("EXHIBITION_COMPARISON_STALE")
        }
        return preview
    }

    func nativeAuthoringProposal(exhibitionId: String, studioRevision: Int, etag: String,
                                 proposal: DocumentValue) async throws -> DocumentValue {
        let operation = proposal["type"].string ?? ""
        let recordedFloor = ["select-floor-material", "reset-floor-sound"].contains(operation)
        let placementVoice = operation == "set-placement-voice"
        let lightObject = LightObjectAuthoring.commands.contains(operation)
        let fixture = ["set-furnishing-visual", "set-light-attachment"].contains(operation)
        let supplementalFill = operation == NativeAutomationScene.supplementalCeilingFillCommand
        let scene = recordedFloor || supplementalFill || ["set-pedestal", "add-light", "set-light-details"].contains(operation)
        let frameImageFit = operation == "reconcile-frame-image-fit"
        let budgetPolicy = operation == "set-viewer-budget-policy"
        let doorPair = operation == NativeDoorPairProposal.command
        let reciprocalEdit = operation == NativeReciprocalDoorEdit.operation
        let admitted = reciprocalEdit ? admitsReciprocalDoorEdit : doorPair ? admitsNativeDoorPairProposal : budgetPolicy ? admitsViewerBudgetPolicy : frameImageFit ? admitsFrameImageFitReconciliation : lightObject ? admitsNativeLightObjectAuthoringProposal : fixture ? admitsNativeFixtureAuthoringProposal : scene
            ? nativeSession && !authenticationBusy && nativeRuntimeManifestSHA256 != nil
                && session?.nativeSceneAuthoringProposalProfile == "saved-head-scene-v1"
            : hasSavedHeadAuthoringAdmission()
        try Self.checkLightCreationProposal(operation, fixtureFirst: admitsNativeFixtureFirstAuthoring,
                                            supplementalFill: admitsRoomSupplementalCeilingFill)
        guard admitted,
              !NativeTrackSpotAim.requiresCapability(proposal) || admitsNativeTrackSpotAim,
              let session, !recordedFloor || session.advertisesRecordedFloorDefault,
              proposal["fitBeam"] == .null || (operation == "set-light-object" && admitsNativeSpotBeamFit),
              operation != "set-room-base-light-placement" || session.advertisesRoomBaseLightPlacement,
              operation != "set-room-ceiling-fill-brightness" || session.advertisesRoomCeilingFill,
              operation != "set-room-ceiling-fill-brightness" || !RoomCeilingFill.usesDefault(proposal)
                  || session.advertisesRoomCeilingFillDefault,
              operation != "set-room-ceiling-fill-brightness" || proposal["spaceLightingMode"] == .null
                  || session.advertisesRoomLocalCeilingFill else {
            throw AuthoringFailure("NATIVE_AUTHORING_PROPOSAL_UNAVAILABLE")
        }
        guard (1...Int(Int32.max)).contains(studioRevision), etag.hasPrefix("\"studio-r\(studioRevision)-"),
              proposal["tenantId"].string == tenant, proposal["principalId"].string == session.userId,
              (reciprocalEdit || doorPair || placementVoice || budgetPolicy || frameImageFit || lightObject || scene || fixture || ["add-plaque", "set-plaque", "set-wall-finish"].contains(operation)) else {
            throw AuthoringFailure("EXHIBITION_SCOPE_CHANGED")
        }
        struct Input: Encodable { let expectedRevision: Int; let request: DocumentValue }
        let body = try encoded(Input(expectedRevision: studioRevision, request: proposal))
        guard body.count <= 66_560 else { throw AuthoringFailure("EXHIBITION_SIZE_LIMIT") }
        let path = studioPrefix + "/exhibitions/" + (try identifier(exhibitionId)) + "/native-authoring-proposal"
        return try await request(path, method: "POST", body: body, ifMatch: etag, expectedResponseETag: etag,
                                 trackSpotAimProposal: NativeTrackSpotAim.requiresCapability(proposal), doorPairEditProposal: reciprocalEdit)
    }

    public func prepareWorkspaceArtworkFrame(_ command: WorkspaceArtworkFrameCommand,
                                             in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        try await prepareWorkspaceArtworkFrame(in: document) { draft in
            switch command {
            case .attach(let attachment):
                try attachment.checkTarget(in: draft)
                let furnishing = try await workspaceFurnishing(attachment.furnishingId, version: attachment.furnishingVersion)
                return (command, furnishing)
            case .detach:
                return (command, nil)
            }
        }
    }

    public func prepareSelectedWorkspaceArtworkFrame(_ selection: WorkspaceFurnishingSummary,
                                                      placementId: String, artworkRevisionId: String, assetId: String,
                                                      in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        try await prepareWorkspaceArtworkFrame(in: document) { _ in
            guard selection.kind == .artworkFrame else { throw AuthoringFailure("FRAME_ASSET_UNSUPPORTED") }
            let furnishing = try await workspaceFurnishing(selection.id, version: selection.version)
            let attachment = WorkspaceArtworkFrameAttachment(placementId: placementId,
                artworkRevisionId: artworkRevisionId, assetId: assetId, furnishingId: furnishing.id,
                furnishingVersion: furnishing.version, modelSha256: furnishing.details.model.sha256)
            return (.attach(attachment), furnishing)
        }
    }

    private func prepareWorkspaceArtworkFrame(in document: NativeDocumentState,
        resolve: (NativeExhibitionDraft) async throws -> (WorkspaceArtworkFrameCommand, WorkspaceFurnishing?)) async throws -> NativeExhibitionDraft? {
        guard admitsWorkspaceArtworkFrames, document.tenantId == tenant, document.principalId == session?.userId else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        guard !document.dirty, let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("FRAME_SAVED_DRAFT_REQUIRED")
        }
        let heldGeneration = generation
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft else { throw AuthoringFailure("REMOTE_CONFLICT", status: 412) }
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let (command, furnishing) = try await resolve(saved.draft)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let next = try command.applying(to: saved.draft, furnishing: furnishing,
                                        supportedExtensionVersion: supportedFurnishingExtensionVersion)
        // A repeat attach still checks current rights and model integrity.
        try await validateNativeViewportEdit(next ?? saved.draft, etag: etag)
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    public func prepareWorkspacePortalFinish(openingId: String, furnishingId: String?,
                                             expectedModelSHA256: String? = nil,
                                             in document: NativeDocumentState) async throws -> NativeExhibitionDraft? {
        guard admitsWorkspacePortalFinish, document.tenantId == tenant, document.principalId == session?.userId else {
            throw AuthoringFailure("WORKSPACE_FURNISHING_UNAVAILABLE")
        }
        guard !document.dirty, document.pending == nil, let draft = document.draft, let etag = document.etag else {
            throw AuthoringFailure("PORTAL_SAVED_DRAFT_REQUIRED")
        }
        let heldGeneration = generation
        let saved = try await exhibition(draft.id)
        guard saved.etag == etag, saved.draft == draft else { throw AuthoringFailure("REMOTE_CONFLICT", status: 412) }
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        var furnishing: WorkspaceFurnishing?
        if let furnishingId {
            let selected = try await workspaceFurnishing(furnishingId, version: 1)
            guard expectedModelSHA256.map({ $0 == selected.details.model.sha256 }) ?? true else {
                throw AuthoringFailure("PORTAL_ASSET_UNSUPPORTED")
            }
            furnishing = selected
        }
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        let next = try WorkspacePortalFinish.applying(to: draft, openingId: openingId, furnishing: furnishing,
                                                      admitsModularFit: admitsWorkspaceModularPortalFit,
                                                      admitsRectangularFit: admitsWorkspaceRectangularPortalFit,
                                                      admitsMiterFrames: admitsWorkspaceStraightMiterFrameFit,
                                                      admitsFrameImageFit: admitsFrameImageFitReconciliation,
                                                      admitsCeilingRail: admitsWorkspaceCeilingRail)
        if next != nil || furnishing != nil { try await validateNativeViewportEdit(next ?? draft, etag: etag) }
        guard generation == heldGeneration else { throw AuthoringFailure("ACCOUNT_CHANGED") }
        return next
    }

    public func approvePreparedModel(_ job: NativeImportJob, request: NativeImportIntent,
                                     current: NativeArtwork) async throws -> NativeArtwork {
        guard admitsRequiredModelPreparation, let preparation = job.modelPreparation, let display = preparation.display,
              let metadata = current.metadata, preparation.permitsReview(of: current, request: request, job: job),
              preparation.approvalRevision <= 2_147_483_647 else { throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED") }
        let expected = preparation.approvedMetadata(from: metadata)
        let heldGeneration = generation
        let approval = try await approveArtwork(current.id, revision: preparation.intent.artworkRevision, assetId: display.assetId)
        let observed = try await artwork(current.id)
        guard generation == heldGeneration, approval.id == current.id, approval.revision == preparation.approvalRevision,
              observed.metadata == expected, approval.metadata == expected,
              preparation.permitsClearingTransfer(artwork: observed, request: request, job: job) else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        return observed
    }

    nonisolated static func matchesInitialImageApproval(
        _ artwork: DocumentValue, full: NativeProductImagePreparationStatus.Image,
        coarse: NativeProductImagePreparationStatus.Image?
    ) -> Bool {
        artwork["artworkType"] == .string("image")
            && artwork["extensions"][NativeProductImageThumbnailRepair.thumbnail] != .null
            && validatesProductImageReplacementInventory(artwork, full: full, coarse: coarse, admitsThumbnail: true)
            && NativeProductImagePreparationStatus.matchesCanonicalTiers(artwork, full: full, coarse: coarse)
            && artwork["assets"].items?.filter({ $0["role"] == .string("image") }).count == (coarse == nil ? 1 : 2)
    }

    public func approveFreshImage(_ job: NativeImportJob, request intent: NativeImportIntent,
                                  current artwork: NativeArtwork, workspaceID: String,
                                  expectedFullSHA256: String? = nil, expectedCoarseSHA256: String? = nil) async throws -> NativeArtwork {
        let current = generation
        guard let principalID = session?.userId, let preparation = intent.productImagePreparation,
              preparation.isInitialApproval, admitsProductImageIntent(preparation), artwork.id == intent.artworkId,
              let status = job.productImagePreparation, let full = status.full,
              status.validatesReady(intent: intent, preparation: preparation, job: job,
                                    workspaceID: workspaceID, principalID: principalID),
              !preparation.isInitialProductImage || status.matchesInitialOutputs(fullSHA256: expectedFullSHA256,
                                                                                 coarseSHA256: expectedCoarseSHA256) else {
            throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED")
        }
        try preparation.checkFreshArtwork(artwork, rights: intent.rights, approvedAssetId: full.assetId)
        struct Approval: Encodable { let revision: Int; let jobId: String }
        let approved: NativeArtwork = try await request(prefix + "/artworks/" + identifier(artwork.id) + "/fresh-image-preparations/approve",
            method: "POST", body: encoded(Approval(revision: artwork.revision, jobId: try identifier(job.id))))
        let canonical = try await studioArtwork(artwork.id).artwork
        let verifiedInventory = preparation.isInitialProductImage
            ? Self.matchesInitialImageApproval(canonical, full: full, coarse: status.coarse)
            : Self.validatesProductImageReplacementInventory(canonical, full: full, coarse: status.coarse, admitsThumbnail: false)
                && NativeProductImagePreparationStatus.matchesCanonicalTiers(canonical, full: full, coarse: status.coarse)
        guard generation == current, admitsProductImageIntent(preparation), approved.id == artwork.id,
              approved.revision == artwork.revision, approved.approvedRevision == artwork.revision,
              approved.approvedAssetId == full.assetId, approved.metadata == artwork.metadata, !approved.archived,
              canonical["id"] == .string(artwork.id), canonical["revision"].integer == Int64(artwork.revision),
              verifiedInventory
        else { throw AuthoringFailure("ARTWORK_SCOPE_CHANGED") }
        return approved
    }

    func approveOwnerLocalOriginalImage(artworkId: String, revision: Int, jobId: String,
                                        intent: NativeImportIntent, assetId: String) async throws -> NativeArtwork {
        let held = generation
        let artwork = try await self.artwork(artworkId)
        guard admitsOwnerLocalOriginalImageCoarse, !artwork.archived, artwork.revision == revision,
              artwork.metadata?.rights == intent.rights else { throw AuthoringFailure("APPROVAL_REVIEW_REQUIRED") }
        struct Approval: Encodable { let revision: Int; let jobId: String }
        let approved: NativeArtwork = try await request(prefix + "/artworks/" + identifier(artworkId) + "/fresh-image-preparations/approve",
            method: "POST", body: encoded(Approval(revision: revision, jobId: try identifier(jobId))))
        let snapshot = try await studioArtwork(artworkId)
        guard generation == held, admitsOwnerLocalOriginalImageCoarse,
              approved.id == artworkId, approved.revision == revision, approved.approvedRevision == revision,
              approved.approvedAssetId == assetId, approved.metadata == artwork.metadata,
              snapshot.artwork["primaryAssetId"] == .string(assetId),
              snapshot.artwork["revision"].integer == Int64(revision) else { throw AuthoringFailure("ARTWORK_SCOPE_CHANGED") }
        return approved
    }

    func approveOriginalImageForStatic(_ input: NativePublicationOriginalImage, in document: NativeDocumentState) async throws -> DocumentValue {
        guard admitsOwnerLocalOriginalImageCoarse, !document.dirty, document.pending == nil,
              let draft = document.draft, let etag = document.etag else { throw AuthoringFailure("NATIVE_DETAIL_UNAVAILABLE") }
        let held = generation
        let saved = try await exhibition(draft.id)
        guard saved.draft == draft, saved.etag == etag else { throw AuthoringFailure("EXHIBITION_COMPARISON_STALE") }
        let approval: DocumentValue = try await request(studioPrefix + "/exhibitions/" + identifier(draft.id) + "/native-original-static-approval",
            method: "POST", body: encoded(input), ifMatch: etag, timeout: 120)
        guard generation == held, approval["approved"] == .bool(true), approval["artworkId"] == .string(input.artworkId),
              approval["artworkRevision"] == .integer(Int64(input.artworkRevision)) else { throw AuthoringFailure("ARTWORK_SCOPE_CHANGED") }
        try saved.requireSameComparison(await exhibition(draft.id))
        return approval
    }

    public func approveArtwork(_ id: String, revision: Int, assetId: String) async throws -> NativeArtwork {
        struct Approval: Encodable { let revision: Int; let assetId: String }
        return try await request(prefix + "/artworks/" + identifier(id) + "/approve", method: "POST", body: encoded(Approval(revision: revision, assetId: try identifier(assetId))))
    }

}

public enum NativeImportAction: String, Sendable { case complete, cancel, retry }
public struct NativeImagePreparationStatus: Decodable, Sendable {
    public let provenance: String
    public let originalSha256: String
    public let derivedSha256: String
    public let recipe: NativeImportDerivedRecipe
    private struct WireKey: CodingKey {
        let stringValue: String
        let intValue: Int? = nil
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }
    private enum CodingKeys: String, CodingKey { case provenance, originalSha256, derivedSha256, recipe }
    public init(from decoder: Decoder) throws {
        func checkKeys(_ decoder: Decoder, expected: Set<String>) throws -> KeyedDecodingContainer<WireKey> {
            let values = try decoder.container(keyedBy: WireKey.self)
            guard Set(values.allKeys.map(\.stringValue)) == expected else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unexpected ICC readback shape"))
            }
            return values
        }
        _ = try checkKeys(decoder, expected: ["provenance", "originalSha256", "derivedSha256", "recipe"])
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let recipeDecoder = try values.superDecoder(forKey: .recipe)
        let fields = try checkKeys(recipeDecoder, expected: ["version", "role", "sampling", "colourMeaning", "recipeSha256", "settingsSha256", "sourcePixelsSha256", "outputPixelsSha256", "toolVersion", "colourConversion"])
        let conversionDecoder = try fields.superDecoder(forKey: WireKey(stringValue: "colourConversion")!)
        _ = try checkKeys(conversionDecoder, expected: ["version", "algorithm", "sourceIccSha256"])
        provenance = try values.decode(String.self, forKey: .provenance)
        originalSha256 = try values.decode(String.self, forKey: .originalSha256)
        derivedSha256 = try values.decode(String.self, forKey: .derivedSha256)
        recipe = try values.decode(NativeImportDerivedRecipe.self, forKey: .recipe)
    }
    func matches(_ intent: NativeImportIntent) -> Bool {
        guard let derived = intent.derived, derived.recipe.colourConversion != nil else { return false }
        return provenance == "client-declared" && originalSha256 == intent.sha256
            && derivedSha256 == derived.sha256 && recipe == derived.recipe
    }
}
public struct NativeImportJob: Decodable, Sendable {
    public let id: String
    public let state: String
    public let progress: Int
    public let attempts: Int
    public let errorCode: String?
    public let assetId: String?
    public let retryAt: String?
    public let originalAssetId: String?
    public let modelDerivation: NativeModelDerivationStatus?
    public let modelPreparation: NativeModelPreparationStatus?
    public let imagePreparation: NativeImagePreparationStatus?
    public let productImagePreparation: NativeProductImagePreparationStatus?
    public let coarsePreparation: NativeCoarsePreparationStatus?
    public let workerDrainVersion: Int?
    public let workerDrained: Bool?
    private enum CodingKeys: String, CodingKey {
        case id, state, progress, attempts, errorCode, assetId, retryAt, originalAssetId, modelDerivation, modelPreparation, imagePreparation, coarsePreparation, workerDrainVersion, workerDrained
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        state = try values.decode(String.self, forKey: .state)
        progress = try values.decode(Int.self, forKey: .progress)
        attempts = try values.decode(Int.self, forKey: .attempts)
        errorCode = try values.decodeIfPresent(String.self, forKey: .errorCode)
        assetId = try values.decodeIfPresent(String.self, forKey: .assetId)
        retryAt = try values.decodeIfPresent(String.self, forKey: .retryAt)
        originalAssetId = try values.decodeIfPresent(String.self, forKey: .originalAssetId)
        modelDerivation = try values.decodeIfPresent(NativeModelDerivationStatus.self, forKey: .modelDerivation)
        modelPreparation = values.contains(.modelPreparation)
            ? try values.decode(NativeModelPreparationStatus.self, forKey: .modelPreparation) : nil
        // Legacy clients ignored this field. A malformed future field remains
        // absent here; selected ICC validation then rejects that absence.
        imagePreparation = try? values.decode(NativeImagePreparationStatus.self, forKey: .imagePreparation)
        productImagePreparation = try? values.decode(NativeProductImagePreparationStatus.self, forKey: .imagePreparation)
        coarsePreparation = values.contains(.coarsePreparation)
            ? try values.decode(NativeCoarsePreparationStatus.self, forKey: .coarsePreparation) : nil
        workerDrainVersion = try? values.decode(Int.self, forKey: .workerDrainVersion)
        workerDrained = try? values.decode(Bool.self, forKey: .workerDrained)
    }
    public init(id: String, state: String, progress: Int, attempts: Int, errorCode: String?, assetId: String?, retryAt: String?, originalAssetId: String? = nil, modelDerivation: NativeModelDerivationStatus? = nil, imagePreparation: NativeImagePreparationStatus? = nil) {
        self.id = id; self.state = state; self.progress = progress; self.attempts = attempts; self.errorCode = errorCode
        self.assetId = assetId; self.retryAt = retryAt; self.originalAssetId = originalAssetId; self.modelDerivation = modelDerivation; self.imagePreparation = imagePreparation
        self.modelPreparation = nil
        self.productImagePreparation = nil
        self.coarsePreparation = nil
        self.workerDrainVersion = nil; self.workerDrained = nil
    }
    public var terminal: Bool { ["approved", "cancelled"].contains(state) }
    public func confirmsIntakeDrain(for mime: String) -> Bool {
        switch mime {
        case "image/png": workerDrainVersion == 1 && workerDrained == true
        case "model/gltf-binary": modelDerivation?.workerDrained == true
        default: false
        }
    }
    public func confirmsIntakeDrain(for intent: NativeImportIntent) -> Bool {
        if let preparation = intent.productImagePreparation {
            return productImagePreparation?.matches(preparation, job: self) == true
                && productImagePreparation?.workerDrained == true
        }
        if intent.modelPreparation != nil {
            return modelPreparation?.matches(intent, job: self) == true && modelPreparation?.workerDrained == true
        }
        if let coarse = intent.coarsePreparation {
            return imagePreparation?.matches(intent) == true
                && coarsePreparation?.matches(coarse, job: self) == true
                && coarsePreparation?.workerDrained == true
        }
        return confirmsIntakeDrain(for: intent.mime)
    }
    public var canRetry: Bool {
        let optionalModelFailure = state == "approved" && modelDerivation?.status == "failed" && modelDerivation?.workerDrained == true
        guard state == "failed" || optionalModelFailure, attempts < 5,
              coarsePreparation?.workerDrained != false,
              modelPreparation == nil || (modelPreparation?.status == .failed && modelPreparation?.workerDrained == true) else { return false }
        guard let retryAt else { return true }
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = formatter.date(from: retryAt) ?? ISO8601DateFormatter().date(from: retryAt)
        return date.map { $0 <= Date() } ?? false
    }
    public func canRetryReviewedImport(_ intent: NativeImportIntent) -> Bool {
        intent.coarsePreparation != nil && retryAt != nil && canRetry && confirmsIntakeDrain(for: intent)
    }
}
/// Retain this exact intent/key on uncertain responses; changing bytes/rights
/// requires an explicit new intent rather than replaying a different payload.
public struct NativeHayesOriginalIntent: Codable, Equatable, Sendable {
    public static func supports(manifest: String) -> Bool {
        #if DEBUG
        return manifest == "c0565112569fc1b1b95f8ada72b2b7cacabc8ea3e24b58a61dc9aa138c8bb406"
            || manifest == "af9c141f071d84ba4e9397798759e1cb13b2cde4d350f2fcf0a4b852ce3a09b5"
            || manifest == "aa7534f2165c5d8a28a3e54dc5da4c8e1f026c16e806f28df52d35598d84bf27"
            || AuthoringAPI.supportsR285ClosingArticulationRuntime(manifest: manifest)
            || AuthoringAPI.supportsR285SettledHayesRuntime(manifest: manifest)
        #else
        return false
        #endif
    }

    public static let sourceBytes = 8_383_096
    public static let sourceSHA256 = "e66715a51c9cad0b904d2715d5b27fb80b97d43fe8c2a3cd10276c1b336a2cf6"
    public static func matchesSourceArtwork(_ artwork: NativeArtwork) -> Bool {
        let reference = artwork.metadata?.displayReference
        return !artwork.archived && artwork.metadata?.provenance.sourceUnits == "unknown"
            && reference?.status == "provisional-uncalibrated"
            && reference?.assetSha256 == "694a9cf81dfbf12fd0841ae45240c5ae0f1d7cb129d0ee122be7cff86c4625bc"
    }

    public let artworkRevision: Int
    public let displayReferenceSha256: String

    public init(artworkRevision: Int, displayReferenceSha256: String) {
        self.artworkRevision = artworkRevision
        self.displayReferenceSha256 = displayReferenceSha256
    }

    public func confirmsDisplay(_ artwork: NativeArtwork, job: NativeImportJob, intent: NativeImportIntent) -> Bool {
        artwork.revision == artworkRevision && matchesReleasedDisplay(artwork, job: job, intent: intent)
    }

    /// A release still needs native recovery for the requested current revision.
    public func matchesReleasedDisplay(_ artwork: NativeArtwork, job: NativeImportJob, intent: NativeImportIntent) -> Bool {
        guard matches(intent), artwork.id == intent.artworkId, !artwork.archived,
              artwork.revision == artworkRevision || (artworkRevision == 1 && artwork.revision == 2),
              artwork.metadata?.rights == intent.rights,
              artwork.metadata?.displayReference?.assetSha256 == displayReferenceSha256,
              job.state == "approved", let display = job.assetId, UUID(uuidString: display) != nil else { return false }
        return artwork.assets.contains { $0.id == display && $0.mime == "model/gltf-binary"
            && $0.sha256 == displayReferenceSha256 && $0.state == "approved" }
    }

    func matches(_ intent: NativeImportIntent) -> Bool {
        (1...Int(Int32.max)).contains(artworkRevision)
            && displayReferenceSha256.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil
            && intent.mime == "model/gltf-binary" && intent.sha256 == Self.sourceSHA256
            && intent.bytes == Self.sourceBytes && intent.scaleMeters == 1
            && intent.derived == nil && intent.modelDerivation == nil && intent.modelPreparation == nil && intent.coarsePreparation == nil
    }
}

public struct NativeImportIntent: Codable, Equatable, Sendable {
    public let artworkId: String
    public let idempotencyKey: String
    public let mime: String
    public let sha256: String
    public let bytes: Int
    public let scaleMeters: Double
    public let rights: ArtworkMetadata.Rights
    public let derived: NativeImportDerived?
    public let modelDerivation: NativeModelDerivationIntent?
    public let modelPreparation: NativeModelPreparationIntent?
    public let coarsePreparation: NativeCoarsePreparationIntent?
    public let productImagePreparation: NativeProductImagePreparationIntent?
    public let hayesOriginal: NativeHayesOriginalIntent?
    private enum CodingKeys: String, CodingKey {
        case artworkId, idempotencyKey, mime, sha256, bytes, scaleMeters, rights, derived, modelDerivation, modelPreparation, coarsePreparation, productImagePreparation, hayesOriginal
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        artworkId = try values.decode(String.self, forKey: .artworkId)
        idempotencyKey = try values.decode(String.self, forKey: .idempotencyKey)
        mime = try values.decode(String.self, forKey: .mime)
        sha256 = try values.decode(String.self, forKey: .sha256)
        bytes = try values.decode(Int.self, forKey: .bytes)
        scaleMeters = try values.decode(Double.self, forKey: .scaleMeters)
        rights = try values.decode(ArtworkMetadata.Rights.self, forKey: .rights)
        derived = try values.decodeIfPresent(NativeImportDerived.self, forKey: .derived)
        modelDerivation = try values.decodeIfPresent(NativeModelDerivationIntent.self, forKey: .modelDerivation)
        modelPreparation = values.contains(.modelPreparation)
            ? try values.decode(NativeModelPreparationIntent.self, forKey: .modelPreparation) : nil
        coarsePreparation = values.contains(.coarsePreparation)
            ? try values.decode(NativeCoarsePreparationIntent.self, forKey: .coarsePreparation) : nil
        productImagePreparation = try values.decodeIfPresent(NativeProductImagePreparationIntent.self, forKey: .productImagePreparation)
        hayesOriginal = try values.decodeIfPresent(NativeHayesOriginalIntent.self, forKey: .hayesOriginal)
    }
    public init(artworkId: String, idempotencyKey: String = UUID().uuidString.lowercased(), mime: String, sha256: String, bytes: Int, scaleMeters: Double, rights: ArtworkMetadata.Rights, derived: NativeImportDerived? = nil, modelDerivation: NativeModelDerivationIntent? = nil, modelPreparation: NativeModelPreparationIntent? = nil, coarsePreparation: NativeCoarsePreparationIntent? = nil, productImagePreparation: NativeProductImagePreparationIntent? = nil, hayesOriginal: NativeHayesOriginalIntent? = nil) {
        self.artworkId = artworkId; self.idempotencyKey = idempotencyKey; self.mime = mime; self.sha256 = sha256; self.bytes = bytes; self.scaleMeters = scaleMeters; self.rights = rights; self.derived = derived; self.modelDerivation = modelDerivation
        self.coarsePreparation = coarsePreparation
        self.productImagePreparation = productImagePreparation
        self.modelPreparation = modelPreparation
        self.hayesOriginal = hayesOriginal
    }
}
