# Composition roadmap — 2026-12-03 UTC

Normative continuation checklist for Nix-Alpine composition work. Read this file before editing execution, composition, cache, runtime, or qualification paths. Update it in the same change series with exact commits, Huram run links and observed acceptance. A committed correction is not a passed gate. Do not repeat a passed gate without an affected input change or a new objective.

## Ownership and constraints

- Huram Abi Master owns all CI/CD dispatch, Blacksmith ARM (2 vCPU), evidence and cache transport. No Agni-hosted CI. Use exact triggering SHA, not moving request branch.
- nix.xd owns bootstrap, provider selection, immutable staging, store domains, grants, SSH and generic runtime transport. macOS is disposable bootstrap only.
- Nix-Alpine owns one generic Makefile execution interface, reusable Nix composition helpers and artifact materialization. Reconcile existing nix.xd runtime primitives; do not build a second runtime engine.
- Agni owns service topology, deployment lifecycle, Butane/Ignition/systemd/Quadlet and application acceptance. No generic executor or second application Makefile.
- Smoke owns reusable executable workflows, GHXD device auth and Logmash. No duplicated credential or Go build logic in Agni.
- Component flakes own actual packages, image derivations and checks. Nix-Alpine must execute unrelated flakes without domain knowledge.
- No CoreOS boot/activation during this phase; only rendering/ordering validation later. No broad socket/privileged workaround, secrets in store/cache/logs, or concurrent writers to one store.
- Use exact SHA and immutable lock graph, not CalVer as identity. Preserve evidence under declared artifact root and local logs under ~/.local/nix.xd/logs.

## Baseline review and evidence

Attempt 12: https://github.com/xd-dash/huram-abi-master/actions/runs/47028116920 — manifest passed, build failed on shell expansion of Nix provider variable in Quadlet path. Agni fixed six interpolations in 532820ddbc14c4f79e6a0be4bdc9b7686ad76db4. Huram eff9957933d57be20d000e4dbdaa390f2d87688c enabled hidden artifact upload and missing-file failure.

Attempt 13: https://github.com/xd-dash/huram-abi-master/actions/runs/47028464577 — ARM allocation, Agni/Nix-Alpine source verification, builder restore, manifest, derivation build, rendered Quadlet assertions and static executable passed. Export failed: profile-oci is a dangling store symlink outside disposable builder. Artifact 15682526708 exists (494 bytes); not an OCI image. Runtime and CoreOS not executed.
Pins: Nix-Alpine 20be96ff9386a768b3979cc3dbaf0a1297944d6d; Agni 532820ddbc14c4f79e6a0be4bdc9b7686ad76db4; Smoke 8fae061a64bf6ff6c2968e93a0db32db0e4de6dd (declared but not consumed); Huram 39ad99434d2a6f10e4aa6fc51588c369a5ce1bef.

## Design findings and decisions

1. Make selects flake operations, not imperative component registration. Remove no-op compose-add and misleading compose-profile; consolidate FLAKE/TARGET naming with nix.xd and migrate callers. Ordinary show/check/build/run/develop must work without composition library.
2. Reuse one builder session/store across phases; reuse existing action.yaml and volume-cache/action.yml after review. Builder image, Nix binary cache, Podman image store are distinct. Materialize bytes, not store links; verify exports after container removal.
3. mkComponent/mkProfile/mkManifest retain minimal API; component artifacts are actual derivations, not strings. Reject duplicate components/services, missing/cyclic dependencies, invalid paths, conflicting bindings; explicit extension of parent profile rather than repeated lists. Keep policy with consumer.
4. Separate evaluation, build bundle, static checks, runtime checks and export. Building shell executable does not run it. No manifest fallback for missing OCI; omit unsupported capability. Remove generic CoreOS switch when migrating caller.
5. Expose and reuse lib/oci.nix, distinguish Docker archive and OCI archive formats; validate format, architecture, archive hash, immutable image ID/digest and declared reference. CalVer reserved tags are not qualification.
6. Agni manifest and Quadlet topology differ (Logma dependency on Redis vs nginx; transport settings inconsistent). Render both from one domain graph. Existing profile-runtime.sh duplicates generic adapter and contains literal backslash-t bug, swallowed process-substitution errors, unverified load output, no readiness, nonunique names, optional env ambiguity and observer without effect check. Reconcile with existing nix.xd runtime before replacing.
7. Smoke declared pin unused; root flake source-build is not named Logmash/GHXD package interface. Consume actual owner outputs or remove unused pin. Auth separate from ordinary builds.
8. Builder Alpine latest, network installer/channel and absent Agni composition lock undermine reproducibility; pin base digest, installer checksum, Nixpkgs lock and source graph. Root builder HOME mismatch and chown workaround need ownership boundary correction; sandbox disabled is not isolation proof.
9. nix.xd main and v20261201 (752c545da44883e617db7afad988fc9c4756ee1f) differ; old Nix-Alpine pin 80a2821b and flake=false. Inventory existing store, runtime, workload, OCI, grants and transport before adding primitives. Move domain topology out of nix.xd. Reconcile stale AGENTS/docs and branches, no circular dependency.

