"""Original counterline for the search, and a single exertion breath."""
import numpy as np
import shift as s
from night import BASS


def listen():
    layer = np.zeros((s.SIZE, 2))
    for i, root in enumerate(BASS):
        beat = 4 * i
        direction = 1 if i % 4 < 2 else -1
        if i % 2 == 0:
            s.place(layer, beat, "bow", root + 12, 5.5, .26, -.33 * direction)
        for j, time in enumerate([.125, .875, 1.375, 3.25]):
            # Leave the fourth beat empty until a second pair of hands answers.
            if j == 3 and i % 4 != 3:
                continue
            note = root + [31, 26, 24, 25][j]
            s.place(layer, beat + time, "glass", note, 2.3, .13 - j*.018, direction * .54)
            s.place(layer, beat + time, "strike", note-24, .32, .095, -.23)
        if i % 4 == 3:
            s.place(layer, beat+2.5, "felt", root+19, 3, .2, -.56*direction)
    s.encode(s.DEST / "listening.ogg", s.space(layer, .41), True)


def exertion():
    t = s.time(2.4)
    air = s.noise(t, 190, 1050)
    rasp = s.noise(t, 800, 2350)
    inhale = np.exp(-((t-.43)/.211)**2)
    exhale = np.exp(-((t-1.36)/.405)**2)
    x = air * (inhale*.72 + exhale) + rasp*(inhale*.57 + exhale*.14)
    s.sound("exertion", x*(1+.11*np.sin(37*t)+.06*np.cos(11*t)))


if __name__ == "__main__":
    listen()
    exertion()
