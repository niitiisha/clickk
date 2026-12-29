# Username availability

Deployed click_username_available for authenticated accounts. It returns a boolean and excludes the caller's own handle. The unique index still decides conflicts at save time. Edit Profile waits 350 ms after input and ignores outdated results.

51 Flutter tests passed. The widget test uses simulated responses to check rapid edits, pasted handles, available and taken names, and network errors. Live two-account validation is pending.
