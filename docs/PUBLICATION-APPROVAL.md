# Public release approval contract

> [!IMPORTANT]
> Publishing the holding site from `gh-pages` adds GitHub's provider-managed
> `dynamic/pages/pages-build-deployment` workflow to the remote inventory. The
> exact-four-workflow v3 model below does not yet represent it. No app-release
> approval may rely on this contract until that inventory, its collection, and
> all dependent fixtures are deliberately updated and reverified.

Desk Setup Switcher publishes `v0.1.0` only from the manual
`Publish approved signed release` workflow. That workflow does not build, sign,
notarize, create a tag, prepare a draft, or deploy the site. It can perform one
mutation only: change the already verified, exact-ID draft prerelease to a
public prerelease with `make_latest` disabled. It then re-downloads and verifies
the same nine final assets. Before that mutation it restores and verifies two
distinct attempt-1 origins: protected predecessor `v0.0.9`/build 1 and final
candidate `v0.1.0`/build 2. It never creates or publishes a predecessor Release.

This is a local, unproven publication design. It is not authorization to create
or publish a Release. The workflow, approval record, and remote controls have
not run on GitHub, and no real approval record exists.

## Required remote boundary

Before any release tag is pushed to GitHub, all of these conditions must be
configured and verified read-only:

- the effective workflow blobs are exactly four reviewed files at their
  approved commits: the signed candidate/draft workflow, CI workflow,
  publication workflow, and disabled fail-only legacy tombstone;
- `master`, both exact annotated tags, and both `release-candidate` and
  `release-publication` environments have the reviewed protection, reviewer,
  self-review, and administrator-bypass behavior. `release-candidate` admits
  only `v0.0.9` and `v0.1.0`; `release-publication` admits only `v0.1.0`;
- the publication environment contains exactly the non-secret
  `DEVELOPER_ID_APPLICATION` and `APPLE_TEAM_ID` variables plus a
  `RELEASE_ADMIN_READ_TOKEN` secret; it contains no signing/notarization secret.
  The token has repository Administration
  **read-only**, Actions **read-only**, Attestations **read-only**, and Contents
  **read-only**, plus GitHub's implicit Metadata **read-only**, access in exactly
  six bounded workflow secret references: the full-SHA-pinned checkout, the
  combined two-origin restoration, final-candidate attestation verification,
  predecessor tagged-source verification, the publication helper, and
  post-publication final-attestation verification. Inside the publication
  helper, the token is installed only through its five tracked, timeout-bounded
  GitHub read/download launcher call sites;
- the ordinary job token retains only `contents:write` because GitHub scopes
  permissions per job. GitHub documents that every `uses:` action in that job
  can access `github.token` even when it is not passed as an input. The sole
  accepted action boundary is the full-SHA-pinned, GitHub-owned
  `actions/checkout`; it is explicitly given the read-only PAT and uses
  `persist-credentials:false`. Shell steps expose the write token only to the
  exact publication helper, whose tracked launcher receives it outside argv
  and the launch environment, replaces the transfer stream with `/dev/null`,
  and installs it only for the single exact-ID Release PATCH process;
- immutable Releases and private vulnerability reporting are enabled; and
- no remote tag or Release exists before the approved first-release sequence
  begins.

The v3 lifecycle policy and offline normalizer bind all four workflow
identities, both required CI check runs/jobs from one successful check suite,
both environments, the operator/reviewer/publisher identities, the admin-read
secret name, repository-shadow exclusions, and the exact paths, controls, and
schema of two manual evidence records. Each phase manifest—not the long-lived
policy—binds the fresh record-byte digests. The three phases are:
`predecessor-pre-tag` with zero refs/Releases; `final-pre-tag` with only the
exact predecessor tag and zero Releases; and `pre-publication` with both tags
and the exact final draft. The checked-in operational policy remains
`configured:false`; no live two-pass record exists. Until it is reviewed,
configured, merged, and passed at all three boundaries plus the separate
Settings evidence, the publication workflow is deliberately **not
release-ready**.

