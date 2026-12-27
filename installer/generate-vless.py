import json
import uuid
from pathlib import Path

domain = Path("/etc/csvoidx/domain.conf").read_text().strip()
client_id = str(uuid.uuid4())

config = {
    "log": {"loglevel": "warning"},
    "inbounds": [
        {
            "tag": "csvoidx-vless",
            "listen": "127.0.0.1",
            "port": 10000,
            "protocol": "vless",
            "settings": {
                "clients": [
                    {"id": client_id, "email": "csvoidx-user"}
                ],
                "decryption": "none"
            },
            "streamSettings": {
                "network": "ws",
                "security": "none",
                "wsSettings": {
                    "path": "/vless"
                }
            }
        }
    ],
    "outbounds": [
        {"protocol": "freedom", "tag": "direct"},
        {"protocol": "blackhole", "tag": "block"}
    ]
}

output = Path("/opt/csvoidx-manager/installer/vless-generated.json")
output.write_text(json.dumps(config, indent=2))

print("CSVOIDX VLESS CONFIG GENERATED")
print("Domain:", domain)
print("Config:", output)
print("UUID:", client_id)
