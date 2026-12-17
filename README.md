![logo](https://raw.githubusercontent.com/D-Shwagginz/doo-cr/master/logo/doo-cr.png)

A DOOM source port written in [Crystal Lang](https://crystal-lang.org/) based on [PureDoom](https://github.com/Daivuk/PureDOOM) and [LinuxDoom](https://github.com/id-Software/DOOM)

Download Here!<br>
<sup>After clicking on your OS's link, click on the top most
action with the green checkmark, then scroll down and click on the name of the artifact to download!</sup><br>
[![Windows Artifact](https://github.com/D-Shwagginz/doo-cr/actions/workflows/windows-artifact.yml/badge.svg)](https://github.com/D-Shwagginz/doo-cr/actions/workflows/windows-artifact.yml)<br>
[![Macos Artifact](https://github.com/D-Shwagginz/doo-cr/actions/workflows/macos-artifact.yml/badge.svg)](https://github.com/D-Shwagginz/doo-cr/actions/workflows/macos-artifact.yml)<br>
[![Ubuntu Artifact](https://github.com/D-Shwagginz/doo-cr/actions/workflows/ubuntu-artifact.yml/badge.svg)](https://github.com/D-Shwagginz/doo-cr/actions/workflows/ubuntu-artifact.yml)

Demo Tests<br>
[![Windows Demos](https://github.com/D-Shwagginz/doo-cr/actions/workflows/windows.yml/badge.svg)](https://github.com/D-Shwagginz/doo-cr/actions/workflows/windows.yml)<br>
[![Ubuntu Demos](https://github.com/D-Shwagginz/doo-cr/actions/workflows/ubuntu.yml/badge.svg)](https://github.com/D-Shwagginz/doo-cr/actions/workflows/ubuntu.yml)<br>
[![Macos Demos](https://github.com/D-Shwagginz/doo-cr/actions/workflows/macos.yml/badge.svg)](https://github.com/D-Shwagginz/doo-cr/actions/workflows/macos.yml)

## Features

- Full DOOM, DOOM II, and Final Doom compatibility
- Working networked multiplayer with a rendezvous server implementation
- Frontend GUI launcher <sup>Thanks [CrymbleUI](https://github.com/wolfgang371/crymbleui)</sup>
- Extra in-game settings
- Bug fixes and little additions <sup>[ask me about them!](mailto:devin@shwaggi.nz)</sup>
- A handful of limits removed
- .MIDI and .MUS music support
- Command line args (see below)
- A scary look into what very unsafe low level Crystal code looks like!
- Somewhat compatible demo playback
- Runtime calculated finesine, finetangent, and tantoangle data tables <br>&ensp;(Remove -DPRECOMPUTED in makefile)
- Smooth midi panning <sup>Thanks [ADLMIDI](https://github.com/Wohlstand/libADLMIDI)!</sup>
- DeHackEd and BEX support
- Multiple sprite and flat section support
- Custom Mod API for use in Crystal

## Usage
Running doo-cr will boot up a gui to help you configure doo-cr to your liking.

By default it will use an autodetected .wad file and will place the config file in the current directory.
On MacOS, it will use `~/Library/Application Support/doo-cr`.

You can also use command line arguments paired with `-nolaunch` to skip the gui launcher

To specify a wad file use `-iwad`, or if wanting to load a patch wad file as an iwad, like Chex Quest for example, use `-fwad` (force wad)

Use the `-h`/`-help` arg to print all useful command line arguments

## How to build
Use a unix shell with make installed, on Windows I use msys2 with UCRT64, and run `make`.
The makefile for Windows and Linux should auto install all prerequisites but for MacOS
you will need to install Crystal manually using homebrew:
```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew update
brew install crystal
```

## Status as a Source Port
This source port will not try to reinvent the wheel.<br>It will not try to be super advanced like GZDoom, ZDoom, etc. <br>It will not try to be 100% demo compatible like DSDA Doom. <br>This is just my source port for me to make Doom whatever I'd like in my favorite language.

If nothing else this project serves as proof that Crystal can be programmed as a low level procedural language for game development, as well as a sign that porting libraries over into Pure Crystal is simply a matter of time and effort given my idea of two-way-bindings that I used with PureDoom to create this project in the first place.

## Development

doo-cr utilized something I call two-way-bindings. I take a function in [PureDoom](https://github.com/Daivuk/PureDOOM), bind it into lib.cr,
rewrite it in Crystal as a [fun](https://crystal-lang.org/reference/1.21/syntax_and_semantics/c_bindings/fun.html) at the top level <sup>Not in a [lib](https://crystal-lang.org/reference/1.21/syntax_and_semantics/c_bindings/lib.html)</sup>, and then turn the C function into an extern declaration.

Because of this, I was able to test each function I rewrote as I rewrote them. The downside is that the code is all very C-typed. It is in Crystal though!

The only C usage is bindings to [Raylib](https://github.com/sol-vin/raylib-cr) and [libADLMIDI](https://github.com/Wohlstand/libADLMIDI) <sup>rewriting those would be a completely seperate project</sup>

This code is extremely [unsafe](https://crystal-lang.org/reference/1.21/syntax_and_semantics/unsafe.html) due to its current C-typed nature.

## AI Transparency
The only thing AI has been used for in this project is mass converting the C variable declarations from C into Crystal. The file that contains this code can be found [here](https://github.com/D-Shwagginz/doo-cr/blob/master/src/doo-cr/lib_doocr.cr).

AI was not used for any other aspect of this project.

## Plans
- Hardware OpenGL rendering
- By extension, shader effects
- Crystalized code (Not a null pointer in sight)
- Crystal test specs
- No calls into a `lib`
- Whatever I want
- Comments to help make Doom's source easier to read
- Reorganization and renaming of functions, ditto

## Contributing

1. Fork it (<https://github.com/d-shwagginz/doo-cr/fork>)
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Commit your changes (`git commit -am 'Add some feature'`)
4. Push to the branch (`git push origin my-new-feature`)
5. Create a new Pull Request

## Contributors

- [D. Shwagginz](https://github.com/d-shwagginz) - creator and maintainer

### Special thanks and credits
- [Ian Rash](https://github.com/sol-vin) for [raylib-cr](https://github.com/sol-vin/raylib-cr) and teaching me how to code!
- [Daivuk](https://github.com/Daivuk) for [PureDoom](https://github.com/Daivuk/PureDOOM)
- [Wohlstand](https://github.com/Wohlstand) for [libADLMIDI](https://github.com/Wohlstand/libADLMIDI)
- [raysan5](https://github.com/raysan5) for [raylib](https://github.com/raysan5/raylib)
- [wolfgang371](https://github.com/wolfgang371) for [CrymbleUI](https://github.com/wolfgang371/crymbleui)