The pinned GitHub-owned `actions/checkout` commit receives the protected
read-only token with `persist-credentials:false`. That prevents the credential
from being written into the checkout's Git configuration; it does not turn an
unpinned or unreviewed action into trusted code. Any checkout SHA change is a
release-control change and must be reviewed and re-anchored.
The implicit job-token access described above is an accepted job-scoped trust
limitation; GitHub Actions does not provide step-scoped `permissions`.

## Approval record location and lifetime

The exact record path is:

```text
docs/evidence/releases/v0.1.0/publication-approval.json
```

Create it only after both immutable origin artifacts, the final candidate
draft, the fresh two-pass `pre-publication` controls manifest, clean
quarantined predecessor-to-final lifecycle,
three external beta reports, public and confidential zero-P0/P1 sign-offs, and
public-surface evidence are complete. The record must be one ordinary tracked
blob in a reviewed commit that descends from the release tag. At dispatch:

- that approval commit must equal the current remote `master` HEAD and be the
  single direct successor of the manifest's observed `master` commit;
- the observed pre-approval `master` already contains the immutable
  `candidate-inventory.json`, `predecessor-lineage.json`, three
  `external-beta-0N.json` reports, and `external-beta-set.json` bytes being
  approved;
- the direct-successor diff must add exactly
  `remote-controls-pre-publication.json` and `publication-approval.json`; the
  release-tag, observed-master, and approval-commit workflow/script trees must
  be identical;
- the separately supplied SHA-256 must match the descriptor-bound record bytes;
- `approvedAt` and `expiresAt` must be canonical UTC timestamps;
- the approval window must be no longer than 24 hours, still active, and have
  at least five minutes remaining both during preflight and at the final point
  immediately before the PATCH;
- every publication dispatch and any replacement dispatch must be attempt 1;
  a GitHub workflow rerun is rejected before entering the protected
  environment, and each new dispatch requires a new environment approval;
- any Release already public when a later workflow starts is incident-only and
  must never be adopted as a successful retry; and
- `approverLogin`, `publisherLogin`, numeric remote-policy actors, approval
  mode, and the protected-environment decision must agree case-insensitively by
  login and exactly by numeric ID where GitHub exposes it.

The environment approver agreement is not proved by the approval JSON or by an
`environment:` line in workflow YAML. It depends on the v3 API record for the
actual deployment policy/reviewer/self-review fields and separate read-only
Settings evidence for administrator-bypass behavior and the minimum token
scope that GitHub's environment API does not expose.

Do not merge another commit between approval and dispatch. A changed remote
`master` invalidates the approval and requires a newly reviewed record. From
immediately before the pre-publication two-pass read until the publication
PATCH and post-read finish, impose an exclusive single-writer freeze on
`master`, both tags and the final Release/assets, rulesets, both environments (reviewers,
self-review, deployment policy, and administrator bypass), workflow files and
active states, Actions permissions, repository/environment secret and variable
names, immutable Releases, private vulnerability reporting, labels/repository
metadata, actor roles, and the read-token configuration. The helper re-reads
`master`, both annotated tags, final Release/assets, immutable Releases, actor identity,
manual blobs, and approval-commit CI; the operating freeze is the fail-closed
contract for the remaining Settings surfaces. Any observed or suspected change
ends the attempt and requires a fresh phase snapshot and approval.

## Manual Settings evidence contract

The two exact tracked paths are:

```text
docs/evidence/releases/v0.1.0/release-candidate-admin-bypass.json
docs/evidence/releases/v0.1.0/release-publication-admin-token-scope.json
```

Each is a nonempty, ordinary `100644` UTF-8 JSON blob no larger than 64 KiB,
with no duplicate or extra keys. Never commit a screenshot, token, token value,
secret value, private Settings URL, or personal path. In a protected evidence
store, capture a new screenshot-plus-review-note bundle that visibly includes
the phase challenge (`phase`, UTC observation time, and for pre-publication the
Release ID, peeled final commit, and direct annotated final-tag object SHA).
Redact it,
review the redaction, hash the exact protected bundle bytes, and record only
that SHA-256 as `sourceArtifactSHA256`. Merely relabelling an earlier screenshot
is forbidden. Each phase requires two distinct control-source digests. The
publication helper additionally requires the two `final-pre-tag` sources and
two current `pre-publication` sources to yield four distinct digests. The
earlier `predecessor-pre-tag` captures remain bound inside E0 and cannot be
substituted for either later phase.

