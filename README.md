# Surround Test

An Apple TV app for checking that every speaker in a surround setup works and is wired to the right place.

## Features

- Stereo, 5.1 and 7.1, shown as an animated room seen from above
- Select a speaker to play a sound on that channel only
- Test All Speakers (or Play/Pause on the remote) walks around the room
- Four test sounds: pink noise, chime, sonar ping, and a voice naming the speaker
- Low tone or bass drop for the subwoofer
- Crossover: tones that step down from 200 Hz to 40 Hz on any speaker (up on the subwoofer), with the frequency shown on screen, to hear where the receiver hands bass to the subwoofer
- Respects Reduce Motion

Channel order is taken from the labels the audio route reports. If the route does not label its channels, the usual HDMI order is used and the app says "standard order".

Atmos height speakers are not supported.

## Requirements

- Apple TV with tvOS 18 or later
- Xcode with the tvOS SDK (developed with Xcode 27.2)
- A receiver or soundbar with surround speakers

## Running it

1. Open `SurroundTest/SurroundTest.xcodeproj` in Xcode.
2. Under Signing & Capabilities, pick your team. To run your own copy, change the bundle identifier to one of your own.
3. Select your Apple TV as the run destination and press Run.

If the app only reports stereo, check the audio settings under Settings › Video and Audio on the Apple TV.

Start at a moderate volume.

## License

[MIT](LICENSE)
