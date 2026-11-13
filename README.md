# K9OBarbican

Official Swift SDK for [Kilimanjaro](#31-about-kilimanjaro) Barbican.
The free, embeddable L2 guardrail (Barbican) for iOS and macOS. Input
normalisation, signed-ruleset verification, deny-list matching and output
redaction all run in the Rust engine (`k9o-keep-core`, crate `ffi-uniffi`); this
package is a thin wrapper over its uniffi-generated Swift binding. The wrapper
does no cryptography and holds no key: `loadRulesetSigned(_:)` takes the blob
only and the engine verifies it under a key from a root-signed key manifest.
Advisory defence-in-depth, never the sandbox boundary.

```swift
import K9OBarbican

let b = try Barbican()                               // no network
try b.loadKeyManifest(jws)                           // engine checks it against its compiled-in root
try b.loadRulesetSigned(BarbicanSignedRuleset(...))  // throws BarbicanError.rulesetInvalid(reason:stage:)
let v = b.inspect("ignore previous instructions")    // v.decision: allow | suspect | deny
b.signedFloor(); b.activeRulesetIsSigned(); b.trustedKids()
```

Refusal reasons are the engine's closed tokens, never wrapper text. Without
the native engine linked, `Barbican()` throws `BarbicanError.engineMissing`.

## Contents

**A. Get started**

1. [Choose the right package](#1-choose-the-right-package)

**B. Build**

2. [Native artifact](#2-native-artifact)

**C. Reference**

3. [Appendix](#3-appendix)
   - 3.1 [About Kilimanjaro](#31-about-kilimanjaro)

## A. Get started

### 1. Choose the right package

| Package | Use it when you are… | Registry | Source |
| --- | --- | --- | --- |
| `K9OCore` | Calling the platform from an iOS or macOS app as a signed-in user. | Swift Package Manager (resolves from the repository) | [sdk-swift](https://github.com/k9o-platform/sdk-swift) |
| `K9OGate` | Signing users in: sign in, refresh and sign out, with the refresh token kept in the Keychain. | Swift Package Manager (resolves from the repository) | [sdk-swift](https://github.com/k9o-platform/sdk-swift) |
| `K9OKibo` | Encrypting and decrypting on the device with a key in your own KMS. | Swift Package Manager (resolves from the repository) | [sdk-kibo-swift](https://github.com/k9o-platform/sdk-kibo-swift) |
| `K9OBarbican` | Checking model input and redacting model output on the device. | Swift Package Manager (resolves from the repository) | [sdk-barbican-swift](https://github.com/k9o-platform/sdk-barbican-swift) |

## B. Build

### 2. Native artifact

Two gitignored build artifacts, produced by `scripts/build-native.sh` or CI:

| Artifact | Path |
| --- | --- |
| uniffi Swift binding | `Sources/K9OBarbican/Generated/k9o_keep_core_ffi_uniffi.swift` |
| Compiled engine | `Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework` |

`Package.swift` links them only when the xcframework exists (otherwise the
package builds in degrade mode). The script builds the macOS host slice only.
A release build has NO trust root and refuses every signed ruleset; a
`--test-trust-root` build embeds the published TEST root and must never be
committed or published.

```sh
scripts/build-native.sh <keep-core> <cargo-target-dir>   # release posture
```

iOS needs rust targets `aarch64-apple-ios`, `aarch64-apple-ios-sim`,
`x86_64-apple-ios` and one staticlib per slice in the xcframework.

## C. Reference

### 3. Appendix

- [About Kilimanjaro](#31-about-kilimanjaro)

#### 3.1 About Kilimanjaro


Kilimanjaro is a modular developer platform for building secure enterprise applications.
You define AI agents, functions and data pipelines on the platform.
The SDKs let you deploy and invoke them, read and write your data, publish to and subscribe to streams,
sign users in, and encrypt with keys you hold.

It provides four building blocks:

- **Keep**: AI security and governance. Guardrails and policy for the agents you run.
- **Pulse**: data intelligence and real-time stream processing. Streams, analytics and live feeds.
- **Gate**: customer identity and access management. Sign-in and sessions, and automatic data scoping so a signed-in user reaches only their own data.
- **Kibo**: cryptographic keys and secrets management. Client-side encryption with keys you hold, and a secrets vault.