The common closed shape is:

```json
{
  "schemaVersion": "desk-setup-switcher.manual-release-control-evidence/v1",
  "phase": "final-pre-tag",
  "control": "release-candidate-administrator-bypass-disabled",
  "administratorBypassEnabled": false,
  "token": null,
  "tokenPermissions": [],
  "observer": { "id": 0, "login": "<policy-operator>", "type": "User" },
  "observedAt": "<canonical-UTC-time>",
  "sourceArtifactSHA256": "<protected-bundle-sha256>",
  "redactionReviewed": true,
  "subject": { "tag": "v0.1.0" }
}
```

For `predecessor-pre-tag`, change only `phase` to that exact value; its subject
remains `{ "tag": "v0.1.0" }` because these fixed records govern the complete
first-public-beta sequence. Capture new sources again for `final-pre-tag`; do
not relabel the predecessor-phase files.

For `release-publication-administrator-bypass-disabled-and-admin-read-token-minimum-scope`,
`tokenPermissions` must be exactly this ordered set and no other permission:

```json
["actions:read", "administration:read", "attestations:read", "contents:read", "metadata:read"]
```

Its `token` field must also be exactly:

```json
{
  "type": "fine-grained-personal-access-token",
  "resourceOwner": "GGULBAE",
  "repositorySelection": ["GGULBAE/easy-switch"],
  "accountPermissions": [],
  "organizationPermissions": [],
  "issuedAt": "<canonical-token-issuance-UTC-time>",
  "expiresAt": "<canonical-future-UTC-time>"
}
```

Create a new release-specific token as part of the protected capture ceremony.
`issuedAt` must be the canonical issuance time shown by that ceremony,
`issuedAt <= observedAt`, and capture must finish no more than 900 seconds
(15 minutes) after issuance. The actual token lifetime from `issuedAt` through
`expiresAt` must be positive and no more than exactly 30 days. A current gate
also requires at least 2,700 seconds (45 minutes) remaining at verification
time; exactly 2,700 seconds is accepted and 2,699 is rejected. Historical
`predecessor-pre-tag` and `final-pre-tag` records retain the same
issuance/capture and 30-day lifetime
contract but are not required to remain unexpired at the later publication.
Any additional repository, account permission, organization permission,
repository, token type, overlong lifetime, stale issuance capture, or short
current residual is rejected. Rotate the protected secret and capture new
evidence before either boundary; never record the credential value.

