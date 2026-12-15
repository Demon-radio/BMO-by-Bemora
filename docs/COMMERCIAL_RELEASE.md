# Commercial Release Readiness — BMO by Bemora

## Product status

The Windows build is a portable x64 ZIP: users extract it and run `BMO-by-Bemora.exe`. Preferences are stored locally. The Windows CI workflow runs the Godot smoke tests, exports the package, verifies the executable and package checksums, and publishes the verified ZIP as a 14-day workflow artifact. The app identifies its current version in Help & About.

The project does not yet include an installer, automatic updates, a license-key system, in-app purchases, subscriptions, telemetry, or a support portal. Those are separate product decisions; the current build can be distributed as a paid one-time download through a storefront that handles checkout and delivery.

## Release gates

1. **Rights and asset inventory.** Keep the applicable commercial-use license in private business records and confirm that its scope covers the exact character art, name/branding, promotion, paid distribution, territories, and channels. The repository describes the character assets as commercially licensed. Review every audio recording and composition separately: `assets/Audio/README_SONGS.md` identifies several song files as existing/restored recordings and marks the four long-form WAV files as mock placeholders. Include each recording only when its specific rights cover commercial redistribution; do not commit private license documents or signing credentials.
2. **Signed Windows executable.** Obtain an organization-controlled Authenticode code-signing certificate, install it in the current Windows user's certificate store, and sign a release build with the certificate thumbprint. The export script verifies the signing usage, private-key access, and resulting signature before packaging. Example:

   ```powershell
   .\tools\export_windows.ps1 -CodeSigningThumbprint "CERTIFICATE_THUMBPRINT"
   ```

   The certificate is intentionally not bundled with the project. Test the signed build on a clean Windows 10/11 machine before selling it.
3. **End-user acceptance.** Test install/extract, first launch, exit, saved preferences after restart, mute/volume, dragging, screen-edge snapping, a display with negative coordinates, multi-monitor movement, DPI scaling, and running from a folder whose path contains spaces. Repeat after an upgrade so saved preferences remain safe.
4. **Version and support.** Bump `VERSION` and the Windows `application/file_version` and `application/product_version` values in `export_presets.cfg` together for every release; the build script rejects mismatches. Publish a short changelog, supported Windows versions, a support contact, refund terms, privacy statement, and uninstall/reset instructions on the chosen storefront.
5. **Release integrity.** Use the ZIP and `.sha256` produced by the successful Windows CI run. The script also emits a SHA-256 manifest for the included EXE, PCK, and quick-start guide. Do not publish a package from an unverified local export.

## Suggested launch path

Start with a single paid, portable Windows release and a storefront that provides payment, file delivery, and refund handling. Validate demand and support volume first. Consider an installer, auto-update channel, optional cosmetic add-ons, or other monetization only after the product's rights, user support, and update process are settled; none of those mechanisms is enabled by this repository today.
