# Current limits

- This is a functional desktop simulation. It models selected CIC HIGH interactions and uses independently drawn graphics. Exact fonts, timings, every menu, firmware revisions, region variants and hardware behavior are unverified. The time and map version shown in the menu are display fixtures.
- A limited number of submenus expose working states. Some items display a status message only. There are no maps, navigation service, account access, phone calls, speaker output or physical camera feed.
- No SH4 CPU, QNX guest, DSP, BMW binaries, Apple CarPlay or Android Auto runtime is included. This application cannot test an arbitrary repository, prove phone projection compatibility or install anything in a car.
- Test apps use a constrained JSON format. A public GitHub repository needs a compatible root file or a direct link to one. Private projects can be opened from a local folder. Native plugins and general scripts are unsupported.
- The narrow layout is for stress testing. It compresses the wide menu. The custom drawing surface has limited accessibility support. Keyboard commands cover the simulated controller. Some development controls require the pointer.
- Apple silicon is the only package target. The build is ad hoc signed. No Developer ID, notarization, Intel validation, Windows installer or Linux build is provided.
