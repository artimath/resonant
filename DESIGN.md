# Drawing while the instrument plays

Two early Mac play tests exposed an audio scheduling problem and a crash. A stream of pointer events could trigger repeated draws and starve the audio queue. The player now renders on its own serial queue. Drawing reads a snapshot and hover changes are coalesced. Run `make smoke` to exercise playback through a burst of 10,000 native events.

The rolling scope reads 128-sample buckets from a ring written in 400-sample quanta. A bucket can cross the end. The meter must wrap each sample. The offline native test checks every bucket against contiguous audio before and after the 30-second boundary.

On mobile, an active graph is insufficient evidence of audible output. The playback session request, explicit three-hit test and WebKit interruption handling let the player check routing. Browser tests can establish that the worklet advanced and that a recorded file contains audio. Only a listener can confirm their speaker produced sound.
