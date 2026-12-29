# Security and library limits

Checked the repository for secrets and private paths. Enabled a local staged-file check with git config core.hooksPath .githooks. Other clones need that setting to enable the hook. The GitHub workflow scans pushes and pull requests. A synthetic key in a separate temporary index triggered the local check.

Email sign-in uses Supabase Auth. The profile password screen requests reauthentication and submits the nonce to Supabase. The app requires 12 characters for new passwords. Provider-side settings determine enforcement outside Click. No passwords belong in profile data. Google sign-in remains available.

Applied the migration to the Click project. A rolled-back database test as a synthetic authenticated identity saw no existing private rows or objects, rejected a foreign storage path, accepted 20 synthetic object records and rejected a 21st. This tests database permissions, not the full mobile upload path.

Guest libraries allow six references. Signed-in accounts allow 20. New cloud copies are static JPEGs up to 400,000 bytes, with the local source unchanged. Existing cloud files were left intact. Ten thousand full libraries would use up to 80 GB for new image files alone. Metadata, bandwidth, backups and other services require separate budgeting.

Pending live checks include verification email delivery, password update, restoring images on a second device and concurrent uploads near the limit.

The first Gitleaks run reported one generic key match on the Supabase publishable client key. Verified the key category and scoped the exception to the exact historical commit, path, rule and line. Future changes remain scanned. See https://supabase.com/docs/guides/api/api-keys.
