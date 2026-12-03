![Semplice](media/semplice.png)

# Semplice – The Digital Music Manager

Semplice is an all-in-one digital music file manager for classical music, for macOS, Linux, Windows (via WSL2) and Raspberry Pi OS. It is licensed under the GPLv2.

It lets you:

- **Rip** CDs to FLACs, checking every rip against the AccurateRip database, and rip SACDs from a suitable networked Blu-ray player
- **Tag** FLACs, either with a step-by-step automatic process or one tag at a time, following [The Axioms of Classical Music Tagging](https://bbritten.com/articles/axioms), with album art embedded in every file
- **Merge** the per-track FLACs of a composition into a single "SuperFLAC" with an embedded cuesheet, and split SuperFLACs back into per-track FLACs
- **Volume boost** FLACs, either physically or with ReplayGain tags
- **Convert** between audio formats, including SACD ISOs to FLAC
- **Analyse** a folder of FLACs as a spectrum graph, to spot fake hi-res files and damaged rips

Semplice talks of composers, compositions and performers, not albums, tracks and artists. It manages only FLACs, because classical music deserves to be heard in lossless quality.

Semplice is written in Bash, so is transparent about what it does and how it does it.

## Installation

On macOS, you need to install either the Homebrew or MacPorts package manager first, together with wget. On Linux (and Linux running under Windows), your distro's package manager is already available for use. On all platforms, installation is achieved by opening a terminal and typing:

```
cd
wget software.bbritten.com/seminst
bash seminst
```

The installer will check your system for suitability, install any necessary prerequisite software, copy down its own scripts and compiled executables and create a program launcher for you. Running it is then a matter of simply clicking on the program launcher (on the Linux Desktop; from your distro's standard Start menu, under the Multimedia or Sound & Vision sub-menus; or, on macOS, in the Finder's Applications folder).

Semplice is tested on Void, Arch, Debian, Ubuntu, Fedora and Red Hat Enterprise Linux 9 and 10 (with AlmaLinux and Rocky Linux), on macOS and on Raspberry Pi OS. Under Windows' WSL2, everything works except CD ripping, because WSL2 can't reach the CD drive.

## Quick Start

On first running the program, you should expect to:

1.  Check the configuration (Miscellaneous menu, Option 1), especially your CD drive and the folder rips are saved to

2.  Rip a CD (Ripping menu, Option 1)

3.  Tag the ripped FLACs (Tagging menu, Option 1)

Everything else, such as SuperFLACs, volume boosts and conversions, works on whichever folder of FLACs you point Semplice at with the W key.

## Full Documentation

Full documentation is available at
https://bbritten.com/softwares/semplice/semplice.
