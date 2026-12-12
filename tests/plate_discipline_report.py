# Summarise K%, BB%, HR, AVG and pitches per PA from --log runs.
# Usage: python3 tests/plate_discipline_report.py game1.log game2.log ...
import sys,re
k=bb=hr=safe=out=pitches=0; games=0
for f in sys.argv[1:]:
    for l in open(f,errors='ignore'):
        if l.rstrip().endswith('] strikeout') or 'strikeout (foul bunt)' in l: k+=1
        elif l.rstrip().endswith('] walk'): bb+=1
        elif 'AB_RESULT HR' in l: hr+=1
        elif 'AB_RESULT SAFE' in l: safe+=1
        elif 'AB_RESULT OUT' in l: out+=1
        if '] PITCH ' in l: pitches+=1
        if 'GAME OVER' in l: games+=1
pa=k+bb+hr+safe+out
ab=pa-bb
print(f"games={games} PA={pa} K%={100*k/pa:.1f} BB%={100*bb/pa:.1f} HR={hr} AVG={(hr+safe)/max(ab,1):.3f} P/PA={pitches/pa:.2f}")
