An interactive DigitalMicrograph script for suppressing FFT edge streaks, with draggable controls for the Butterworth window radius and order, live FFT updates, and an unfiltered FFT comparison.

References and acknowledgements
This tool draws on the following contributions:
- D. R. G. Mitchell — Streak-free FFT (2019). The spatial Butterworth window and its parameter convention follow this script, which suppresses image-edge discontinuities before calculating the FFT.
- Mike Kundmann — ROI-based slider controls in DigitalMicrograph (2024). The draggable parameter controls follow the approach of using a fixed-width ROI in a line-plot display as a slider, with ROI-change events triggering updates.
This implementation combines these approaches to provide interactive window adjustment and live FFT updates, together with an unfiltered FFT comparison and the ability to keep a separate copy of the current result.
