# Puts the pictures of look.mjs onto one sheet, and says where the page after stopping differs from the page before.   python3 -I sheet.py FOLDER NAME
import subprocess, sys, glob, struct
d, name = sys.argv[1:3]
def raw(p):
    b = open(p, 'rb').read(24); w, h = struct.unpack('>II', b[16:24])
    return w, h, subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True).stdout
for k, s in (('desk', 720), ('phone', 390)):
    f = sorted(glob.glob(f'{d}/{name}-{k}-[0-9].png'))
    if not f: continue
    a = []
    for x in f: a += ['-i', x]
    fc = ''.join(f'[{i}:v]scale={s}:-1[a{i}];' for i in range(len(f)))
    n = len(f)
    if k == 'desk':
        pos = '|'.join(f'{(i % 2) * s}_{(i // 2) * 450}' for i in range(n)); fc += ''.join(f'[a{i}]' for i in range(n)) + (f'xstack=inputs={n}:layout={pos}:fill=gray' if n > 1 else 'null')
    else: fc += ''.join(f'[a{i}]' for i in range(n)) + (f'hstack=inputs={n}' if n > 1 else 'null')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *a, '-filter_complex', fc, f'{d}/sheet-{name}-{k}.png'], check=True)
    try: w, h, A = raw(f'{d}/{name}-{k}-rest.png'); _, _, B = raw(f'{d}/{name}-{k}-after.png')
    except FileNotFoundError: continue
    rows = [y for y in range(h) if A[y*w*3:(y+1)*w*3] != B[y*w*3:(y+1)*w*3]]
    if not rows: print(k, 'no difference'); continue
    xs = [x for y in rows for x in range(w) if A[(y*w+x)*3:(y*w+x)*3+3] != B[(y*w+x)*3:(y*w+x)*3+3]]
    print(k, 'differs: rows', rows[0], 'to', rows[-1], 'columns', min(xs), 'to', max(xs), 'points', len(xs))
