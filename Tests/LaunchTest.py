from pathlib import Path
import socket,os,tempfile,subprocess,hashlib

stub = Path('build/stub').resolve()
digest = hashlib.sha256(stub.read_bytes()).hexdigest()
src = Path('Sources/Authorize.applescript').read_text()
assert 'with administrator privileges with prompt' in src
src = src.split(' with administrator privileges with prompt')[0] + '\nend run'
with tempfile.TemporaryDirectory(prefix='ChargeLeaf.',dir='/private/tmp') as tmp:
    name=tmp+'/session'
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as listener:
        listener.bind(name)
        listener.listen()
        listener.settimeout(5)
        args=['/usr/bin/osascript','-e',src,Path('Sources/launch.sh').read_text(),str(stub),digest,name,str(os.getpid()),str(os.getuid())]
        subprocess.run(args,check=True,timeout=10)
        stream,_=listener.accept()
        with stream:
            stream.settimeout(4)
            for cmd,expected in [(85,0),(101,85),(0,85),(102,0),(100,0),(103,0)]:
                stream.sendall(bytes([cmd]))
                assert stream.recv(2)==bytes([0,expected])
        print('PASS • AppleScript argument transport, helper integrity and state changes without privileges')