## Ordered implementation checklist

- [x] Preserve partial attempt 13 acceptance and failure evidence.
- [ ] P0 Generic flake execution and output materialization; remove misleading targets after caller migration.
- [ ] P0 Immutable request checkout, dependency locks, builder identity, consumed pins.
- [ ] P0 Actual derivation-backed components; typed capabilities; no placeholder OCI success.
- [ ] P0 Reconcile nix.xd existing runtime and store primitives with Nix-Alpine.
- [ ] P1 One builder session and existing named-volume/signed cache integration.
- [x] P1 Validated service graph and functional profile extension (attempt 18 fixture scope).
- [ ] P1 Application-independent two-component fixture acceptance (below).
- [ ] P1 Actual Smoke outputs and Agni unified topology.
- [ ] P2 Qualify logma.
- [ ] P2 Qualify logma-skymill.
- [ ] P2 Qualify fatline.
- [ ] P2 Qualify farcaster-candidate.
- [ ] P2 Replace monolithic Huram workflow; archive/delete obsolete callers and branches with negative regression tests.
- [ ] P2 Validate deployment rendering without CoreOS boot.
- [ ] P2 Reconcile mainline and normative docs across repos.

## Generic acceptance gates (all pending unless observed)

- [x] Q01 Unrelated fixture flake executes through Makefile (attempt 18).
- [x] Q02 Two real component derivations compose (attempt 18, text payloads).
- [x] Q03 Child inherits parent components (attempt 18).
- [x] Q04 Duplicate services, missing dependencies and cycles rejected (attempt 18).
- [ ] Q05 Wrong SHA/inconsistent lock rejected.
- [x] Q06 Realized outputs reused in store (attempt 19, independent cached session, no local builds or substitution).
- [x] Q07 Export bytes readable after builder removal (metadata attempt 14, directory payloads attempt 18; OCI separate Q08).
- [ ] Q08 Real archive imports into Podman and verifies image identity.
- [ ] Q09 Dependency and readiness ordering observed.
- [ ] Q10 Failure propagates nonzero.
- [ ] Q11 Scoped cleanup leaves unrelated resources intact.
- [ ] Q12 Local and Huram paths use same execution contract (Linux ARM; no Mac required).
- [ ] Q13 No application-specific logic in generic kernel.

## Continuation procedure

Read current roadmap and exact candidate sources, identify first unresolved gate, change owning repository, verify negative cases, submit immutable Huram request, inspect actual job logs/artifacts, update this file. Do not mark a gate passed from a string marker alone. Keep prior failures and evidence links. No production promotion from static acceptance.

## Work log

- 2026-12-03: Architecture review recorded; no complete profile qualified. Next: repair generic materialization and immutable request checkout, then qualify export transport independently of real OCI capability.

- 2026-12-03: Generic show/check/build/run/develop and shared materialize implemented in e976d392bcffd0c418a28b1d2b106fc46228150c; existing COMPOSITION_FLAKE retained temporarily for caller migration. Huram immutable request checkout and regular-file export check committed in 07c2711bac381d0aa703e9bf8725abfae0b8cef8. Attempt 14 request 61830b247a745b43399149bf60940824dc924209 submitted; qualification not yet observed. This tests metadata transport, not OCI bytes. Q01/Q05/Q07 remain unchecked pending evidence. Next after export pass: immutable locks and consumed pins, then real derivation-backed composition and cache integration.

