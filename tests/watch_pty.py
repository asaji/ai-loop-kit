"""Runs `loop watch` in a pseudo-terminal: it must draw more than one frame,
exit on SIGTERM, restore the screen and remove its pid file.
Usage: watch_pty.py <loop> <project>"""
import os, pty, select, signal, sys, time

loop, project = sys.argv[1:]
pid, fd = pty.fork()
if pid == 0:
    os.execv(loop, [loop, 'watch', project])
out = b''
sent = False
end = time.time() + 15
while time.time() < end:
    if select.select([fd], [], [], 0.2)[0]:
        try:
            data = os.read(fd, 65536)
        except OSError:
            break
        if not data:
            break
        out += data
    if not sent and out.count(b'\x1b[H') >= 3:
        os.kill(pid, signal.SIGTERM)
        sent = True
else:
    os.kill(pid, signal.SIGKILL)
    sys.exit('still running')
_, status = os.waitpid(pid, 0)
ok = (sent and status == 0 and b'ORCHESTRATOR' in out and out.rstrip().endswith(b'\x1b[?25h\x1b[?1049l')
      and not os.path.exists(os.path.join(project, '.loop/tmp/watch.pid')))
sys.exit(0 if ok else f'status {status}, tail {out[-80:]!r}')
