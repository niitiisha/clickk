# Click feature checklist

Use this list when planning a change and reviewing a pull request. Check an item only after the behavior works in the new app. Record device checks separately. A passing layout test cannot verify camera hardware.

Compared [Click at 0addeda](https://github.com/niitiisha/click/tree/0addeda16f1dd8e97b0050f5c838238688fe03ac) with [the new Flutter prototype at 685987c](https://github.com/niitiisha/clickk/tree/685987c). Both original branches pointed to the same revision at review time.

## What the prototype already has

- [x] Select a reported rear wide camera when available, fall back to an available camera and keep identically classified cameras selectable.
- [x] Fit the shutter within the safe area on four iPhone layouts and one Android layout in widget tests.
- [x] Show a retry action when no camera is detected and explain denied camera access. The no-camera state also appeared on the iOS simulator.

The prototype also has code for preview, switching, grid, temporary pose import, opacity, visibility, removal, capture and zooming the latest shot. The checks below cover what still needs verification or completion.

## 1. Camera and framing

Reference files under lib include screens/camera_screen.dart, screens/home_screen.dart, providers/overlay_provider.dart, widgets/zoom_controls.dart and widgets/camera_settings_panel.dart.

- [ ] Compare the iPhone viewfinder, top controls, shutter, thumbnail and flip button with stock Camera screenshots at the same screen size and iOS version. Keep the shutter reachable with a pose active.
- [ ] Verify front and rear switching and lens selection on real phones. Android gets one simple layout with the accessible lenses. Keep distinct cameras selectable and avoid guessed Pro settings on unknown phones.
- [ ] Add verified zoom stops, continuous pinch and a horizontal drag dial with active magnification, ticks and verified focal lengths. Clamp zoom to device limits and distinguish digital crops from physical lens changes.
- [ ] Keep pinch and trackpad zoom from moving the camera/profile pager. Test switching lenses during a gesture.
- [ ] Support flash off, auto and on where available. Refresh availability on camera change.
- [ ] Add a visible countdown for off, 3 s and 10 s. Block repeated taps and handle backgrounding without a surprise shot.
- [ ] Restore the quick panel for flash, timer, exposure, aspect, grid and settings. Verify dismissal, reset and the grid starting off.
- [ ] Tap to focus and meter at the visible point. Show a fading focus indicator. Hold to lock AE/AF and tap again to release. Respect separate focus and exposure capabilities.
- [ ] Drag vertically on the focus indicator to adjust exposure. Synchronize the exposure slider and reset button, including device limits.
- [ ] Start at 4:3 and cycle through 1:1 and 16:9. Match the saved crop to the preview and map focus correctly through the crop and mirrored selfie preview.
- [ ] Rotate control icons with tilt while keeping the page steady. Verify upright, both landscape directions and upside-down output.
- [ ] Check app suspension, permission denial, gallery return and rapid camera changes on device. Verify that one shutter press creates one clean image.

## 2. Reference pose and Saved poses

Reference files include screens/saved_poses_screen.dart, providers/saved_poses_provider.dart, services/pose_storage.dart and services/photo_permission.dart.

- [ ] Give Add pose two paths. Open Photos uses one temporary image without saving it. Saved poses opens the persistent library. Both should return to the camera with the selected image visible.
- [ ] Resolve framing before capture testing. The original fills and crops the pose at 50% opacity. The prototype fits the whole image at 42%. Compare mismatched ratios before choosing a default.
- [ ] Test change, hide, show, remove and full-range opacity. Preserve alignment when the controls move, and keep the guide and grid out of saved images.
- [ ] Import multiple photos into app storage, show newest first and restore on relaunch. Handle cancellation, limited Photos access, denial and recovery through Settings.
- [ ] Compare local imports against saved files and earlier selections in the same batch. Let the user skip or save another copy of each duplicate.
- [ ] Accept pasted Pinterest Pin links and direct image URLs. Handle bad links, non-images and network failures. Preserve the 15-second request timeout and 25 MiB download limit. Prevent double submissions.
- [ ] Show the right loading and empty states. Single tap opens the viewer, double tap uses a pose and long press lifts a rounded preview over a blurred background.
- [ ] Swipe between poses, pinch and double-tap to zoom, and avoid paging while zoomed. Use photo must return to the camera from either entry point.
- [ ] Save or delete individual poses. Support select, select all, deselect, cancel, batch export to Photos and confirmed batch deletion. Report failed exports.
- [ ] Clear the active overlay when its saved file is removed from either the viewer or selection mode. Keep independent Photos copies intact.

## 3. Your clicks

Reference files include screens/clicks_screen.dart, providers/clicks_provider.dart, services/photo_storage.dart and widgets/save_to_photos_button.dart.

- [ ] Save every shot locally and update the thumbnail. Relaunch with several shots and verify that earlier shots remain accessible. The prototype opens only the latest shot.
- [ ] Open the newest-first gallery from the camera thumbnail and profile. Cover empty and loading states.
- [ ] Swipe, pinch and double-tap in the viewer. Save individual images to Photos with progress and error feedback.
- [ ] Confirm deletion, keep the current index valid and handle the last image. Deletion must leave any exported copy in Photos.

## 4. Profile, settings and polish

Reference files include screens/profile_screen.dart, screens/edit_profile_screen.dart, screens/settings_screen.dart, providers/settings_provider.dart and widgets/app_update_card.dart.

- [ ] Navigate between camera and profile by swipe or button. Your space links to Your clicks, Saved poses and Settings. Return without losing the current pose.
- [ ] Save name and avatar across launches and update the shared badge. Show initials and the six original avatar choices in a four-column scrollable tray with half-height and expanded positions, drag handle and pinned actions.
- [ ] Show a read-only profile summary in Settings, an explanation of local storage and deletion, and the app version.
- [ ] Persist Save shots to Photos, Save linked poses to Photos and Keep pose after capture. All three originally default on. Test each off and on, including denied Photos access. Export failure must preserve the local copy.
- [ ] Restore the dark theme, blue accents, liquid button presses and platform-appropriate controls and confirmation dialogs.

## Release and test coverage

- [ ] Restore regression coverage for tilt, focus mapping, zoom selection and image crop/rotation. Replace the old unknown-device Pro fallback expectation with a capability-based test.
- [ ] Add tests for pose removal, duplicate imports, preference persistence, countdown cancellation, library deletion and failed exports. Use synthetic images.
- [ ] Verify camera behavior on a physical iPhone and the basic layout on Android. Record device, OS, pass/fail and any differences. A simulator without a camera covers layout and recovery only.
- [ ] Confirm App Store ID and storefront before enabling update prompts. Test newer, equal, older and unavailable versions and verify the store destination. The original card has an empty ID and uses the India storefront.

## Separate backlog

The original app has placeholders for mobile, email, birth date, anniversary and gender. Log out is disabled without an account callback. The camera panel’s additional settings action only displays a message. Treat completing these as new work. Extra avatars, pose folders, favorites and moving or resizing the overlay are proposals.

## Account libraries
- [x] Test library merging, explicit deletion and invalid filenames in unit tests.
- [ ] Confirm both email links and verify the same library after changing email.
- [ ] Check two phones, offline changes and isolation across accounts with test images.

## Guest limits and camera sessions
- [x] Test the six-pose cap and slot reuse after deletion.
- [x] Test gallery isolation and cancellation with temporary files.
- [ ] Verify the Photos warning with permissions denied and a successful manual export on iPhone.

## Profile details
- [x] Test signed-in profile restoration, cleared fields and guest isolation with a simulated store.
- [ ] Verify edits from a physical phone and confirm a second account cannot read them.

## Usernames
- [x] Verify the starter handle matches Supabase on simulator launch.
- [ ] Check a rename and collision with two signed-in test accounts.

- [x] Widget test for typing, stale username responses and connection failures.

## Security and account capacity
- [x] Check local, batch and linked imports against the account limit and test JPEG size.
- [x] Run a rollback-only storage policy test with a synthetic identity.
- [x] Widget test for one-time code entry, retry, resend, changing addresses and successful verification with simulated responses.
- [ ] Verify real code delivery for new and returning users and sign-in from Welcome and Profile.
- [ ] Test two-device sync at capacity, including delete and replace.

- [x] Provider test caps signed-in imports at 30 across collections and frees a slot on deletion.
- [ ] Verify a 30-pose library on a second device.
