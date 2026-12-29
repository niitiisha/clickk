# Passwordless email sign-in

Removed the Profile password action and replaced the shared email form with Supabase email OTP. Google and guest entry points are unchanged. Flutter tests use simulated email responses. No live inbox or device verification yet.

## Deployment

Configured Brevo SMTP in Supabase and verified that both Confirm sign up and Magic link or OTP retained the code placeholder after reloading. The repository includes a minimal fallback template.

Verify new and returning accounts with real email, check an expired code, and confirm the same account library loads. Removing the app password interface does not revoke existing credentials.
