# Signed-in profile details

Applied the click_profile_details migration and opened click_admin.all_profiles in the Table Editor. The view joins the auth identity and account profile by user ID. Mobile is self-reported. It does not prove ownership or indicate marketing consent. Avatar stores a selection ID. Guest edits stay local.

Flutter tests with fake storage cover first sync, fields cleared by a user, restoration, independent edits, guest separation and save failures. The Table Editor has a Refresh table data button. No continuous admin feed is configured.
