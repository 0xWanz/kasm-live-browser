#!/usr/bin/env python3
# fwd.py — TCP forwarder sederhana: listen HP, forward semua koneksi ke CP.
# Dipakai untuk mengekspos Chrome DevTools (9222, bind localhost) sebagai 9223
# yang bisa diakses agent dari luar container.
import socket, threading, select, sys, time

HP, CP = int(sys.argv[1]), int(sys.argv[2])

def pipe(a, b):
    try:
        while True:
            r, _, _ = select.select([a, b], [], [])
            for s in r:
                d = s.recv(65536)
                if not d:
                    return
                (b if s is a else a).sendall(d)
    finally:
        a.close(); b.close()

def dial():
    for fam, addr in [(socket.AF_INET6, ('::1', CP)), (socket.AF_INET, ('127.0.0.1', CP))]:
        u = None
        try:
            u = socket.socket(fam, socket.SOCK_STREAM)
            u.settimeout(3); u.connect(addr); u.settimeout(None)
            return u
        except OSError:
            if u:
                try: u.close()
                except OSError: pass
    return None

for attempt in range(30):
    try:
        srv = socket.socket()
        srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        srv.bind(('0.0.0.0', HP)); srv.listen(64); break
    except OSError as e:
        print(time.ctime(), 'bind fail', HP, e, file=sys.stderr); time.sleep(1)
else:
    sys.exit(1)

print(time.ctime(), 'listening', HP, '->', CP, file=sys.stderr)
while True:
    conn, addr = srv.accept()
    print(time.ctime(), 'conn from', addr, file=sys.stderr, flush=True)
    u = dial()
    if not u:
        conn.close(); continue
    threading.Thread(target=pipe, args=(conn, u), daemon=True).start()
