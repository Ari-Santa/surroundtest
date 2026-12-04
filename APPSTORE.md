# App Store listing

Version 1.1 (build 5). Version 1.1 was created in App Store Connect on 2026-12-04 and the text below was saved there the same day (What's New, description, keywords, review notes). Build 5 was uploaded and selected on 2026-12-04. The screenshots were replaced the same day with the four in `screenshots/` (1-crossover-front-left, 2-subwoofer-crossover, 3-surround-left-chime, 4-front-right-voice); the 1.0 set is in `screenshots/1.0/`. Submitted for review on 2026-12-04; status "Waiting for Review". Release: automatic after approval, all users at once.

Version 1.0 (build 4): Build 3 was submitted on 2026-11-28 and removed from review on 2026-11-29. Build 4 was uploaded and selected on 2026-11-29, and the text below was saved in App Store Connect the same day. Submitted for review on 2026-11-29; approved, "Ready for Distribution" by 2026-12-04.

**Name** (30 max): Langnes Surround Test
**Subtitle** (30 max): Check your surround speakers
**Category:** Utilities
**Price:** Free, all countries and regions except China mainland
**Age rating:** 4+
**Copyright:** 2026 Mario Knutsen
**Release:** automatic after approval

**Keywords** (100 max):
5.1,7.1,subwoofer,receiver,soundbar,home theater,setup,channel,wiring,calibration,stereo,crossover

**Description**:
Is every speaker working, and is it plugged into the right place? Langnes Surround Test plays a sound on one speaker at a time so you can hear for yourself.

• Stereo, 5.1 and 7.1 setups, shown as a room around your seat
• Select a speaker, or let the app walk around the room
• Pink noise, chime, sonar, or a voice that says each speaker's name
• Low tone and bass drop for the subwoofer
• Crossover test with the frequency on screen, to hear where bass moves to the subwoofer

The speakers shown follow the audio output Apple TV reports, so the app cannot tell which speakers are physically connected. Surround testing requires a receiver or speaker system that Apple TV reports as surround. Height (overhead) speakers are not tested. Start at a moderate volume.

**What's New** (1.1):
New Crossover test. Tones step down from 200 Hz to 40 Hz on each speaker and up from 40 Hz on the subwoofer, with the frequency shown on screen, so you can hear where your receiver hands the bass to the subwoofer.

**Support URL:** https://apps.langnes.cc/support
**Marketing URL:** https://apps.langnes.cc/apps/surroundtest

**Privacy Policy URL:** https://apps.langnes.cc/privacy

**Privacy policy** (Apple TV Privacy Policy field):
Langnes Surround Test does not collect, store or share any personal data. It has no accounts, analytics, advertising or tracking, and it does not use the network. Because nothing is collected, there is nothing to retain or delete. Questions or problems? Contact the developer at https://apps.langnes.cc/support

The same text is shown in the app under Privacy (`PrivacyView.swift`). Keep the two in step.

**App Privacy answer:** Data Not Collected

**Review notes**:
No account, sign-in, purchase or network connection is needed. The app has one screen plus a Privacy screen.

How to test
1. Open the app. The room is shown from above with your seat in the middle. The line under the title shows the audio output Apple TV reports, for example "Stereo · 2 channels" or "5.1 · 6 channels".
2. Select a speaker to play the chosen sound on that channel only. Select it again to stop.
3. Press Play/Pause on the remote, or select Test All Speakers, to play each available speaker in turn, 2 seconds each (14 seconds with Crossover). Press it again to stop.
4. Noise, Chime, Sonar, Voice and Crossover at the bottom choose the sound. The subwoofer plays a low tone or a bass drop instead, or rising tones with Crossover.
5. Select Privacy at the bottom right to read the privacy policy and the support contact inside the app. Back closes it.

On a stereo-only setup
With a TV or stereo output, Apple TV reports 2 channels. Front Left and Front Right work, the other six speakers are dimmed and cannot be selected, and the caption reads "Only stereo is available. For surround, check Settings › Video and Audio on your Apple TV." This is the expected behaviour, not an error: the app only offers the channels Apple TV reports, so it cannot play a surround channel on a stereo output.

Hardware needed for 5.1 and 7.1
An Apple TV connected by HDMI to an AV receiver or soundbar that Apple TV reports as 5.1 or 7.1. All eight speakers are then enabled (six for 5.1).

Voice
Voice says the name of each speaker, for example "Front Left". The clips are made on the device with the system speech synthesizer when the app opens, which can take up to about 20 seconds. Until they are ready the Voice button is dimmed, shows an hourglass and cannot be selected, and the caption reads "Preparing the voice…". If the clips cannot be made, Voice stays unavailable and the caption says so; the other sounds work as usual.

Crossover
With Crossover chosen, a speaker plays two-second tones stepping down from 200 Hz to 40 Hz, and the subwoofer plays the same tones stepping up from 40 Hz. The frequency playing is shown next to the speaker's name, with every step listed underneath. It is a listening test: on a receiver with bass management, the low tones move from the speaker to the subwoofer near the receiver's crossover setting.

Height (overhead) speakers are not tested. The app shows "Start at a moderate volume." on screen.

## Screenshots
1 to 10, at 1920x1080 or 3840x2160, no transparency, taken from a real Apple TV:

    xcrun devicectl device capture screenshot --device <name> --destination shot.png
