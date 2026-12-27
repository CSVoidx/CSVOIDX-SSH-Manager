<div align="center">

<img src="readme-header.svg" alt="CSVOIDX SSH Manager - Premium Edition" width="100%">

<br>

[![Telegram](https://img.shields.io/badge/Telegram-CSVOIDX__Labs-00E5FF?style=for-the-badge&logo=telegram&logoColor=white&labelColor=0B1C26)](https://t.me/CSVOIDX_Labs)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-24.04-00E676?style=for-the-badge&logo=ubuntu&logoColor=white&labelColor=0B1C26)](#-requirements)
[![Bash](https://img.shields.io/badge/Bash-Shell-00E5FF?style=for-the-badge&logo=gnubash&logoColor=white&labelColor=0B1C26)](#)
[![Python](https://img.shields.io/badge/Python-3-00E676?style=for-the-badge&logo=python&logoColor=white&labelColor=0B1C26)](#)
[![Status](https://img.shields.io/badge/Status-Beta-2979FF?style=for-the-badge&labelColor=0B1C26)](#-disclaimer)

### A one-command SSH user, port and panel manager for Ubuntu VPS servers

[**Install**](#-quick-install) &nbsp;•&nbsp; [**Features**](#-features) &nbsp;•&nbsp; [**Screenshots**](#-screenshots) &nbsp;•&nbsp; [**Menu**](#-menu-guide) &nbsp;•&nbsp; [**Backup**](#-backup--restore) &nbsp;•&nbsp; [**Support**](#-community--support)

<img src="divider.svg" alt="" width="100%">

</div>

## 🚀 Quick Install

Run this as **root** on a fresh Ubuntu 24.04 VPS:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CSVoidx/CSVOIDX-SSH-Manager/main/install.sh)
```

> [!TIP]
> Press the copy button at the top right of the box, paste it into your VPS terminal and hit **Enter**.

| Step | What to do |
|:---:|---|
| **1** | Paste the command above and press **Enter** |
| **2** | Enter your domain when asked (or get a free one later with menu `15`) |
| **3** | Open the menu any time with `csvoidx` |

```bash
csvoidx
```

<div align="center"><img src="divider.svg" alt="" width="100%"></div>

## 🔥 Why CSVOIDX

<table>
<tr>
<td width="33%" valign="top">

### 💼 Sell with confidence
Per-user **GB limits**, **device limits** and expiry. Accounts switch off by themselves. Every customer gets a private **usage link**.

</td>
<td width="33%" valign="top">

### 🛡️ Stay protected
**Per-user torrent block** keeps your VPS safe from abuse reports. Locked, expired and over-limit users are cut off in seconds.

</td>
<td width="33%" valign="top">

### ⚙️ Run on autopilot
**Trial accounts** that delete themselves, **daily backups** to Telegram, auto-reboot and a free domain that follows your VPS.

</td>
</tr>
</table>

## ✨ Features

### 👤 Accounts

| | |
|---|---|
| 👤 **User Management** | Create, delete, edit, renew, lock and unlock SSH users |
| ⏳ **Account Expiry** | Set validity in days and clean up expired users |
| 🎁 **Trial Accounts** | One-tap trial (1h to 72h) that **deletes itself** when the time is over |
| 📦 **Bulk Create** | Make 1-200 accounts at once with random passwords and usage links, saved to a file |
| 📋 **Client Details** | List managed users and show connection details |

### 📊 Limits and protection

| | |
|---|---|
| 📊 **Bandwidth Control** | Per-user GB limit with live **used / left / online** view. Users are **disabled automatically** when the limit is reached |
| 📱 **Device Limit** | Choose how many devices each user may use at the same time (`2`, `3` ... `1000`). Extra devices are disconnected |
| 🚫 **Torrent Block** | Block torrent for **only the users you choose**. Standard or Strict mode, survives reboots |
| 🔗 **Usage Link** | Every user gets a private link showing **used / left / online devices / expiry**, no login needed |
| 📈 **Traffic Monitor** | Live download/upload speed, top users, who is online, server totals |

### 🌐 Network

| | |
|---|---|
| 🔌 **Extra SSH Port** | Add or remove an extra SSH port such as `8080` |
| 🌐 **Proxy Ports** | Add any custom port, or activate Cloudflare ports in one step |
| 🔒 **TLS Support** | TLS proxy ports with a self-signed certificate |
| 🕸️ **WebSocket** | SSH over WebSocket on port `2052`, path `/ssh` |
| 🌍 **Free Domain** | Get a free `yourname.dedyn.io` from deSEC and keep it pointed at your VPS automatically |
| 🪧 **SSH Banner** | Show your own welcome / rules text to every client before login |

### 🤖 Automation and panels

| | |
|---|---|
| 💾 **Backup & Restore** | Save all users, limits and ports in one file. If your VPS dies, install on a new one and restore. Optional password and Telegram delivery |
| 🔁 **Auto-Reboot** | Daily, weekly or every-N-hours reboot, optional backup to Telegram first |
| 🖥️ **3X-UI Panel** | Install and manage 3X-UI from the same menu, with database backup and restore |

> [!NOTE]
> Usage counts upload + download through SSH (1 GB = 1024 MB). It is checked every 5 seconds by the `csvoidx-accounting` service.

<div align="center"><img src="divider.svg" alt="" width="100%"></div>

## 📸 Screenshots

<div align="center">

<table>
<tr>
<td align="center" valign="top">
<b>Main menu</b><br><br>
<img src="menu.png" alt="Main menu" width="520">
</td>
<td align="center" valign="top">
<b>User usage page</b><br><sub>what your customers see</sub><br><br>
<img src="usage-page.png" alt="Usage page" width="280">
</td>
</tr>
</table>

</div>

### 📊 Bandwidth, online users and usage links

Menu `10` shows the limit, used, left, online connections and status of every user, with a private usage link for each.

<div align="center">
<img src="bandwidth.png" alt="User bandwidth" width="760">
</div>

### 👤 Create an account

Create a user with a GB limit and validity. The usage link is ready to send right away.

<div align="center">
<img src="create-user.png" alt="Create SSH user" width="760">
</div>

### 🌐 Ports and protocols

<div align="center">
<img src="protocol.png" alt="Protocol manager" width="420">
&nbsp;
<img src="ssh-port.png" alt="SSH port manager" width="420">
<br><br>
<img src="proxy-ports.png" alt="Proxy port manager" width="760">
</div>

### 📋 Managed users

<div align="center">
<img src="users.png" alt="Managed users" width="700">
</div>

> Screenshots show test accounts. Your domain and tokens are hidden.

## 📦 Requirements

- A fresh **Ubuntu 24.04** VPS
- **Root** access
- A **domain** with an A record pointing to your VPS IP (or use the free deSEC domain from menu `15`)
- Required ports opened in your VPS provider's firewall

<div align="center"><img src="divider.svg" alt="" width="100%"></div>

## 🧭 Menu Guide

| Option | Function | Option | Function |
|:---:|---|:---:|---|
| `1` | Create SSH User | `13` | Traffic Monitor |
| `2` | Delete SSH User | `14` | Torrent Block (per user) |
| `3` | Renew SSH User | `15` | Free Domain (deSEC) |
| `4` / `5` | Lock / Unlock SSH User | `16` | SSH Banner |
| `6` | Edit User Details | `17` | Auto-Reboot Task |
| `7` | List Managed Users | `18` | Backup |
| `8` | Generate Client Config | `19` | Restore |
| `9` | Trial Account | `20` | Cleanup Expired Users |
| `10` | Bandwidth: used, left, online | `21` | WebSocket Manager |
| `11` | Bulk Create Users | `22` | SSH Tunnel Manager |
| `12` | Protocol Manager | `23` | 3X-UI Panel |

`99` uninstalls CSVOIDX (you must type `UNINSTALL`) and `0` exits the menu.

## 🆕 More Tools

### 🎁 Trial and 📦 Bulk accounts
- **Menu `9`**: pick 1, 3, 6, 12, 24 hours (or up to 72). The account, its limits and usage link are removed automatically by a timer that checks every minute.
- **Menu `11`**: choose a prefix (`cs` gives `cs001`, `cs002` ...), how many, days, GB, device limit and torrent block. Passwords are random. The list is saved in `/root/csvoidx-bulk/` and can be sent to your Telegram bot.

### 📈 Traffic Monitor (`13`)
Live speed (press `q` to stop), top users by usage, users online now with their device limit, and server totals. It only reads data, nothing is changed.

### 🌍 Free Domain with deSEC (`15`)
1. Make a free account at [desec.io](https://desec.io/signup) and create a token in *Token Management*.
2. In menu `15` choose **Set up**, paste the token and pick a name. You get `yourname.dedyn.io` pointing at your VPS.
3. Turn on **Auto IP update** and the domain follows your VPS if its IP changes. After moving to a new VPS, run option `2` once.

### 🪧 SSH Banner (`16`)
Templates (simple, premium box, colored HTML for HTTP Injector) or your own text. The config is tested before it is enabled.

### 🔁 Auto-Reboot (`17`)
Uses a systemd timer in **server time**. Choose daily, weekly or every N hours. You can send a Telegram backup right before each reboot.

### 🖥️ 3X-UI Panel (`23`)
Runs the official [3X-UI](https://github.com/MHSanaei/3x-ui) installer for you. The menu also shows the panel URL, changes the login, controls the service, updates, uninstalls, and **backs up / restores the panel database** (optionally password protected and sent to Telegram).

> [!WARNING]
> Pick a 3X-UI panel port that CSVOIDX does not use. The menu lists the ports to avoid before it installs.

<div align="center"><img src="divider.svg" alt="" width="100%"></div>

## 🔗 Usage Link

Show it with menu `8` (client config) or menu `10` (links for all users). Send the link to your customer and they can check:

- Data used and data left, with a live progress bar
- Online devices
- Expiry date and days left
- Account status: active, limit reached, expired or locked

The link works on your Nginx port `2052`, or on your first HTTP proxy port if `2052` was reassigned. Menu `8` can regenerate a link, which stops the old one working.

## 💾 Backup & Restore

**Backup** (menu `18`) saves one file with everything your customers need:

- Users with the **same passwords**, expiry dates and lock status
- Bandwidth limits, used data, device limits and torrent blocks
- Usage links (same link keeps working if you use the same domain)
- Proxy ports and extra SSH ports

You can protect the file with a password, send it to your **Telegram** bot, or turn on a **daily auto backup** at 03:30.

**If your VPS goes down:**

| Step | What to do |
|:---:|---|
| **1** | Create a new Ubuntu 24.04 VPS and run the one-command installer |
| **2** | Open `csvoidx` and choose `19` |
| **3** | Restore from a file you uploaded to `/root`, or send the backup file to your Telegram bot and choose **Download backup from Telegram** |
| **4** | Point your domain to the new VPS IP (with deSEC: menu `15` → `2`). Everyone connects again with the same username and password |

> [!IMPORTANT]
> The backup holds password hashes. Keep it private and use a password.

## 📱 Device Limit

Menu `1` asks for a **Device Limit** when you create a user (`0` = unlimited). Change it later with menu `6` → `4`.

- A device is counted as one SSH connection, which is one phone or PC using the account.
- When a user goes over the limit, the **newest** connection is closed within 5 seconds and the older ones stay connected.
- Menu `10` and the usage page show `online / limit`, for example `2/3`.

## 🚫 Torrent Block

Torrent traffic can get a VPS suspended, so you can block it for chosen users only. Everyone else is not affected.

Menu `14`, or ask for it when creating a user, or menu `6` → `5`.

| Mode | What it does |
|---|---|
| **Standard** | Blocks BitTorrent handshakes, tracker announces, DHT and torrent DNS lookups |
| **Strict** | Standard, plus only web and DNS ports (`80 443 8080 8443 53`) are allowed. Torrent clients cannot work, but games on other ports stop too |

> [!NOTE]
> Standard cannot read fully encrypted torrent traffic. Use **Strict** for users you do not trust.

<div align="center"><img src="divider.svg" alt="" width="100%"></div>

## 🔌 Port Setup

<details>
<summary><b>1. Extra SSH Port</b></summary>

<br>

`12` → `7` → `1` → press **Enter** for `8080`

> [!NOTE]
> Add your SSH port **before** activating the proxy ports.

</details>

<details>
<summary><b>2. Proxy Ports</b></summary>

<br>

`12` → `6`

| Option | Ports |
|:---:|---|
| `1` | Any custom port |
| `4` | **Cloudflare HTTP:** 80, 8080, 8880, 2052, 2082, 2086, 2095 |
| `5` | **Cloudflare HTTPS (TLS):** 443, 2053, 2083, 2087, 2096, 8443 |

> [!NOTE]
> Port `2052` is used by the WebSocket path. The menu asks before reassigning it.

</details>

## 📱 HTTP Injector Setup

<details>
<summary><b>Show settings and sample payload</b></summary>

<br>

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

</details>

## ☁️ Cloudflare Notes

- Direct SSH needs **DNS only** (grey cloud).
- With the proxy enabled (orange cloud), connect through a proxy port with a payload.
- For TLS ports, set the SSL/TLS mode to **Full** (not Full strict).

## 🔄 Update

Run the install command again. Your saved domain and users are kept.

## 🗑️ Uninstall

Open `csvoidx` and choose `99`. SSH users and their usage data are kept unless you say yes to deleting them. 3X-UI is not removed.

## 💬 Community & Support

<div align="center">

<a href="https://t.me/CSVOIDX_Labs"><img src="https://img.shields.io/badge/JOIN%20ON%20TELEGRAM-t.me%2FCSVOIDX__Labs-00E5FF?style=for-the-badge&logo=telegram&logoColor=white&labelColor=0B1C26" alt="Join CSVOIDX Labs on Telegram"></a>

Updates, guides and support are posted in the channel.

</div>

## ⚠️ Disclaimer

This project is in **beta**. Use it only on servers you own or are authorised to manage, and follow your local laws and your provider's terms of service. Use at your own risk.

<div align="center">

<br>

<a href="https://t.me/CSVOIDX_Labs"><img src="readme-footer.svg" alt="CSVOIDX Labs" width="100%"></a>

⭐ **Star this repository if you find it useful!**

</div>
