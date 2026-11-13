import Foundation
#if K9O_NATIVE
import k9o_keep_core_ffi_uniffiFFI
#endif

// Barbican — free, embeddable L2 guardrail. Thin wrapper over the bound engine
// (`k9o-keep-core`, via uniffi). ZERO guardrail logic and ZERO cryptography
// live here: normalisation, signed-ruleset verification, deny matching,
// verdicts and redaction are the engine's. The wrapper holds no key and takes
// no trust argument of any kind; a signed load is `loadRulesetSigned(blob)`
// and the engine decides.
//
// CLAIM BOUNDARY: advisory defence-in-depth (edge filtration), never the
// enforced sandbox boundary.

public struct BarbicanRule: Sendable, Equatable {
    public var id: String
    public var pattern: String
    /// One of `low`, `medium`, `high`, `critical`.
    public var severity: String
    public init(id: String, pattern: String, severity: String) {
        self.id = id; self.pattern = pattern; self.severity = severity
    }
}

/// A signed ruleset as fetched from Barbican. `signingKeyKid` and `signature`
/// are checked by the engine, never here.
public struct BarbicanSignedRuleset: Sendable, Equatable {
    public var rulesetVersion: UInt64
    public var rules: [BarbicanRule]
    public var signingKeyKid: String
    public var signature: Data
    public var createdAt: Int64
    public init(rulesetVersion: UInt64, rules: [BarbicanRule], signingKeyKid: String, signature: Data, createdAt: Int64 = 0) {
        self.rulesetVersion = rulesetVersion; self.rules = rules; self.signingKeyKid = signingKeyKid
        self.signature = signature; self.createdAt = createdAt
    }
}

/// Authenticated fields of a verified ruleset manifest.
public struct BarbicanManifestInfo: Sendable, Equatable {
    public var rulesetVersion: UInt64
    public var signingKeyKid: String
    public var artifactHash: String?
    public var artifactUrl: String?
    public var validUntil: UInt64?
}

public struct BarbicanMatch: Sendable, Equatable {
    public var ruleId: String
    public var spanStart: UInt32
    public var spanEnd: UInt32
    public var severity: String
    public var matchedForm: String
}

/// The engine's verdict. `decision` is `allow` / `suspect` / `deny`; `reason` is the engine's closed token.
public struct BarbicanVerdict: Sendable, Equatable {
    public var decision: String
    public var reason: String
    public var matched: [BarbicanMatch]
    public var schemaValid: Bool
    public var waypointClassHint: String?
    public var failMode: String?
    public var rulesetVersion: UInt64
    public var coreVersion: String
}

/// Leak counts only, never the leaked values.
public struct BarbicanLeakReport: Sendable, Equatable {
    public var emails: UInt32
    public var secrets: UInt32
    public var markers: UInt32
    public var total: UInt32
}

#if K9O_NATIVE
private func mapError(_ e: Error, stage: BarbicanError.Stage = .ruleset) -> BarbicanError {
    if let k = e as? KeepError, case let .RulesetInvalid(reason) = k {
        return .rulesetInvalid(reason: reason, stage: stage)
    }
    return .engine(message: String(describing: e))
}

private func rule(_ r: BarbicanRule) -> KeepRule { KeepRule(id: r.id, pattern: r.pattern, severity: r.severity) }

private func signedBlob(_ s: BarbicanSignedRuleset) -> KeepSignedRulesetBlob {
    KeepSignedRulesetBlob(rulesetVersion: s.rulesetVersion, rules: s.rules.map(rule),
                          signingKeyKid: s.signingKeyKid, signature: s.signature, createdAt: s.createdAt)
}
#endif

