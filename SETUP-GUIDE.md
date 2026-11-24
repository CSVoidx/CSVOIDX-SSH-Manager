# CSVOIDX SSH Manager v1.0.0
## Manual Setup Guide

### 1. Requirements
- Ubuntu 24.04 VPS
- Root access
- Your own domain
- GitHub repository access

### 2. Domain Configuration
Open your DNS provider dashboard.

Create an A record:
- Type: A
- Name: Your preferred subdomain
- Value: Your VPS public IPv4 address

Enter your domain when the installer requests it.

### 3. SSH Service
Check SSH service status:

    systemctl status ssh --no-pager

### 4. Nginx
For standard website hosting:

    apt update
    apt install nginx -y
    nginx -t
    systemctl enable --now nginx

### 5. SSL/TLS
Use a valid certificate for your own domain.
Official documentation:
https://certbot.eff.org/

### 6. Domain Verification

    cat /etc/csvoidx/domain.conf

### 7. Open CSVOIDX Manager

    csvoidx-admin

### 8. Service Monitoring
- Option 12: Protocol Status
- Option 21: WebSocket Status
- Option 23: HTTP Proxy Status

Missing services are not automatically installed.

### 9. Security
- Use strong passwords or SSH keys.
- Keep Ubuntu packages updated.
- Back up configuration files.

Developed by CSVoidx
