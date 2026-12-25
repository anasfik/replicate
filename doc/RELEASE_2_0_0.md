# Replicate 2.0.0 release procedure

This one-release workflow is proposed to permit publishing from GitHub rather
than a local CLI OAuth callback. It is not enabled by this document alone and
does not authorize future releases.

Official reference: https://dart.dev/tools/pub/automated-publishing (checked
2026-12-25). Pub.dev supports GitHub-issued short-lived OIDC credentials for
tag-push events; a manual workflow dispatch alone is not accepted.

## Owner setup (before any tag exists)

1. Sign in to https://pub.dev/packages/replicate/admin as the existing package
   uploader or publisher administrator. Verify the package and account.
2. Review and merge the release-workflow PR only if you approve it.
3. Configure [GitHub tag rules](https://github.com/anasfik/replicate/settings/rules)
   so only authorized release maintainers can create, update or delete
   `v2.0.0` (and preferably protect all release tags).
4. Set up the GitHub deployment environment `pub.dev` in repository Settings >
   Environments. Restrict its allowed deployment tags to the exact
   `v2.0.0` tag, require explicit owner review, and disable bypass if available.
   Do not allow a release if these restrictions cannot be configured.
5. On pub.dev Admin, enable GitHub Actions publishing with repository
   `anasfik/replicate`, tag pattern `v{{version}}` and required GitHub Actions
   environment `pub.dev`. The pattern needs the version placeholder; the workflow
   and deployment environment bound this release to `v2.0.0`.
6. Confirm GitHub Actions can execute jobs. At the time this workflow was
   prepared, Actions runs were blocked by an account-level billing lock.
   Do not create the release tag while Actions is blocked.

## Publish only after explicit release authorization

- Verify that pub.dev still reports an earlier version and that `v2.0.0` does
  not already exist. Ensure the reviewed, merged main commit contains the
  expected package name, version, and workflow. Do not retag or overwrite
  an existing release.
- The owner can create the new tag `v2.0.0` against that exact main commit,
  using GitHub's release interface or Git. The push starts an independent
  test matrix (Dart 3.3.4 and 3.14.5) plus a dry-run. Only after tests succeed
  does the environment-gated publication job request an OIDC identity.
- Review the run and approve the environment deployment only for the
  authorized, tested release. The publisher job uses the official Dart setup
  action and does not require a stored token or refresh credential.
- Confirm the result in the GitHub Actions log and the package page
  https://pub.dev/packages/replicate, then check
  https://pub.dev/api/packages/replicate and the pub.dev Admin audit log.
  Do not retry an ambiguous upload before checking whether 2.0.0 exists.
- After publication, remove/disable the pub.dev automated publishing trust
  and retire this one-release workflow, unless the owner explicitly authorizes
  a future release policy. Do not broaden the tag/environment rules silently.

## Alternative cloud route

Google Cloud-based trusted publishing requires a project and an authorized
service-account identity that a package administrator has expressly allowed
on pub.dev. A trusted short-lived identity (for example, workload identity
federation) is preferable to an exported account key. This is not configured
here and is not an alternative to granting legitimate package authority.
Never share Google authorization codes, private keys, or pub credentials in
chat or place them in the repository.