/// A streaming output redactor. Buffer-and-scan-before-flush: never emits a byte the engine has not cleared.
public final class BarbicanOutputFilter: @unchecked Sendable {
    #if K9O_NATIVE
    private let handle: KeepStreamFilter
    fileprivate init(_ handle: KeepStreamFilter) { self.handle = handle }
    /// Feed a chunk; returns the cleared (redacted) prefix safe to emit now.
    public func push(_ chunk: String) -> String { handle.push(chunk: chunk) }
    /// Flush the residual buffer (also scanned) at end of stream.
    public func finish() -> String { handle.finish() }
    public func report() -> BarbicanLeakReport {
        let r = handle.report()
        return BarbicanLeakReport(emails: r.emails, secrets: r.secrets, markers: r.markers, total: r.total)
    }
    #else
    private init() {}
    public func push(_ chunk: String) -> String { "" }
    public func finish() -> String { "" }
    public func report() -> BarbicanLeakReport { BarbicanLeakReport(emails: 0, secrets: 0, markers: 0, total: 0) }
    #endif
}

public final class Barbican: @unchecked Sendable {
    /// Whether the native engine is linked into this build.
    public static var isEngineAvailable: Bool {
        #if K9O_NATIVE
        return true
        #else
        return false
        #endif
    }

    #if K9O_NATIVE
    private let core: KeepCore
    #endif

    /// Construct a Barbican. No network. Throws `BarbicanError.engineMissing` when the native engine is absent.
    /// `decodeDepth` 0 uses the engine default (3): a bounded base64/leetspeak de-obfuscation depth.
    public init(failOpen: Bool = false, leet: Bool = true, decodeDepth: UInt8 = 0) throws {
        #if K9O_NATIVE
        core = KeepCore(config: KeepConfig(failOpen: failOpen, leet: leet, decodeDepth: decodeDepth))
        #else
        throw BarbicanError.engineMissing(BarbicanError.engineMissingMessage)
        #endif
    }

    /// `false` on every shipped build. `true` means this binding trusts the PUBLISHED TEST root and must never be
    /// used outside tests. Throws `engineMissing` when the engine is absent.
    public static func usesTestTrustRoot() throws -> Bool {
        #if K9O_NATIVE
        return K9OBarbican.usesTestTrustRoot()
        #else
        throw BarbicanError.engineMissing(BarbicanError.engineMissingMessage)
        #endif
    }

    /// Load a static ruleset bundled with your app (host-vouched, unsigned; the engine still enforces anti-rollback).
    @discardableResult
    public func loadRuleset(version: UInt64, rules: [BarbicanRule]) throws -> UInt64 {
        #if K9O_NATIVE
        do { return try core.loadRulesetUnsigned(blob: KeepRulesetBlob(rulesetVersion: version, rules: rules.map(rule))) }
        catch { throw mapError(error) }
        #else
        throw BarbicanError.engineMissing(BarbicanError.engineMissingMessage)
        #endif
    }

    /// Load a Barbican key manifest (compact JWS). The engine checks it against the root compiled into it and only
    /// then replaces the trusted ruleset-signing keys. A refusal throws `.rulesetInvalid(stage: .keyManifest)`.
    /// Returns the manifest `sequence`.
    @discardableResult
    public func loadKeyManifest(_ jws: String, nowSecs: UInt64? = nil) throws -> UInt64 {
        #if K9O_NATIVE
        do { return try core.loadKeyManifest(jws: jws, nowSecs: nowSecs ?? UInt64(Date().timeIntervalSince1970)) }
        catch { throw mapError(error, stage: .keyManifest) }
        #else
        throw BarbicanError.engineMissing(BarbicanError.engineMissingMessage)
        #endif
    }

    /// Verify a ruleset manifest (compact JWS) under a trusted key and return its authenticated fields.
    public func verifyManifest(_ jws: String) throws -> BarbicanManifestInfo {
        #if K9O_NATIVE
        do {
            let i = try core.verifyManifest(jws: jws)
            return BarbicanManifestInfo(rulesetVersion: i.rulesetVersion, signingKeyKid: i.signingKeyKid,
                                        artifactHash: i.artifactHash, artifactUrl: i.artifactUrl, validUntil: i.validUntil)
        } catch { throw mapError(error) }
        #else
        throw BarbicanError.engineMissing(BarbicanError.engineMissingMessage)
        #endif
    }

