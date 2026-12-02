# Sourced by race.sh: pad sequence from app start to a running Quick Race (functions pad/w from race.sh).
# DRAFT, not checked on the headset yet: timings and presses follow the upstream Linux notes
# (movies -> Press Start -> profile -> Main Menu; Main Menu a = Quick Race, a = Circuit, then defaults).
# Adjust after watching one run (screenshots <tag>-race0.png), then drop this note.
w 30; pad start:300; w 6; pad start:300; w 6; pad start:300; w 8   # movies, Press Start
pad a:200; w 8                                                    # profile load / continue
pad a:200; w 4                                                    # Main Menu: Quick Race
pad a:200; w 4                                                    # Circuit
for i in 1 2 3 4 5; do pad a:200; w 4; done                       # track, options, car, transmission
w 35; pad a:200; w 4; pad a:200; w 6                              # loading screen, race intro
