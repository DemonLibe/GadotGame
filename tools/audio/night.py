"""Nine cues for the menu and eight shifts. Uses the instruments in shift.py."""
import argparse
import subprocess
from pathlib import Path
import numpy as np
import shift as s

# 80 bpm, sixteen-bar harmony shared with the two live danger and ambience stems.
BASS = [38,38,34,34,31,31,33,33,38,38,39,39,34,33,38,38]
PIECES = [
    ("Четвёртый стук", "felt", [74,69,65,64,62,69,70,65], [.5,1,2.125,5], 0),
    ("Пролетарская", "glass", [62,65,69,76,74,72,65,69], [0,2.5,4,7], 1),
    ("Мой голос", "bow", [57,58,65,64,62,57,51,50], [0,3,6,9], 2),
    ("Правый путь", "felt", [74,77,76,69,70,65,64,62], [1,1.75,3,4.5], 3),
    ("Жетон", "glass", [65,62,61,57,58,53,52,55], [0,1.5,5.5,9], 4),
    ("Не отвечай", "bow", [50,57,58,61,62,65,63,57], [.5,2,4,6], 5),
    ("Свет на кухне", "felt", [69,74,77,76,74,70,69,65], [0,2,3.5,6], 6),
    ("Домашняя", "glass", [69,65,62,61,50,53,57,62], [.5,1,2.125,5], 7),
    ("Лишний", "felt", [62,63,58,57,53,57,58,62], [1,2.75,4,7.5], 8),
]


def compose(index):
    title, lead, notes, accents, scene = PIECES[index]
    bars = 48 if index == 0 else 32
    s.SIZE = int(bars * 4 * s.BEAT * s.SR)
    score = np.zeros((s.SIZE,2))
    add = lambda *a: s.place(score,*a)
    for bar in range(bars):
        root = BASS[bar%16]
        start = bar*4
        second = bar >= 16
        if bar%2 == 0:
            instrument = "felt" if index in [0,2,4,6] else "bow"
            add(start,instrument,root+12,5.6,.24,-.31)
            if second or bar%4 == 0:
                add(start+1.5,"bow",root+7,5.4,.109,.33)
        if bar%4 == 0:
            motif = notes[:4] if bar%8==0 else notes[4:]
            if bar in [20,28,40]:
                motif = motif[::-1]
            for j,n in enumerate(motif):
                t = start+accents[j]
                add(t,lead,n,4.6 if lead=="bow" else 4.1,.42-.043*j,.19)
                if j == 3 or second:
                    add(t+.15,"glass",n+12,3,.064,-.43)
            if bar%8==4:
                add(start+11.5,"felt",motif[-1]-12,4,.32,-.28)
        if scene in [3,5,8] and bar%8 != 7:
            for j in [0,1.5,2.25,3.5]:
                add(start+j,"pulse" if j==0 else "strike",root+(0 if j==0 else 19),.5,
                    .34 if j==0 else .084, .45 if j>2 else -.44)
        if scene in [1,4,7] and bar%2==1:
            for j in range(3):
                add(start+j*.73,"glass",root+24+[0,7,12][j],2.65,.115-.028*j,.55-j*.39)
        if scene==2 and bar%4 in [1,2]:
            add(start+1.35,"bow",root+25,3.2,.133,.53)
        if scene==6 and second:
            for j,n in enumerate([12,19,24,19]):
                add(start+j,"felt",root+n,2.1,.15,.23)
        if bar in [14,30,46]:
            for j,gap in enumerate([0,.5,1.625,4.5]):
                add(start+gap,"strike",50 if j<3 else 62,.65,.16 if j<3 else .25, .6 if j<3 else -.6)
    return s.space(score, .31+index*.034)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--album", type=Path)
    args = parser.parse_args()
    s.DEST.mkdir(exist_ok=True,parents=True)
    for i, piece in enumerate(PIECES):
        audio = compose(i)
        output = s.DEST/f"night{i}.ogg"
        s.encode(output,audio,True)
        if args.album:
            args.album.mkdir(exist_ok=True,parents=True)
            length = len(audio)/s.SR
            subprocess.run(["ffmpeg","-v","error","-y","-i",str(output),
                            "-af",f"afade=in:d=0.8,afade=out:st={length-4}:d=4",
                            "-c:a","libmp3lame","-b:a","192k","-metadata",f"title={piece[0]}",
                            "-metadata",f"track={i+1}","-metadata","album=Hope Light · Смена 08",
                            str(args.album/f"{i+1:02d} - {piece[0]}.mp3")],check=True)
        print(i, piece[0], len(audio)/s.SR, flush=True)


if __name__ == "__main__":
    main()
