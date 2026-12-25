"""Forward localhost:9090 to the Cockpit socket on ws1 via the lab SSH client."""
from pathlib import Path
import socketserver
import subprocess
import threading
import shutil
import os

os.chdir(Path(__file__).resolve().parent)
ssh = ['docker', 'compose', 'exec', '-T', 'ws1', 'ssh',
       '-p', '2222', '-i', '/disk/client', '-o', 'BatchMode=yes',
       '-o', 'UserKnownHostsFile=/disk/known_hosts',
       '-o', 'StrictHostKeyChecking=yes', '-S', '/tmp/ws1-ctl']


class Proxy(socketserver.StreamRequestHandler):
    def handle(self):
        with subprocess.Popen(ssh + ['-W', '127.0.0.1:9090', 'lab@127.0.0.1'],
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              bufsize=0) as proc:
            def send():
                try:
                    while data := self.connection.recv(16384):
                        proc.stdin.write(data)
                except OSError:
                    pass
                finally:
                    proc.stdin.close()
            threading.Thread(target=send, daemon=True).start()
            try:
                shutil.copyfileobj(proc.stdout, self.wfile)
            except OSError:
                pass
            finally:
                proc.terminate()


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


if __name__ == '__main__':
    with Server(('127.0.0.1', 9090), Proxy) as server:
        subprocess.run(ssh + ['-fNM', '-o', 'ControlPersist=120',
                              'lab@127.0.0.1'], check=True)
        print('Cockpit ws1 -> https://127.0.0.1:9090   Ctrl+C to stop', flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            subprocess.run(ssh + ['-O', 'exit', 'lab@127.0.0.1'])
