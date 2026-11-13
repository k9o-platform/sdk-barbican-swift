import Foundation

/// Errors thrown by K9OBarbican.
///
/// `.rulesetInvalid` carries the engine's closed refusal token verbatim
/// (`unknown_kid`, `signature_invalid`, `version_stale`, `trust_root_unavailable`,
/// `malformed`, ...). The wrapper never invents a reason.
public enum BarbicanError: Error, Sendable, Equatable {
    /// Which load a refusal came from.
    public enum Stage: String, Sendable {
        case ruleset
        case keyManifest = "key_manifest"
    }

    /// The engine refused a ruleset, ruleset manifest or key manifest.
    case rulesetInvalid(reason: String, stage: Stage)
    /// The native engine is not linked into this build (the xcframework was absent when the package was built).
    case engineMissing(String)
    /// Any other engine failure.
    case engine(message: String)

    /// Wire code, matching the other SDKs.
    public var code: String {
        switch self {
        case .rulesetInvalid: return "K9O_BARBICAN_RULESET_INVALID"
        case .engineMissing: return "K9O_BARBICAN_ENGINE_MISSING"
        case .engine: return "K9O_BARBICAN_WASM_ERROR"
        }
    }

    /// The engine's closed refusal token, when this is a refusal.
    public var reason: String? {
        if case let .rulesetInvalid(reason, _) = self { return reason }
        return nil
    }

    static let engineMissingMessage =
        "the Barbican engine (k9o-keep-core native library) is not linked into this build: "
        + "build the package with Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework present (scripts/build-native.sh)"
}

extension BarbicanError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .rulesetInvalid(reason, stage):
            return "\(code): \(reason) (stage: \(stage.rawValue))"
        case let .engineMissing(message):
            return "\(code): \(message)"
        case let .engine(message):
            return "\(code): \(message)"
        }
    }
}