- 2026-12-03: Attempt 14 PASSED (https://github.com/xd-dash/huram-abi-master/actions/runs/47030454057, job 143993726270, artifact 15683832606, 849 bytes). Host regular-file and JSON checks passed after builder removal. Q07 metadata transport accepted; not OCI/runtime acceptance. Logs show repeated unlocked nixpkgs resolution at c555305170f8bdcc9d420912c04cdf3d6d61d08c, narHash sha256-P2MPChVGraSc3Lt8RCUpTwu07reSinLxqmVV/rzq2io=. Next: lock inputs and remove unused Smoke pin from static-only qualification.

- 2026-12-03: Pinned observed nixpkgs revision c555305170f8bdcc9d420912c04cdf3d6d61d08c in Agni b76f438269dc4d58a0627e7acff51c2cf26ab4c7; added generic lock-metadata target in Nix-Alpine d9f940a9c825ccc678f001b35948dc401849a5bf; Agni a30e6a15249b2047fdf8f089afaedae8533d6d23 pins that kernel. Huram 3f3d797943e90de92b7d85604857adaa520a8093 temporarily narrows modular qualification to lock resolution, removes unused Smoke pin, validates resolved revisions and observed nixpkgs NAR hash, exports flake.lock candidate. Attempt 15 request 01b7426bca4143f173671f40725752620b34bbaa, run https://github.com/xd-dash/huram-abi-master/actions/runs/47032781011 queued at last observation. Next: inspect actual lock artifact, commit lock to Agni, restore full static pipeline with strict lock enforcement and no mutable path override; then reuse existing builder/cache action and qualify unrelated fixture. Q05 remains pending; builder image identity also unresolved.

- 2026-12-03: Attempt 15 failed after successful Nix dependency resolution (https://github.com/xd-dash/huram-abi-master/actions/runs/47032781011, job 144001466808). Root-owned mktemp metadata mode prevented host jq and upload; no artifact published. Observed Nix-Alpine NAR hash sha256-83Hnb2J1YFbAMeH44QtxFqvZQ/7lU7QCPDWmghpzpwc=, nixpkgs hash unchanged. Agni committed reconstructed lock from observed hashes in 5321e6a4fd62ee39e41bb960585afd783afdfe33 (not a recovered generated artifact). Huram 3e280cc167e0edf6f6b4054cd22017345d3f3cd2 restores static/export, uses existing checked-out action.yaml and volume-cache/action.yml, one Make invocation, --no-update-lock-file, no path override, run-scoped volumes and cleanup. Attempt 16 request acac88e3d93376e6ea1f4bc7fbb2eb65c680d463; https://github.com/xd-dash/huram-abi-master/actions/runs/47033333372 running at observation. Q05/Q06 pending; lock-metadata permissions still require generic correction, cache integrity/signing and pinned builder remain outstanding. No OCI or runtime acceptance.

- 2026-12-03: Attempt 16 host committed-lock verification passed, builder action in progress at initial observation. Generic metadata publication permissions corrected in 19e478bf6b13ed8c9463b3fd7a83522df3846508 (0644 for nonsecret flake metadata). Existing volume-cache hardened in 786cec564c0afe83cc57c948821b685d739294a8: v4 namespace, builder image ID, SHA256SUMS and gzip checks, explicit root HOME/USER, success-only snapshot and artifact publication. Changes not yet qualified; attempt 16 uses older immutable revision. Cache authenticity, signing isolation, exact-hit corrupt-cache replacement behavior, rootless ownership and reproducible builder still outstanding. Next: inspect attempt 16 result, qualify new generic cache/metadata implementation on separate unrelated fixture; do not repin Agni unnecessarily for Make/action-only changes without explicitly distinguishing executor and library identities.

- 2026-12-03: Attempt 16 FAILED (https://github.com/xd-dash/huram-abi-master/actions/runs/47033333372, job 144003300862): committed lock host check and canonical image action passed; cached command exited 127, make not found under bash -lc. No Nix composition executed. Old v3 action saved 327318045-byte cache despite failure. Both run volumes removed; lock-only evidence artifact 15685705224 (485 bytes). Nix-Alpine d4cefab4f322527a6d53811918b00278880f1160 changes bounded command to non-login bash --noprofile --norc -c to preserve Dockerfile PATH; hypothesis requires ARM confirmation. Includes previous metadata permissions and v4 cache hardening. Huram 1628d16dc482d67b5bfac31690524e21170c637f separates executor pin from composition_library_sha (Agni lock unchanged), preflights make/nix, exports metadata, verifies actual lock graph and records request artifact. Attempt 17 request bcc27ea28dcd9b2fd2fb2f3c6ad1ca22b47c88ac; runs observed: [{"id":47035606621,"name":"Modular profile qualification","status":"in_progress","conclusion":null,"run_number":17,"jobs_url":"https://api.github.com/repos/xd-dash/huram-abi-master/actions/runs/47035606621/jobs","logs_url":"https://api.github.com/repos/xd-dash/huram-abi-master/actions/runs/47035606621/logs","workflow_id":439094495}]. Q05/Q06 remain pending; next inspect execution and cache evidence, then pin builder inputs and implement unrelated fixture. No CoreOS/OCI runtime acceptance.

- 2026-12-03: Attempt 17 FAILED (https://github.com/xd-dash/huram-abi-master/actions/runs/47035606621, job 144010912322). Non-login shell successfully located make and nix; make lock-metadata exited 1. Failure-only evidence uploaded; both scoped volumes removed; v4 cache publication correctly skipped. Source inspection found literal $tmp rather than $$tmp in Make recipe. Fixed escaping and diagnostics in eb7a1a960eab48970507d1b793ab4fd58afddcc6. Generic kernel candidate 311034d86c53527605df12bce8248cd41aac7bfb adds derivation artifact references, duplicate and dependency cycle/missing checks, deterministic order, extendProfile and manifest references. 412f0a4e60fc4fa7a262c1edf64fa684f5e335be separates build closure and optional capabilities. fb2bd62e574b7b223ab53ec87f08e742048ce236 and 71604920373a390db7b0b54e7a8e4b918abc13a6 expose explicit archive-format helper with structural checks and checksum (not full image validation). Fixture a6c9f0a9141b483fc7995b2c6088089e4411662f and lock 9f6b7033912af78b9e07fb7db40c3874bad59fd2 cover two derivations, inheritance, graph negatives, missing capabilities and directory export. Huram df1ce7dc761a7bd1c7edfb9f2840928eb53d8876 temporarily selects unrelated fixture in existing modular workflow, no Agni/Smoke checkout. Attempt 18 request 0870c0414ead13b517c2c8102df6ef2f54308b19; observed runs [{"id":47036346368,"name":"Modular profile qualification","status":"in_progress","conclusion":null,"run_number":18,"jobs_url":"https://api.github.com/repos/xd-dash/huram-abi-master/actions/runs/47036346368/jobs","logs_url":"https://api.github.com/repos/xd-dash/huram-abi-master/actions/runs/47036346368/logs","workflow_id":439094495}]. All new kernel changes remain unqualified; Q01-Q06 pending, Q07 directory pending. Builder reproducibility and runtime reconciliation remain outstanding. Next inspect fixture, fix failures, qualify positive cache restore and actual OCI archives, audit callers before migrating Agni and restoring incremental profile dispatch.

- 2026-12-03: Attempt 18 reached cached builder execution; source verification and canonical image action passed, final results pending at observation. Reviewed nix.xd 752c545da44883e617db7afad988fc9c4756ee1f: lib/nix_alpine_runtime/launch.py owns validated flake app argv and selected store; lib/workloads.py already provides immutable source resolution, GC roots, generation hashes, flock and bounded readiness/identity probes; lib/composition_artifact.py provides owner-to-host atomic export and SHA256 validation; lib/compositions.py validates placement/store ownership/readers; lib/runtime_grants.py validates scoped mounts and grants. lib/compose_runtime.py is explicitly shared-store-matrix-specific and is not a generic service runtime. Preserve these mechanisms and reconcile interfaces, do not clone controller or add a parallel runtime. Service graph is Nix-Alpine-owned; placement, transport, grants, generation and store authority remain nix.xd-owned; Agni owns domain topology and deployment rendering. Artifact handoff should share source revision, system, output name, hash and format semantics; existing executable export must not be treated as OCI import qualification. Q12 and runtime reconciliation remain pending until integration tests. No new runtime adapter introduced.

- 2026-12-03: Attempt 18 PASSED (https://github.com/xd-dash/huram-abi-master/actions/runs/47036346368, job 144013389737, artifact 15685588773, 2176 bytes). Logs show positive/negative check derivations realized, profile closure built, static executable passed, host lock equality and producer/consumer bytes checked after builder removal, scoped volumes removed. Q01-Q04 accepted within fixture scope; Q07 files/directories accepted; Q05 positive locked execution accepted but deliberate mismatch rejection still pending. Initial v4 cache saved under volumes-v4-Linux-ARM64-fixture-v1-b381865c5877d0d5c878a3655246c9fcf4c603373a24dd03a73a5673db9136b1. Huram eb7fcb962e88603558a4347b8585c606d3073d19 requires exact cache hit and usable snapshot plus offline, no substitution, max-jobs=0 for build/check/static/export. Attempt 19 request d280b04e8350cee04cce3106efbfb692175617ae preserves exact fixture revision; observed runs [{"id":47036815702,"name":"Modular profile qualification","status":"in_progress","conclusion":null,"run_number":19,"jobs_url":"https://api.github.com/repos/xd-dash/huram-abi-master/actions/runs/47036815702/jobs","logs_url":"https://api.github.com/repos/xd-dash/huram-abi-master/actions/runs/47036815702/logs","workflow_id":439094495}]. Q06 pending independent warm-cache result. Builder pinning, actual OCI archive and runtime reconciliation remain outstanding.

- 2026-12-03: Attempt 19 PASSED (https://github.com/xd-dash/huram-abi-master/actions/runs/47036815702, job 144014981196, artifact 15686217798, 2305 bytes). Exact v4 cache hit; both archive checksums verified; offline build/check/static/materialize with max-jobs=0 and substitution disabled passed; host verified payloads and scoped cleanup. Q06 accepted for exact fixture. Image fixture added in 0c6e95328bc4a1dd419b1b2fbff711b841b51f1c; Docker-format archive from dockerTools, not yet qualified. Next: image export and identity handoff, builder input capture and pinning.
