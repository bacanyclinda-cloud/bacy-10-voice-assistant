"""Write a synthetic colour-square atlas for the Android runtime test."""
import json
import struct
import sys
from pathlib import Path

tile = Path(sys.argv[1]).read_bytes()
roles = ('rest', 'blink', 'brow', 'serious', 'smile', 'attend', 'open', 'round', 'wide')
header = json.dumps(dict(version=1, width=64, height=64, center=32, chin=40,
                         triangles=[0, 1, 2, 0, 2, 3], lower=[0, 0, 1, 1],
                         poses=[dict(name=role, size=len(tile), xy=[0, 0, 63, 0, 63, 63, 0, 63])
                                for role in roles])).encode()
Path(sys.argv[2]).write_bytes(b'BCA1' + struct.pack('>I', len(header)) + header + tile * len(roles))
