# Shared pose limit

Raised the signed-in library and storage checks to 30. Both database definitions were verified in Click after applying the migration. All 60 Flutter tests passed, including the batch overflow and link limit test. Cross-device sync was not tested. Guest limits and JPEG settings are unchanged.