    /// Load a signed ruleset. The engine verifies the signature ITSELF under a key from the loaded key manifest:
    /// there is nothing for the caller to supply but the blob. Any failure throws `.rulesetInvalid(reason:)` and leaves the current
    /// ruleset running. Returns the accepted version.
    @discardableResult
    public func loadRulesetSigned(_ blob: BarbicanSignedRuleset) throws -> UInt64 {
        #if K9O_NATIVE
        do { return try core.loadRulesetSigned(blob: signedBlob(blob)) }
        catch { throw mapError(error) }
        #else
        throw BarbicanError.engineMissing(BarbicanError.engineMissingMessage)
        #endif
    }

    /// Lowercase hex SHA-256 of a ruleset's canonical signing bytes (what a manifest's `artifact_hash` names). Decides no trust.
    public func rulesetDigest(_ blob: BarbicanSignedRuleset) throws -> String {
        #if K9O_NATIVE
        do { return try core.rulesetDigest(blob: signedBlob(blob)) }
        catch { throw mapError(error) }
        #else
        throw BarbicanError.engineMissing(BarbicanError.engineMissingMessage)
        #endif
    }

    /// The `sequence` of the key manifest in force (0 before one is loaded).
    public func keyManifestSequence() -> UInt64 {
        #if K9O_NATIVE
        return core.keyManifestSequence()
        #else
        return 0
        #endif
    }

    /// The highest VERIFIED ruleset version loaded (0 = none): the anti-rollback floor for signed updates.
    public func signedFloor() -> UInt64 {
        #if K9O_NATIVE
        return core.signedFloor()
        #else
        return 0
        #endif
    }

    /// Whether the ruleset in force came from a verified load.
    public func activeRulesetIsSigned() -> Bool {
        #if K9O_NATIVE
        return core.activeRulesetIsSigned()
        #else
        return false
        #endif
    }

    /// The signing kids the loaded key manifest trusts, sorted.
    public func trustedKids() -> [String] {
        #if K9O_NATIVE
        return core.trustedKids()
        #else
        return []
        #endif
    }

    /// The trusted kids the key manifest flags `deprecated`, sorted.
    public func deprecatedKids() -> [String] {
        #if K9O_NATIVE
        return core.deprecatedKids()
        #else
        return []
        #endif
    }

    /// Inspect an input (normalise, deny, local verdict). `waypointClass` is a meter hint and NEVER gates the decision.
    public func inspect(_ text: String, waypointClass: String? = nil) -> BarbicanVerdict {
        #if K9O_NATIVE
        let v = core.inspectInput(text: text, declaredClass: waypointClass)
        return BarbicanVerdict(
            decision: v.decision, reason: v.reason,
            matched: v.matched.map { BarbicanMatch(ruleId: $0.ruleId, spanStart: $0.spanStart, spanEnd: $0.spanEnd,
                                                   severity: $0.severity, matchedForm: $0.matchedForm) },
            schemaValid: v.schemaValid, waypointClassHint: v.waypointClassHint, failMode: v.failMode,
            rulesetVersion: v.rulesetVersion, coreVersion: v.coreVersion)
        #else
        fatalError(BarbicanError.engineMissingMessage) // unreachable: init() throws without the engine
        #endif
    }

    /// Local L3 stand-in classification: `clear` / `suspicious` / `malicious`. Not an enforcement decision.
    public func classify(_ text: String) -> String {
        #if K9O_NATIVE
        return core.classifyLocal(text: text)
        #else
        fatalError(BarbicanError.engineMissingMessage)
        #endif
    }

    /// Open an output stream-filter bound to the active ruleset's exfil markers.
    public func createOutputFilter() -> BarbicanOutputFilter {
        #if K9O_NATIVE
        return BarbicanOutputFilter(core.outputFilter())
        #else
        fatalError(BarbicanError.engineMissingMessage)
        #endif
    }

    /// The bound engine's semver (also rides every verdict).
    public func coreVersion() -> String {
        #if K9O_NATIVE
        return core.coreVersion()
        #else
        return ""
        #endif
    }
}