GitHub documents Metadata as the implicit read-only permission added to a
fine-grained Contents-read token; it is not an extra write capability. See
[GitHub's fine-grained PAT template documentation](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens#pre-filling-fine-grained-personal-access-token-details-using-url-parameters).

For each `pre-publication` record, replace `phase` and `subject` exactly:

```json
{
  "phase": "pre-publication",
  "subject": {
    "peeledCommit": "<exact-tag-commit>",
    "releaseId": 0,
    "tag": "v0.1.0",
    "tagObjectSha": "<direct-annotated-tag-object-sha>"
  }
}
```

The snippets contain rejected placeholders and are templates only. IDs must be
positive integers, SHAs lowercase and exact length, the observer must equal the
policy operator by numeric ID/type and case-insensitive login, and the current
phase observation must be no more than 24 hours old. The immutable final tag's
`final-pre-tag` records are re-read later only as strict historical baselines;
their original freshness was required by the final-pre-tag gate and does not
create a 24-hour whole-release deadline. The manifest binds current record
digests to its `expectedCommit`, and the approval-only direct successor binds
that observed master externally, avoiding an impossible self-referential HEAD
field inside a tracked JSON blob.

All release-control timestamps use canonical UTC (`YYYY-MM-DDTHH:MM:SSZ`) and
must preserve this nondecreasing chronology:

```text
predecessor manuals observedAt ≤ E0 collectedAt ≤ final manuals observedAt ≤ E1 collectedAt ≤ pre-publication manuals observedAt ≤ pre-publication manifest collectedAt ≤ approval approvedAt
```

The candidate and beta evidence independently preserve:

```text
candidate manifest created ≤ candidate inventory reviewedAt ≤ each report startedAt ≤ each report completedAt ≤ set reviewedAt ≤ set createdAt ≤ approval approvedAt
```

When the two manual records in a phase have different observation times, both
must satisfy the applicable side of the inequality. Equality is accepted; a
timestamp inversion invalidates the attempt.

## Closed JSON schema

The block below is intentionally invalid and must not be copied as evidence.
Placeholders, `false` gates, and a `pending` decision are rejected. A real record
has exactly these keys and no duplicates or extensions:

```json
{
  "schemaVersion": "desk-setup-switcher.publication-approval/v2",
  "subject": {
    "repository": "GGULBAE/easy-switch",
    "tag": "v0.1.0",
    "commit": "<exact-tag-commit>",
    "remoteControlsObservedMasterCommit": "<pre-approval-master-commit>",
    "releaseId": 0,
    "candidateOriginRunId": 0,
    "candidateOriginRunAttempt": 1,
    "candidateArtifactId": 0,
    "candidateArtifactSHA256": "<candidate-archive-sha256>",
    "finalDMGSHA256": "<final-dmg-sha256>"
  },
  "gates": {
    "remoteControlsStable": false,
    "signedNotarizedStapled": false,
    "exactNineAssetsAndAttestations": false,
    "immutableReleases": false,
    "cleanQuarantinedLifecycle": false,
    "threeExternalBetas": false,
    "zeroPublicP0P1": false,
    "zeroConfidentialP0P1": false,
    "publicSurfaceReady": false
  },
  "evidence": {
    "candidateInventorySHA256": "<actual-candidate-inventory-sha256>",
    "releaseEvidenceSHA256": "<sha256>",
    "releaseManifestSHA256": "<actual-release-manifest-sha256>",
    "remoteControlsEvidenceSHA256": "<sha256>",
    "cleanLifecycleSHA256": "<sonoma-report-sha256>",
    "externalBetaSetSHA256": "<actual-beta-set-sha256>",
    "externalBetaReportSHA256": ["<sha256-1>", "<sha256-2>", "<sha256-3>"],
    "finalDMGProvenanceSHA256": "<actual-provenance-bundle-sha256>",
    "predecessorLineageSHA256": "<actual-predecessor-lineage-sha256>",
    "publicBlockerQuerySHA256": "<sha256>",
    "confidentialBlockerSignoffSHA256": "<sha256>",
    "publicSurfaceSHA256": "<sha256>"
  },
  "approval": {
    "decision": "pending",
    "releasePublication": false,
    "approvalMode": "one-maintainer",
    "approverLogin": "<github-login>",
    "publisherLogin": "<github-login>",
    "approvedAt": "<canonical-utc-time>",
    "expiresAt": "<canonical-utc-time-within-24-hours>"
  }
}
```

`independent-review` requires different approver and publisher logins.
`one-maintainer` requires the same login and is an explicit governance
limitation, not a two-person review claim. `releasePublication` must be true.
This record grants no site-publication authority. The no-download GitHub Pages
holding site has its own explicit approval and deployment contract in
[GITHUB-PAGES-PUBLICATION.md](GITHUB-PAGES-PUBLICATION.md); that approval grants
no release authority. A later transition from holding copy to the exact
immutable Release URL remains a separate public-copy finalization change. It
updates the release-publication record and bounded public-document/status set,
deliberately revises the Pages builder's holding-only guard, changes no app
component code, and still requires the user's final release-site approval.

The approval validator proves the record's exact shape, identifiers, actual
trusted digests, booleans, actors, ordered report set, Sonoma lifecycle binding,
and time window. The publication helper first descriptor-reads and semantically
validates the actual final manifest, DMG, and provenance bundle; the actual
predecessor manifest, DMG, and provenance bundle; the v3 final-pre-tag boundary;
the candidate inventory, predecessor lineage, three reports, and protected
independence-review set. It also binds the predecessor tag object and earlier
predecessor-pre-tag evidence digest before supplying calculated values to the
approval validator. The release approver still owns real-world facts that a
privacy-safe record cannot independently prove, especially whether the
protected candidate history is exhaustive and whether the private roster
represents three distinct external people.

`remoteControlsEvidenceSHA256` is the SHA-256 of the exact
`remote-controls-pre-publication.json` manifest added beside this approval. The
manifest binds the observed pre-approval `master`, exact tag commit, exact draft
Release ID, both annotated tag objects and peeled commits, both earlier
remote-controls evidence digests, all four workflow blobs and anchor reads, the
complete workflow inventory, both environment API projections, and both manual
evidence digests. The publication helper validates that closed schema before
validating this digest; the approval validator does not independently interpret
the underlying Settings screenshots or token-scope record.

## Publication sequence

1. Establish the clean protected `v0.0.9`/build-1 source commit **P** on the
   effective remote `master`. P contains two fresh `predecessor-pre-tag` manual
   records and all four reviewed workflow blobs. Wait for exact-P CI and keep
   remote `v*` refs and Releases empty.
2. From a clean, complete, non-shallow checkout of P, run the
   `predecessor-pre-tag` two-pass gate with an absent output path outside the
   repository in an owner-owned mode-0700 directory. Preserve the exact
   mode-0600 bytes as external evidence **E0**.
3. Create exactly one annotated `v0.0.9` tag object locally, targeting P. Its
   entire message must be
   `remote-controls-predecessor-pre-tag-sha256: <E0-SHA-256>`. Record the object
   SHA and peeled P commit. Do not push, recreate, move, or force the tag.
4. Create **P1** as P's direct single-parent child. P1 adds only unchanged E0 at
   `docs/evidence/releases/v0.1.0/remote-controls-predecessor-pre-tag.json` as
   an ordinary `100644` blob. Integrate it without a merge commit while
   preserving the exact P→P1 edge, wait for exact CI, and rerun the semantic and
   history checks.
5. Obtain a separate authorization to push the predecessor tag. Push only the
   already recorded object; its remote object SHA and peeled P commit must match
   exactly.
6. Separately authorize one attempt-1 `build-candidate` dispatch for
   `v0.0.9`/build 1. Retain its exact nine-asset origin run, artifact ID, archive
   digest, manifest, final DMG, and provenance bundle. Never rerun it, prepare a
   draft from it, or create a GitHub Release for it.
7. Establish the descendant clean `v0.1.0`/build-2 source commit **F**. The
   `.github/workflows` and `scripts/release` trees at P and F must be
   byte-identical. F contains fresh `final-pre-tag` manual records. Wait for
   exact-F CI; the remote boundary must contain exactly annotated `v0.0.9` and
   zero Releases.
8. From F, run the `final-pre-tag` two-pass gate with the exact predecessor
   commit and tag-object SHA. Preserve its mode-0600 bytes as **E1**. E1 must
   bind E0's digest and the exact predecessor tag/commit boundary.
9. Create exactly one annotated `v0.1.0` tag object locally, targeting F. Its
   entire message must be
   `remote-controls-final-pre-tag-sha256: <E1-SHA-256>`. Record the object SHA
   and peeled F commit. Do not push, recreate, move, or force the tag.
10. Create **F1** as F's direct single-parent child. F1 adds only unchanged E1
    at `docs/evidence/releases/v0.1.0/remote-controls-final-pre-tag.json` as an
    ordinary `100644` blob. Integrate it without a merge commit while preserving
    the exact F→F1 edge, wait for exact CI, and rerun the semantic/history check.
11. Obtain a separate authorization to push the final tag. Push only the
    already recorded object; its remote object SHA and peeled F commit must match
    exactly.
12. Separately authorize one attempt-1 `build-candidate` dispatch for
    `v0.1.0`/build 2 and retain its distinct exact nine-asset origin. Never rerun
    either origin build.
13. Prepare the exact `v0.1.0` draft from only the build-2 origin. The draft
    contains exactly its nine assets and never incorporates or publishes the
    predecessor asset set.
14. Restore both origins. Complete the clean-download lifecycle, mandatory
    predecessor acquisition and upgrade, candidate inventory v1, predecessor
    lineage v3, three external-beta v3 reports, external-beta-set v2, protected
    independence review, both zero-blocker decisions, and final public-surface
    review. Commit the six fixed inventory/lineage/beta blobs on `master`; their
    bytes and both earlier remote-controls records must not change later.
15. Create new protected screenshot/review-note bundles, replace both manual
    JSON blobs with fresh `pre-publication` challenges for the final tag object,
    its peeled commit, and the exact final draft Release ID, and wait for exact
    CI. The v3 API manifest separately binds both annotated tags and peeled
    commits; neither tag moves.
16. Start the Settings/repository single-writer freeze. From the clean
    refreshed-manual commit, run the v3 `pre-publication` verifier with both
    predecessor anchors, both final anchors, both earlier evidence digests, and
    the exact draft ID. It writes only the normalized manifest after two
    identical complete observations.
17. Create one direct-successor commit that adds exactly
    `remote-controls-pre-publication.json` and `publication-approval.json`.
    Review it, wait for its exact master-push **Verify macOS app** and **Verify
    public site and release assets** jobs to pass, and keep the freeze active.
18. Confirm canonical UTC ordering across E0 collection, E1 collection, current
    pre-publication manual observations, pre-publication collection, and
    `approvedAt`. Dispatch **Publish approved signed release** from exact
    `v0.1.0`, supplying both commit/tag-object identities, both origin
    run/artifact/archive/final-DMG identities, Release ID, approval
    commit/digest, actors, and confirmation phrase.
19. Approve `release-publication` only after comparing those inputs with the
    protected evidence. The workflow run must be attempt 1; never use GitHub's
    rerun command for publication.
20. The workflow restores both origins, requires one repository Release—the
    named final draft—verifies its metadata and all nine final assets twice,
    confirms immutable Releases, validates actual predecessor/current
    materials and lineage/beta bytes against the approval, and validates both
    named jobs from the approval commit's exact successful master-push CI. It
    downloads every final asset before the sole exact-ID PATCH, confirms
    immutability, and downloads and verifies every public asset again. A later
    run never adopts a pre-existing public Release. Only the same live process
    that sent the PATCH may resolve a missing/malformed response by an immediate
    exact public-state read.
21. Before dispatching publication, prepare and review a bounded public-copy
    finalization patch locally, but do not push or merge it. Record its exact
    `master` base, resulting Git tree digest, and closed file allowlist. The
    patch must include the release-publication record, the deliberate
    holding-only Pages builder transition, README, both guide indexes/guides,
    PRIVACY, SUPPORT-MATRIX, SECURITY, SUPPORT, and only the directly required
    roadmap/completion/status records. It preserves the approved Pages origin
    and base path, changes no site component code, and the immutable Release
    body must already be self-contained with no branch-lifecycle document link.
22. Keep the freeze through the workflow's final public download verification.
    After success, revoke the release-specific fine-grained PAT and remove or
    rotate `RELEASE_ADMIN_READ_TOKEN`. Record only a read-only Settings
    confirmation that the old credential is no longer active; never log its
    value. End the freeze only after this cleanup evidence is retained.
23. After the canonical Release URL and all assets are visibly public and
    verified, re-read `origin/master`. If it differs from the recorded base,
    stop and regenerate/re-review the patch; do not silently rebase it. Publish
    the prepared patch for protected review only now. Its review-head tree must
    equal the recorded tree, pass `make verify-public-surface`, and pass exactly
    the two required CI jobs.
24. Merge through the protected branch. Read back the final `master` SHA and
    require its Git tree to equal the reviewed tree. Then require one
    `master`-push CI run bound to that exact SHA whose only required jobs are
    successful **Verify macOS app** and **Verify public site and release
    assets**. A pull-request run on a different SHA is not master evidence.
25. Only after that exact master run passes may the public holding site
    transition to separately approved release/download copy. Verify canonical
    and Open Graph URLs, support/security routes, download identity, language
    switching, captions, and the project-code no-cookie/no-tracking boundary
    from a clean session. The transition and every announcement retain
    separate final user approval.

Any ambiguity observed before the PATCH prevents the mutation. GitHub provides
no compare-and-swap Release publish operation, so a change inside the final
GET-to-PATCH window can only be detected by the mandatory post-publication
reads; in that case the workflow fails after the immutable Release is already
public and cannot roll it back. Do not edit, replace, delete, or republish it;
follow the patch-release incident runbook. `HUP`, `INT`, `QUIT`, or `TERM`, a
workflow cancellation, runner/host loss, unavailable or incomplete logs, or
any recovery outside the same live workflow process is incident-only. It is
refused as an automatic retry even when the interruption appears to precede the
PATCH.

## Failed-attempt renewal

The approval JSON is a time-bounded authorization for one exact candidate, not
an enforceable one-use reservation. Reuse is eligible only when a named normal
fail-closed exit emitted `SAFE_PRE_PATCH_FAILURE`, the same complete Actions
log contains no `PATCH_ATTEMPT_BEGIN`, and the runner plus helper process tree
then ended normally. Marker absence is never proof of non-entry. `HUP`, `INT`,
`QUIT`, `TERM`, workflow cancellation, runner/host loss, unavailable or
incomplete logs, or any failure at/after `PATCH_ATTEMPT_BEGIN` is ambiguous and
incident-only. For an eligible normal failure, a new read-only exact-ID GET must
show the same draft/tag/assets.
Recheck `master`,
the annotated tag object and peeled commit, all assets, current manual evidence,
immutable Releases, and every frozen Settings surface. If the same approval
and current manual records remain within their respective windows and nothing
changed or is suspected to have changed, a **new** attempt-1 dispatch may reuse
that approval; it still requires a new `release-publication` environment
approval. Never use GitHub's rerun command.

If the approval or manual evidence expired, or any frozen surface may have
drifted, create a new evidence attempt. Use the next unused, exactly three-digit
ASCII attempt number `NNN` from `001` through `999` and archive exactly these
four fixed-path files:

```text
docs/evidence/releases/v0.1.0/attempts/NNN/remote-controls-pre-publication.json
docs/evidence/releases/v0.1.0/attempts/NNN/publication-approval.json
docs/evidence/releases/v0.1.0/attempts/NNN/release-candidate-admin-bypass.json
docs/evidence/releases/v0.1.0/attempts/NNN/release-publication-admin-token-scope.json
```

The attempt directory and all four targets must be absent and untracked; any
existing path makes the renewal invalid. In one reviewed docs-only commit, use
`git mv` for exactly those four files and require the diff to contain only four
byte-preserving renames into the same `NNN` directory. Each archived byte stream
must equal `git show <prior-approval-commit>:<original-fixed-path>`, where the
prior approval commit is the exact SHA supplied to the ended dispatch. Never
overwrite, edit, or reuse an attempt directory. In a later reviewed docs-only
commit, capture new protected bundles and add fresh phase-bound manual records
at their fixed paths, then wait for exact-commit CI. Run a new two-pass
pre-publication snapshot, then create the usual direct-successor commit that
adds only new fixed-path manifest/approval files with new times and digests.

If the Release is public, a PATCH may have been sent, or its outcome is
ambiguous after the originating process ended, reapproval and automatic retry
are forbidden. Preserve state and use read-only incident review; do not edit,
replace, delete, move the tag, or claim a later workflow recovered the run.
Retain only the bounded read access needed for that review, then revoke the PAT
and remove or rotate the protected secret with a value-free Settings
confirmation.

## Authoritative GitHub references

- [Immutable releases](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases)
- [Repository immutable-release setting API](https://docs.github.com/en/rest/repos/repos?apiVersion=2026-03-10#check-if-immutable-releases-are-enabled-for-a-repository)
- [Release API](https://docs.github.com/en/rest/releases/releases?apiVersion=2026-03-10)
- [Manually running a workflow](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)
- [Using `GITHUB_TOKEN` in a workflow](https://docs.github.com/en/actions/tutorials/authenticate-with-github_token)
