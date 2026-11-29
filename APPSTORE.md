# App Store listing

Version 1.0. Build 3 was submitted for review on 2026-11-28. Build 4 is prepared in the repo and has not been uploaded.

This file is what should be in App Store Connect together with build 4. Fields marked *(not in App Store Connect yet)* differ from what was submitted with build 3.

**Name** (30 max): Langnes-SurroundTest
**Subtitle** (30 max): Check every speaker
**Category:** Utilities
**Price:** Free, all countries and regions except China mainland
**Age rating:** 4+
**Copyright:** 2026 Mario Knutsen
**Release:** automatic after approval

**Keywords** (100 max) *(not in App Store Connect yet)*:
5.1,7.1,subwoofer,receiver,soundbar,home theater,audio,setup,channel,wiring,calibration,stereo,hifi

**Description** *(not in App Store Connect yet)*:
Is every speaker working, and is it plugged into the right place? Langnes-SurroundTest plays a sound on one speaker at a time so you can hear for yourself.

• Stereo, 5.1 and 7.1 setups, shown as a room around your seat
• Select a speaker, or let the app walk around the room
• Pink noise, chime, sonar, or a voice that says each speaker's name
• Low tone and bass drop for the subwoofer

The speakers shown follow the audio output Apple TV reports, so the app cannot tell which speakers are physically connected. Surround testing requires a receiver or speaker system that Apple TV reports as surround. Height (overhead) speakers are not tested. Start at a moderate volume.

**Support URL:** https://apps.langnes.cc/support
**Marketing URL:** https://apps.langnes.cc/apps/surroundtest

**Privacy policy** (Apple TV Privacy Policy field) *(not in App Store Connect yet)*:
Langnes-SurroundTest does not collect, store or share any personal data. It has no accounts, analytics, advertising or tracking, and it does not use the network. Because nothing is collected, there is nothing to retain or delete. Questions or problems? Contact the developer at https://apps.langnes.cc/support

The same text is shown in the app under Privacy (`PrivacyView.swift`). Keep the two in step.

**App Privacy answer:** Data Not Collected

**Review notes** *(not in App Store Connect yet; describes build 4)*:
No account, sign-in, purchase or network connection is needed. The app has one screen plus a Privacy screen.

How to test
1. Open the app. The room is shown from above with your seat in the middle. The line under the title shows the audio output Apple TV reports, for example "Stereo · 2 channels" or "5.1 · 6 channels".
2. Select a speaker to play the chosen sound on that channel only. Select it again to stop.
3. Press Play/Pause on the remote, or select Test All Speakers, to play each available speaker in turn, 2 seconds each. Press it again to stop.
4. Noise, Chime, Sonar and Voice at the bottom choose the sound. The subwoofer plays a low tone or a bass drop instead.
5. Select Privacy at the bottom right to read the privacy policy and the support contact inside the app. Back closes it.

On a stereo-only setup
With a TV or stereo output, Apple TV reports 2 channels. Front Left and Front Right work, the other six speakers are dimmed and cannot be selected, and the caption reads "Only stereo is available. For surround, check Settings › Video and Audio on your Apple TV." This is the expected behaviour, not an error: the app only offers the channels Apple TV reports, so it cannot play a surround channel on a stereo output.

Hardware needed for 5.1 and 7.1
An Apple TV connected by HDMI to an AV receiver or soundbar that Apple TV reports as 5.1 or 7.1. All eight speakers are then enabled (six for 5.1). A demo video recorded on such a setup: <DEMO VIDEO LINK, to be supplied>

Voice
Voice says the name of each speaker, for example "Front Left". The clips are made on the device with the system speech synthesizer when the app opens, which can take up to about 20 seconds. Until they are ready the Voice button is dimmed, shows an hourglass and cannot be selected, and the caption reads "Preparing the voice…". If the clips cannot be made, Voice stays unavailable and the caption says so; the other sounds work as usual.

Height (overhead) speakers are not tested. The app shows "Start at a moderate volume." on screen.

## Screenshots
1 to 10, at 1920x1080 or 3840x2160, no transparency, taken from a real Apple TV:

    xcrun devicectl device capture screenshot --device <name> --destination shot.png
