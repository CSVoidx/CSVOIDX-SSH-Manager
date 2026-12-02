<div align="center">

# ⚡ CSVOIDX SSH Manager

### Premium Edition

**A one-command SSH user and port manager for Ubuntu VPS servers**

[![Telegram](https://img.shields.io/badge/Telegram-CSVOIDX__Labs-26A5E4?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/CSVOIDX_Labs)

![Ubuntu](https://img.shields.io/badge/Ubuntu-24.04-E95420?logo=ubuntu&logoColor=white)
![Shell](https://img.shields.io/badge/Shell-Bash-4EAA25?logo=gnubash&logoColor=white)
![Python](https://img.shields.io/badge/Python-3-3776AB?logo=python&logoColor=white)
![Status](https://img.shields.io/badge/Status-Beta-yellow)

</div>

---

## 🚀 Quick Install

Run this command as **root**:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CSVoidx/CSVOIDX-SSH-Manager/main/install.sh)
```

Enter your domain when asked. After installation, open the menu with:

```bash
csvoidx
```

## ✨ Features

| Category | What you can do |
|---|---|
| 👤 **User Management** | Create, delete, edit, renew, lock and unlock SSH users |
| ⏳ **Account Expiry** | Set validity in days and clean up expired users |
| 📋 **Client Details** | List managed users and show connection details |
| 🔌 **Extra SSH Port** | Add or remove an extra SSH port such as `8080` |
| 🌐 **Proxy Ports** | Add any custom port, or activate Cloudflare ports in one step |
| 🔒 **TLS Support** | TLS proxy ports with a self-signed certificate |
| 📊 **Bandwidth Control** | Per-user GB limit with live **used / left / online** view. Users are **disabled automatically** when the limit is reached |
| 🔗 **Usage Link** | Every user gets a private link showing **used / left / online devices / expiry**, no login needed |
| 🕸️ **WebSocket** | SSH over WebSocket on port `2052`, path `/ssh` |

> ℹ️ Usage counts upload + download through SSH (1 GB = 1024 MB). It is checked every 5 seconds by the `csvoidx-accounting` service.

## 📦 Requirements

- A fresh **Ubuntu 24.04** VPS
- **Root** access
- A **domain** with an A record pointing to your VPS IP
- Required ports opened in your VPS provider's firewall

## 🧭 Menu Guide

| Option | Function |
|:---:|---|
| `1` | Create SSH User |
| `2` | Delete SSH User |
| `3` | Renew SSH User |
| `4` / `5` | Lock / Unlock SSH User |
| `6` | Edit User Details |
| `7` | List Managed Users |
| `8` | Generate Client Config |
| `10` | Bandwidth: limit, used, left, online users |
| `12` | Protocol Manager |
| `20` | Cleanup Expired Users |
| `21` | WebSocket Manager |
| `22` | SSH Tunnel Manager |

> 🛠️ Other menu options are still under development.

## 🔌 Port Setup

### 1. Extra SSH Port

`12` → `7` → `1` → press **Enter** for `8080`

> Add your SSH port **before** activating the proxy ports.

### 2. Proxy Ports

`12` → `6`

| Option | Ports |
|:---:|---|
| `1` | Any custom port |
| `4` | **Cloudflare HTTP:** 80, 8080, 8880, 2052, 2082, 2086, 2095 |
| `5` | **Cloudflare HTTPS (TLS):** 443, 2053, 2083, 2087, 2096, 8443 |

> Port `2052` is used by the WebSocket path. The menu asks before reassigning it.

## 📱 HTTP Injector Setup

| Field | Value |
|---|---|
| SSH Host | Your domain |
| SSH Port | `8080` (or your server's SSH port) |
| Username / Password | The account created with menu `1` |
| Proxy Host | Your domain |
| Proxy Port | An activated proxy port |

**Sample payload**

```text
GET / HTTP/1.1[crlf]Host: [host][crlf]Upgrade: websocket[crlf][crlf]
```

- **HTTP ports:** use payload mode
- **TLS ports:** use SSL + payload mode

## ☁️ Cloudflare Notes

- Direct SSH needs **DNS only** (grey cloud).
- With the proxy enabled (orange cloud), connect through a proxy port with a payload.
- For TLS ports, set the SSL/TLS mode to **Full** (not Full strict).

## 🔄 Update

Run the install command again. Your saved domain and users are kept.

## 💬 Community & Support

Join our Telegram channel for updates, guides and support:

<div align="center">

### 👉 [t.me/CSVOIDX_Labs](https://t.me/CSVOIDX_Labs) 👈

</div>

## ⚠️ Disclaimer

This project is in **beta**. Use it only on servers you own or are authorised to manage, and follow your local laws and your provider's terms of service. Use at your own risk.

---

<div align="center">

**Made with ❤️ by [CSVoidx](https://github.com/CSVoidx)**

⭐ Star this repository if you find it useful!

</div>
