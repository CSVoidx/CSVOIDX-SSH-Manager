#!/usr/bin/env bash
set -euo pipefail

# CSVOIDX_FINAL_FIX_V1
apt-get update
apt-get install -y python3 openssh-server iproute2 curl ca-certificates


if [[ $EUID -ne 0 ]]; then
    echo "Run as root."
    exit 1
fi

source /etc/os-release
if [[ "$ID" != ubuntu || "$VERSION_ID" != 24.04 ]]; then
    echo "Ubuntu 24.04 required."
    exit 1
fi

install -d -m 755 /opt/csvoidx-manager/modules
install -d -m 700 /var/lib/csvoidx-manager
install -d -m 700 /var/lib/csvoidx/bandwidth
touch /var/lib/csvoidx-manager/users.txt
chmod 600 /var/lib/csvoidx-manager/users.txt

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKUkVHSVNUUlk9Ii92YXIvbGliL2Nzdm9pZHgtbWFuYWdlci91c2Vycy50eHQiCgpyZWdpc3Rlcl91c2VyKCkgewogICAgbG9jYWwgdXNlcm5hbWU9IiQxIgoKICAgIFtbICIkdXNlcm5hbWUiID1+IF5bYS16X11bYS16MC05Xy1dezAsMzF9JCBdXSB8fCByZXR1cm4gMQogICAgaWQgIiR1c2VybmFtZSIgJj4vZGV2L251bGwgfHwgcmV0dXJuIDEKCiAgICBpZiAhIGdyZXAgLUZ4cSAtLSAiJHVzZXJuYW1lIiAiJFJFR0lTVFJZIjsgdGhlbgogICAgICAgIHByaW50ZiAnJXNcbicgIiR1c2VybmFtZSIgPj4gIiRSRUdJU1RSWSIKICAgIGZpCn0KCmlzX21hbmFnZWRfdXNlcigpIHsKICAgIGxvY2FsIHVzZXJuYW1lPSIkMSIKCiAgICBbWyAiJHVzZXJuYW1lIiAhPSAicm9vdCIgXV0gfHwgcmV0dXJuIDEKICAgIFtbICIkdXNlcm5hbWUiID1+IF5bYS16X11bYS16MC05Xy1dezAsMzF9JCBdXSB8fCByZXR1cm4gMQoKICAgIGdyZXAgLUZ4cSAtLSAiJHVzZXJuYW1lIiAiJFJFR0lTVFJZIgp9CgpsaXN0X21hbmFnZWRfdXNlcnMoKSB7CiAgICBlY2hvICI9PT09PSBDU1ZPSURYIE1BTkFHRUQgVVNFUlMgPT09PT0iCgogICAgaWYgW1sgISAtcyAiJFJFR0lTVFJZIiBdXTsgdGhlbgogICAgICAgIGVjaG8gIk5vIG1hbmFnZWQgdXNlcnMgZm91bmQuIgogICAgICAgIHJldHVybgogICAgZmkKCiAgICB3aGlsZSBJRlM9IHJlYWQgLXIgdXNlcm5hbWU7IGRvCiAgICAgICAgaWYgaWQgIiR1c2VybmFtZSIgJj4vZGV2L251bGw7IHRoZW4KICAgICAgICAgICAgZWNobyAiVXNlcjogJHVzZXJuYW1lIgogICAgICAgICAgICBjaGFnZSAtbCAiJHVzZXJuYW1lIiB8IGdyZXAgIkFjY291bnQgZXhwaXJlcyIKICAgICAgICAgICAgZWNobyAiLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLSIKICAgICAgICBmaQogICAgZG9uZSA8ICIkUkVHSVNUUlkiCn0K' | base64 -d > /opt/csvoidx-manager/modules/registry.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKc2V0X3NzaF9leHBpcnkoKSB7CiAgICBsb2NhbCB1c2VybmFtZT0iJDEiCiAgICBsb2NhbCBkYXlzIGV4cGlyeQoKICAgIHJlYWQgLXJwICJBY2NvdW50IHZhbGlkaXR5IChkYXlzIDEtMzY1KTogIiBkYXlzCgogICAgaWYgW1sgISAiJGRheXMiID1+IF5bMC05XXsxLDN9JCBdXTsgdGhlbgogICAgICAgIGVjaG8gIkludmFsaWQgdmFsaWRpdHkgcGVyaW9kLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBsb2NhbCBkYXlzX251bT0kKCgxMCMkZGF5cykpCgogICAgaWYgKCggZGF5c19udW0gPCAxIHx8IGRheXNfbnVtID4gMzY1ICkpOyB0aGVuCiAgICAgICAgZWNobyAiSW52YWxpZCB2YWxpZGl0eSBwZXJpb2QuIgogICAgICAgIHJldHVybiAxCiAgICBmaQoKICAgIGV4cGlyeT0kKGRhdGUgLXUgLWQgIiske2RheXNfbnVtfSBkYXlzIiArJVktJW0tJWQpCgogICAgaWYgY2hhZ2UgLUUgIiRleHBpcnkiICIkdXNlcm5hbWUiOyB0aGVuCiAgICAgICAgZWNobyAiQWNjb3VudCBleHBpcnkgc2V0IHRvOiAkZXhwaXJ5IChVVEMpIgogICAgZWxzZQogICAgICAgIGVjaG8gIkZhaWxlZCB0byBzZXQgYWNjb3VudCBleHBpcnkuIgogICAgICAgIHJldHVybiAxCiAgICBmaQp9Cg==' | base64 -d > /opt/csvoidx-manager/modules/expiry.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKY3N2b2lkeF9saXN0X3VzZXJzKCkgewogICAgbGlzdF9tYW5hZ2VkX3VzZXJzCn0K' | base64 -d > /opt/csvoidx-manager/modules/user-list.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKc291cmNlIC9vcHQvY3N2b2lkeC1tYW5hZ2VyL21vZHVsZXMvZXhwaXJ5LnNoCgpzb3VyY2UgL29wdC9jc3ZvaWR4LW1hbmFnZXIvbW9kdWxlcy9yZWdpc3RyeS5zaAoKY3JlYXRlX3NzaF91c2VyKCkgewogICAgaWYgW1sgJEVVSUQgLW5lIDAgXV07IHRoZW4KICAgICAgICBlY2hvICJSb290IGFjY2VzcyByZXF1aXJlZC4iCiAgICAgICAgcmV0dXJuIDEKICAgIGZpCgogICAgZWNobyAiPT09PT0gQ1NWT0lEWCBTU0ggQUNDT1VOVCA9PT09PSIKCiAgICBsb2NhbCB1c2VybmFtZSBwYXNzd29yZCBjb25maXJtIGRheXMgZXhwaXJ5CgogICAgcmVhZCAtcnAgIlVzZXJuYW1lOiAiIHVzZXJuYW1lCgogICAgaWYgW1sgISAiJHVzZXJuYW1lIiA9fiBeW2Etel9dW2EtejAtOV8tXXswLDMxfSQgXV07IHRoZW4KICAgICAgICBlY2hvICJJbnZhbGlkIHVzZXJuYW1lLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiBpZCAiJHVzZXJuYW1lIiAmPi9kZXYvbnVsbDsgdGhlbgogICAgICAgIGVjaG8gIlVzZXJuYW1lIGFscmVhZHkgZXhpc3RzLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICByZWFkIC1ycCAiUGFzc3dvcmQ6ICIgcGFzc3dvcmQKICAgIHJlYWQgLXJwICJDb25maXJtIFBhc3N3b3JkOiAiIGNvbmZpcm0KCiAgICBpZiBbWyAkeyNwYXNzd29yZH0gLWx0IDQgfHwgIiRwYXNzd29yZCIgIT0gIiRjb25maXJtIiBdXTsgdGhlbgogICAgICAgIGVjaG8gIlBhc3N3b3JkcyBtdXN0IG1hdGNoIGFuZCBjb250YWluIGF0IGxlYXN0IDQgY2hhcmFjdGVycy4iCiAgICAgICAgcmV0dXJuIDEKICAgIGZpCgogICAgbG9jYWwgYmFuZHdpZHRoX2diCgogICAgd2hpbGUgdHJ1ZTsgZG8KICAgICAgICByZWFkIC1ycCAiQmFuZHdpZHRoIExpbWl0IChHQiwgMCA9IFVubGltaXRlZCk6ICIgYmFuZHdpZHRoX2diCgogICAgICAgIGlmIFtbICIkYmFuZHdpZHRoX2diIiA9fiBeKDB8WzEtOV1bMC05XSopJCBdXSAmJgogICAgICAgICAgICgoICR7I2JhbmR3aWR0aF9nYn0gPD0gMTIgKSk7IHRoZW4KICAgICAgICAgICAgYnJlYWsKICAgICAgICBmaQoKICAgICAgICBlY2hvICJJbnZhbGlkIGJhbmR3aWR0aC4gRW50ZXIgYSB3aG9sZSBudW1iZXIgKDAgPSBVbmxpbWl0ZWQpLiIKICAgIGRvbmUKCiAgICBpZiAhIHVzZXJhZGQgLW0gLXMgL2Jpbi9iYXNoICIkdXNlcm5hbWUiOyB0aGVuCiAgICAgICAgZWNobyAiQWNjb3VudCBjcmVhdGlvbiBmYWlsZWQuIgogICAgICAgIHJldHVybiAxCiAgICBmaQoKICAgIGlmICEgcHJpbnRmICclczolc1xuJyAiJHVzZXJuYW1lIiAiJHBhc3N3b3JkIiB8IGNocGFzc3dkOyB0aGVuCiAgICAgICAgdXNlcmRlbCAtciAiJHVzZXJuYW1lIgogICAgICAgIGVjaG8gIlBhc3N3b3JkIHNldHVwIGZhaWxlZC4iCiAgICAgICAgcmV0dXJuIDEKICAgIGZpCgogICAgaWYgISBzZXRfc3NoX2V4cGlyeSAiJHVzZXJuYW1lIjsgdGhlbgogICAgICAgIHVzZXJkZWwgLXIgIiR1c2VybmFtZSIKICAgICAgICBlY2hvICJFeHBpcnkgc2V0dXAgZmFpbGVkLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiAhIHJlZ2lzdGVyX3VzZXIgIiR1c2VybmFtZSI7IHRoZW4KICAgICAgICBlY2hvICJSZWdpc3RyeSB1cGRhdGUgZmFpbGVkLiBNYW51YWwgcmV2aWV3IHJlcXVpcmVkLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBsb2NhbCBiYW5kd2lkdGhfZmlsZT0iL3Zhci9saWIvY3N2b2lkeC9iYW5kd2lkdGgvJHVzZXJuYW1lLmxpbWl0IgogICAgcHJpbnRmICclc1xuJyAiJGJhbmR3aWR0aF9nYiIgPiAiJGJhbmR3aWR0aF9maWxlIgogICAgY2htb2QgNjAwICIkYmFuZHdpZHRoX2ZpbGUiCgogICAgZXhwaXJ5PSQoY2hhZ2UgLWwgIiR1c2VybmFtZSIgfCBncmVwICJeQWNjb3VudCBleHBpcmVzIiB8IGN1dCAtZDogLWYyLSkKCiAgICBlY2hvCiAgICBlY2hvICI9PT09PT09PT09IENTVk9JRFggU1NIID09PT09PT09PT0iCiAgICBlY2hvICJVc2VybmFtZSA6ICR1c2VybmFtZSIKICAgIGVjaG8gIlBhc3N3b3JkIDogJHBhc3N3b3JkIgogICAgZWNobyAiUG9ydCAgICAgOiAyMiIKICAgIGVjaG8gIkV4cGlyeSAgIDogJGV4cGlyeSIKICAgIGlmIFtbICIkYmFuZHdpZHRoX2diIiA9PSAiMCIgXV07IHRoZW4KICAgICAgICBlY2hvICJCYW5kd2lkdGg6IFVOTElNSVRFRCIKICAgIGVsc2UKICAgICAgICBlY2hvICJCYW5kd2lkdGg6ICR7YmFuZHdpZHRoX2difSBHQiIKICAgIGZpCiAgICBlY2hvICJTdGF0dXMgICA6IENSRUFURUQiCiAgICBlY2hvICJBdXRoICAgICA6IFBBU1NXT1JEIgogICAgZWNobyAiPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09IgogICAgdW5zZXQgcGFzc3dvcmQgY29uZmlybQp9Cg==' | base64 -d > /opt/csvoidx-manager/modules/ssh-users.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKY3N2b2lkeF92YWxpZF91c2VyKCkgewogICAgbG9jYWwgdXNlcm5hbWU9IiQxIgoKICAgIFtbICIkdXNlcm5hbWUiID1+IF5bYS16X11bYS16MC05Xy1dezAsMzF9JCBdXSB8fCB7CiAgICAgICAgZWNobyAiSW52YWxpZCB1c2VybmFtZS4iCiAgICAgICAgcmV0dXJuIDEKICAgIH0KCiAgICBpZCAiJHVzZXJuYW1lIiAmPi9kZXYvbnVsbCB8fCB7CiAgICAgICAgZWNobyAiVXNlciBub3QgZm91bmQuIgogICAgICAgIHJldHVybiAxCiAgICB9CgogICAgbG9jYWwgdWlkCiAgICB1aWQ9JChpZCAtdSAiJHVzZXJuYW1lIikKCiAgICBpZiAoKCB1aWQgPCAxMDAwICkpIHx8IFtbICIkdXNlcm5hbWUiID09ICJub2JvZHkiIF1dOyB0aGVuCiAgICAgICAgZWNobyAiU3lzdGVtIGFjY291bnQgcHJvdGVjdGVkLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiBbWyAiJHVzZXJuYW1lIiA9PSAiJChpZCAtdW4pIiBdXTsgdGhlbgogICAgICAgIGVjaG8gIkN1cnJlbnQgYWNjb3VudCBwcm90ZWN0ZWQuIgogICAgICAgIHJldHVybiAxCiAgICBmaQoKICAgIHJldHVybiAwCn0KCmRlbGV0ZV9zc2hfdXNlcigpIHsKICAgIGxvY2FsIHVzZXJuYW1lIGNvbmZpcm0KCiAgICBlY2hvCiAgICBlY2hvICI9PT09PT09PT09IENTVk9JRFggREVMRVRFIFNTSCBVU0VSID09PT09PT09PT0iCgogICAgcmVhZCAtcnAgIkVudGVyIFNTSCBVc2VybmFtZTogIiB1c2VybmFtZQoKICAgIGNzdm9pZHhfdmFsaWRfdXNlciAiJHVzZXJuYW1lIiB8fCByZXR1cm4gMQoKICAgIGVjaG8KICAgIGVjaG8gIlVzZXJuYW1lOiAkdXNlcm5hbWUiCiAgICBlY2hvICJUaGlzIHdpbGwgcmVtb3ZlIHRoZSBTU0ggYWNjb3VudC4iCiAgICBlY2hvICJUaGUgdXNlcidzIGhvbWUgZGlyZWN0b3J5IHdpbGwgYmUgcHJlc2VydmVkLiIKICAgIGVjaG8KCiAgICByZWFkIC1ycCAiVHlwZSBERUxFVEUgdG8gY29uZmlybTogIiBjb25maXJtCgogICAgW1sgIiRjb25maXJtIiA9PSAiREVMRVRFIiBdXSB8fCB7CiAgICAgICAgZWNobyAiQ2FuY2VsbGVkLiIKICAgICAgICByZXR1cm4gMAogICAgfQoKICAgIGlmIHVzZXJkZWwgIiR1c2VybmFtZSI7IHRoZW4KICAgICAgICBybSAtZiAtLSAiL3Zhci9saWIvY3N2b2lkeC9iYW5kd2lkdGgvJHVzZXJuYW1lLmxpbWl0IgogICAgICAgIGVjaG8gIlNTSCB1c2VyIGRlbGV0ZWQgc3VjY2Vzc2Z1bGx5LiIKICAgIGVsc2UKICAgICAgICBlY2hvICJGYWlsZWQgdG8gZGVsZXRlIFNTSCB1c2VyLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKfQoKZWRpdF9zc2hfdXNlcigpIHsKICAgIGxvY2FsIHVzZXJuYW1lIGNob2ljZSBwYXNzd29yZCBjb25maXJtIGdiIGRheXMKCiAgICBlY2hvCiAgICBlY2hvICI9PT09PT09PT09IENTVk9JRFggRURJVCBTU0ggVVNFUiA9PT09PT09PT09IgoKICAgIHJlYWQgLXJwICJFbnRlciBTU0ggVXNlcm5hbWU6ICIgdXNlcm5hbWUKCiAgICBjc3ZvaWR4X3ZhbGlkX3VzZXIgIiR1c2VybmFtZSIgfHwgcmV0dXJuIDEKCiAgICB3aGlsZSB0cnVlOyBkbwogICAgICAgIGVjaG8KICAgICAgICBlY2hvICJFZGl0aW5nIHVzZXI6ICR1c2VybmFtZSIKICAgICAgICBlY2hvCiAgICAgICAgZWNobyAiWzFdIENoYW5nZSBQYXNzd29yZCIKICAgICAgICBlY2hvICJbMl0gQ2hhbmdlIEV4cGlyeSBEYXRlIgogICAgICAgIGVjaG8gIlszXSBDaGFuZ2UgQmFuZHdpZHRoIExpbWl0IgogICAgICAgIGVjaG8gIls0XSBWaWV3IFVzZXIgRGV0YWlscyIKICAgICAgICBlY2hvICJbMF0gQmFjayIKICAgICAgICBlY2hvCgogICAgICAgIHJlYWQgLXJwICJTZWxlY3Qgb3B0aW9uOiAiIGNob2ljZQoKICAgICAgICBjYXNlICIkY2hvaWNlIiBpbgogICAgICAgICAgICAxKQogICAgICAgICAgICAgICAgcmVhZCAtcnNwICJOZXcgUGFzc3dvcmQ6ICIgcGFzc3dvcmQKICAgICAgICAgICAgICAgIGVjaG8KICAgICAgICAgICAgICAgIHJlYWQgLXJzcCAiQ29uZmlybSBQYXNzd29yZDogIiBjb25maXJtCiAgICAgICAgICAgICAgICBlY2hvCgogICAgICAgICAgICAgICAgaWYgW1sgJHsjcGFzc3dvcmR9IC1sdCA4IHx8ICIkcGFzc3dvcmQiICE9ICIkY29uZmlybSIgXV07IHRoZW4KICAgICAgICAgICAgICAgICAgICBlY2hvICJQYXNzd29yZCBtdXN0IG1hdGNoIGFuZCBjb250YWluIGF0IGxlYXN0IDggY2hhcmFjdGVycy4iCiAgICAgICAgICAgICAgICBlbGlmIHByaW50ZiAnJXM6JXNcbicgIiR1c2VybmFtZSIgIiRwYXNzd29yZCIgfCBjaHBhc3N3ZDsgdGhlbgogICAgICAgICAgICAgICAgICAgIGVjaG8gIlBhc3N3b3JkIHVwZGF0ZWQgc3VjY2Vzc2Z1bGx5LiIKICAgICAgICAgICAgICAgIGVsc2UKICAgICAgICAgICAgICAgICAgICBlY2hvICJQYXNzd29yZCB1cGRhdGUgZmFpbGVkLiIKICAgICAgICAgICAgICAgIGZpCgogICAgICAgICAgICAgICAgdW5zZXQgcGFzc3dvcmQgY29uZmlybQogICAgICAgICAgICAgICAgOzsKCiAgICAgICAgICAgIDIpCiAgICAgICAgICAgICAgICByZWFkIC1ycCAiRXhwaXJ5IGRheXMgZnJvbSB0b2RheTogIiBkYXlzCgogICAgICAgICAgICAgICAgaWYgW1sgIiRkYXlzIiA9fiBeWzEtOV1bMC05XXswLDN9JCBdXTsgdGhlbgogICAgICAgICAgICAgICAgICAgIGlmIGNoYWdlIC1FICIkKGRhdGUgLWQgIiskZGF5cyBkYXlzIiArJUYpIiAiJHVzZXJuYW1lIjsgdGhlbgogICAgICAgICAgICAgICAgICAgICAgICBlY2hvICJFeHBpcnkgdXBkYXRlZCBzdWNjZXNzZnVsbHkuIgogICAgICAgICAgICAgICAgICAgIGVsc2UKICAgICAgICAgICAgICAgICAgICAgICAgZWNobyAiRXhwaXJ5IHVwZGF0ZSBmYWlsZWQuIgogICAgICAgICAgICAgICAgICAgIGZpCiAgICAgICAgICAgICAgICBlbHNlCiAgICAgICAgICAgICAgICAgICAgZWNobyAiSW52YWxpZCBudW1iZXIgb2YgZGF5cy4iCiAgICAgICAgICAgICAgICBmaQogICAgICAgICAgICAgICAgOzsKCiAgICAgICAgICAgIDMpCiAgICAgICAgICAgICAgICByZWFkIC1ycCAiTmV3IEJhbmR3aWR0aCBMaW1pdCBHQiAoMCA9IFVubGltaXRlZCk6ICIgZ2IKCiAgICAgICAgICAgICAgICBpZiBbWyAiJGdiIiA9fiBeKDB8WzEtOV1bMC05XXswLDExfSkkIF1dOyB0aGVuCiAgICAgICAgICAgICAgICAgICAgbWtkaXIgLXAgL3Zhci9saWIvY3N2b2lkeC9iYW5kd2lkdGgKICAgICAgICAgICAgICAgICAgICBwcmludGYgJyVzXG4nICIkZ2IiID4gIi92YXIvbGliL2Nzdm9pZHgvYmFuZHdpZHRoLyR1c2VybmFtZS5saW1pdCIKICAgICAgICAgICAgICAgICAgICBjaG1vZCA2MDAgIi92YXIvbGliL2Nzdm9pZHgvYmFuZHdpZHRoLyR1c2VybmFtZS5saW1pdCIKCiAgICAgICAgICAgICAgICAgICAgaWYgW1sgIiRnYiIgPT0gIjAiIF1dOyB0aGVuCiAgICAgICAgICAgICAgICAgICAgICAgIGVjaG8gIkJhbmR3aWR0aCBzZXQgdG8gVU5MSU1JVEVELiIKICAgICAgICAgICAgICAgICAgICBlbHNlCiAgICAgICAgICAgICAgICAgICAgICAgIGVjaG8gIkJhbmR3aWR0aCBsaW1pdCBzYXZlZDogJGdiIEdCIgogICAgICAgICAgICAgICAgICAgIGZpCiAgICAgICAgICAgICAgICBlbHNlCiAgICAgICAgICAgICAgICAgICAgZWNobyAiSW52YWxpZCBiYW5kd2lkdGggdmFsdWUuIgogICAgICAgICAgICAgICAgZmkKICAgICAgICAgICAgICAgIDs7CgogICAgICAgICAgICA0KQogICAgICAgICAgICAgICAgZWNobwogICAgICAgICAgICAgICAgZWNobyAiVXNlcm5hbWU6ICR1c2VybmFtZSIKICAgICAgICAgICAgICAgIGVjaG8gIlVJRDogJChpZCAtdSAiJHVzZXJuYW1lIikiCiAgICAgICAgICAgICAgICBjaGFnZSAtbCAiJHVzZXJuYW1lIiB8IGdyZXAgLUUgJ0FjY291bnQgZXhwaXJlc3xQYXNzd29yZCBleHBpcmVzJwoKICAgICAgICAgICAgICAgIGlmIFtbIC1mICIvdmFyL2xpYi9jc3ZvaWR4L2JhbmR3aWR0aC8kdXNlcm5hbWUubGltaXQiIF1dOyB0aGVuCiAgICAgICAgICAgICAgICAgICAgZ2I9JChjYXQgIi92YXIvbGliL2Nzdm9pZHgvYmFuZHdpZHRoLyR1c2VybmFtZS5saW1pdCIpCiAgICAgICAgICAgICAgICAgICAgW1sgIiRnYiIgPT0gIjAiIF1dICYmIGdiPSJVTkxJTUlURUQiIHx8IGdiPSIkZ2IgR0IiCiAgICAgICAgICAgICAgICAgICAgZWNobyAiQmFuZHdpZHRoIExpbWl0OiAkZ2IiCiAgICAgICAgICAgICAgICBlbHNlCiAgICAgICAgICAgICAgICAgICAgZWNobyAiQmFuZHdpZHRoIExpbWl0OiBOb3QgY29uZmlndXJlZCIKICAgICAgICAgICAgICAgIGZpCiAgICAgICAgICAgICAgICA7OwoKICAgICAgICAgICAgMCkgcmV0dXJuIDAgOzsKICAgICAgICAgICAgKikgZWNobyAiSW52YWxpZCBvcHRpb24uIiA7OwogICAgICAgIGVzYWMKICAgIGRvbmUKfQo=' | base64 -d > /opt/csvoidx-manager/modules/user-edit-delete.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKc2V0X3NzaF9wYXNzd29yZCgpIHsKICAgIGxvY2FsIHVzZXJuYW1lPSIkMSIKICAgIGxvY2FsIHBhc3N3b3JkIGNvbmZpcm0KCiAgICBpZiBbWyAkRVVJRCAtbmUgMCBdXTsgdGhlbgogICAgICAgIGVjaG8gIlJvb3QgYWNjZXNzIHJlcXVpcmVkLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiAhIGlkICIkdXNlcm5hbWUiICY+L2Rldi9udWxsOyB0aGVuCiAgICAgICAgZWNobyAiU1NIIHVzZXIgbm90IGZvdW5kLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICByZWFkIC1yc3AgIkVudGVyIFBhc3N3b3JkOiAiIHBhc3N3b3JkCiAgICBlY2hvCiAgICByZWFkIC1yc3AgIkNvbmZpcm0gUGFzc3dvcmQ6ICIgY29uZmlybQogICAgZWNobwoKICAgIGlmIFtbICIkcGFzc3dvcmQiICE9ICIkY29uZmlybSIgXV07IHRoZW4KICAgICAgICBlY2hvICJQYXNzd29yZHMgZG8gbm90IG1hdGNoLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiAoKCAkeyNwYXNzd29yZH0gPCAxMiApKTsgdGhlbgogICAgICAgIGVjaG8gIlBhc3N3b3JkIG11c3QgY29udGFpbiBhdCBsZWFzdCAxMiBjaGFyYWN0ZXJzLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiAhIHByaW50ZiAnJXM6JXNcbicgIiR1c2VybmFtZSIgIiRwYXNzd29yZCIgfCBjaHBhc3N3ZDsgdGhlbgogICAgICAgIGVjaG8gIlBhc3N3b3JkIHNldHVwIGZhaWxlZC4iCiAgICAgICAgcmV0dXJuIDEKICAgIGZpCgogICAgdW5zZXQgY29uZmlybQoKICAgIGVjaG8gIlBhc3N3b3JkIGNvbmZpZ3VyZWQgc3VjY2Vzc2Z1bGx5LiIKICAgIGVjaG8gIlBhc3N3b3JkOiAkcGFzc3dvcmQiCgogICAgdW5zZXQgcGFzc3dvcmQKfQo=' | base64 -d > /opt/csvoidx-manager/modules/ssh-password.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKbG9ja19zc2hfdXNlcigpIHsKICAgIGxvY2FsIGRpcj0iL3Zhci9saWIvY3N2b2lkeC9iYW5kd2lkdGgiCiAgICBsb2NhbCB1c2Vycz0oKQogICAgbG9jYWwgZmlsZSB1c2VybmFtZSBjaG9pY2UgY29uZmlybSBzdGF0dXMKCiAgICBlY2hvCiAgICBwcmludGYgJ1wwMzNbMTszNm0nCiAgICBlY2hvICLilIHilIHilIHilIHilIHilIHilIHilIEgQ1NWT0lEWCBMT0NLIFNTSCBVU0VSIOKUgeKUgeKUgeKUgeKUgeKUgeKUgeKUgSIKICAgIHByaW50ZiAnXDAzM1swbScKCiAgICBwcmludGYgIiUtNnMgJS0yMHMgJS0xMnNcbiIgIk5PLiIgIlVTRVJOQU1FIiAiU1RBVFVTIgogICAgZWNobyAi4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSA4pSAIgoKICAgIGZvciBmaWxlIGluICIkZGlyIi8qLmxpbWl0OyBkbwogICAgICAgIFtbIC1mICIkZmlsZSIgXV0gfHwgY29udGludWUKCiAgICAgICAgdXNlcm5hbWU9JChiYXNlbmFtZSAiJGZpbGUiIC5saW1pdCkKCiAgICAgICAgaWQgIiR1c2VybmFtZSIgJj4vZGV2L251bGwgfHwgY29udGludWUKCiAgICAgICAgaWYgKCggJChpZCAtdSAiJHVzZXJuYW1lIikgPCAxMDAwICkpOyB0aGVuCiAgICAgICAgICAgIGNvbnRpbnVlCiAgICAgICAgZmkKCiAgICAgICAgdXNlcnMrPSgiJHVzZXJuYW1lIikKCiAgICAgICAgaWYgcGFzc3dkIC1TICIkdXNlcm5hbWUiIHwgYXdrICd7cHJpbnQgJDJ9JyB8IGdyZXAgLXF4IEw7IHRoZW4KICAgICAgICAgICAgc3RhdHVzPSJMT0NLRUQiCiAgICAgICAgZWxzZQogICAgICAgICAgICBzdGF0dXM9IlVOTE9DS0VEIgogICAgICAgIGZpCgogICAgICAgIHByaW50ZiAiWyUtM3NdICUtMjBzICUtMTJzXG4iIFwKICAgICAgICAgICAgIiR7I3VzZXJzW0BdfSIgIiR1c2VybmFtZSIgIiRzdGF0dXMiCiAgICBkb25lCgogICAgaWYgKCggJHsjdXNlcnNbQF19ID09IDAgKSk7IHRoZW4KICAgICAgICBlY2hvICJObyBtYW5hZ2VkIFNTSCB1c2VycyBmb3VuZC4iCiAgICAgICAgcmV0dXJuCiAgICBmaQoKICAgIGVjaG8KICAgIGVjaG8gIlswXSBCYWNrIgogICAgcmVhZCAtcnAgIlNlbGVjdCBVc2VyIE51bWJlcjogIiBjaG9pY2UKCiAgICBbWyAiJGNob2ljZSIgPT0gIjAiIF1dICYmIHJldHVybiAwCgogICAgaWYgISBbWyAiJGNob2ljZSIgPX4gXlsxLTldWzAtOV0qJCBdXSB8fAogICAgICAgKCggY2hvaWNlID4gJHsjdXNlcnNbQF19ICkpOyB0aGVuCiAgICAgICAgZWNobyAiSW52YWxpZCBzZWxlY3Rpb24uIgogICAgICAgIHJldHVybiAxCiAgICBmaQoKICAgIHVzZXJuYW1lPSIke3VzZXJzWyQoKGNob2ljZS0xKSldfSIKCiAgICByZWFkIC1ycCAiTG9jayAkdXNlcm5hbWU/ICh5ZXMvbm8pOiAiIGNvbmZpcm0KCiAgICBpZiBbWyAiJGNvbmZpcm0iICE9ICJ5ZXMiIF1dOyB0aGVuCiAgICAgICAgZWNobyAiQ2FuY2VsbGVkLiIKICAgICAgICByZXR1cm4KICAgIGZpCgogICAgaWYgcGFzc3dkIC1sICIkdXNlcm5hbWUiOyB0aGVuCiAgICAgICAgcHJpbnRmICdcMDMzWzE7MzJtJwogICAgICAgIGVjaG8gIlNVQ0NFU1M6ICR1c2VybmFtZSBwYXNzd29yZCBsb2NrZWQhIgogICAgICAgIHByaW50ZiAnXDAzM1swbScKICAgIGVsc2UKICAgICAgICBlY2hvICJGYWlsZWQgdG8gbG9jayB1c2VyLiIKICAgIGZpCn0K' | base64 -d > /opt/csvoidx-manager/modules/lock-user.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKdW5sb2NrX3NzaF91c2VyKCkgewogICAgbG9jYWwgZGlyPSIvdmFyL2xpYi9jc3ZvaWR4L2JhbmR3aWR0aCIKICAgIGxvY2FsIHVzZXJzPSgpCiAgICBsb2NhbCBmaWxlIHVzZXJuYW1lIGNob2ljZSBjb25maXJtIHN0YXR1cwoKICAgIGVjaG8KICAgIHByaW50ZiAnXDAzM1sxOzM2bScKICAgIGVjaG8gIuKUgeKUgeKUgeKUgeKUgeKUgeKUgeKUgSBDU1ZPSURYIFVOTE9DSyBTU0ggVVNFUiDilIHilIHilIHilIHilIHilIHilIHilIEiCiAgICBwcmludGYgJ1wwMzNbMG0nCgogICAgcHJpbnRmICIlLTZzICUtMjBzICUtMTJzXG4iICJOTy4iICJVU0VSTkFNRSIgIlNUQVRVUyIKICAgIGVjaG8gIuKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgOKUgCIKCiAgICBmb3IgZmlsZSBpbiAiJGRpciIvKi5saW1pdDsgZG8KICAgICAgICBbWyAtZiAiJGZpbGUiIF1dIHx8IGNvbnRpbnVlCgogICAgICAgIHVzZXJuYW1lPSQoYmFzZW5hbWUgIiRmaWxlIiAubGltaXQpCgogICAgICAgIFtbICIkdXNlcm5hbWUiID1+IF5bYS16X11bYS16MC05Xy1dezAsMzF9JCBdXSB8fCBjb250aW51ZQogICAgICAgIGlkICIkdXNlcm5hbWUiICY+L2Rldi9udWxsIHx8IGNvbnRpbnVlCgogICAgICAgIGlmICgoICQoaWQgLXUgIiR1c2VybmFtZSIpIDwgMTAwMCApKTsgdGhlbgogICAgICAgICAgICBjb250aW51ZQogICAgICAgIGZpCgogICAgICAgIHVzZXJzKz0oIiR1c2VybmFtZSIpCgogICAgICAgIHN0YXR1cz0kKHBhc3N3ZCAtUyAiJHVzZXJuYW1lIiAyPi9kZXYvbnVsbCB8IGF3ayAne3ByaW50ICQyfScpCgogICAgICAgIGlmIFtbICIkc3RhdHVzIiA9PSAiTCIgXV07IHRoZW4KICAgICAgICAgICAgc3RhdHVzPSJMT0NLRUQiCiAgICAgICAgZWxpZiBbWyAiJHN0YXR1cyIgPT0gIlAiIF1dOyB0aGVuCiAgICAgICAgICAgIHN0YXR1cz0iVU5MT0NLRUQiCiAgICAgICAgZWxzZQogICAgICAgICAgICBzdGF0dXM9Ik5PIFBBU1NXT1JEIgogICAgICAgIGZpCgogICAgICAgIHByaW50ZiAiWyUtM3NdICUtMjBzICUtMTJzXG4iIFwKICAgICAgICAgICAgIiR7I3VzZXJzW0BdfSIgIiR1c2VybmFtZSIgIiRzdGF0dXMiCiAgICBkb25lCgogICAgaWYgKCggJHsjdXNlcnNbQF19ID09IDAgKSk7IHRoZW4KICAgICAgICBlY2hvICJObyBtYW5hZ2VkIFNTSCB1c2VycyBmb3VuZC4iCiAgICAgICAgcmV0dXJuIDAKICAgIGZpCgogICAgZWNobwogICAgZWNobyAiWzBdIEJhY2siCiAgICByZWFkIC1ycCAiU2VsZWN0IFVzZXIgTnVtYmVyOiAiIGNob2ljZQoKICAgIFtbICIkY2hvaWNlIiA9PSAiMCIgXV0gJiYgcmV0dXJuIDAKCiAgICBpZiAhIFtbICIkY2hvaWNlIiA9fiBeWzEtOV1bMC05XSokIF1dIHx8CiAgICAgICAoKCBjaG9pY2UgPiAkeyN1c2Vyc1tAXX0gKSk7IHRoZW4KICAgICAgICBlY2hvICJJbnZhbGlkIHNlbGVjdGlvbi4iCiAgICAgICAgcmV0dXJuIDEKICAgIGZpCgogICAgdXNlcm5hbWU9IiR7dXNlcnNbJCgoY2hvaWNlLTEpKV19IgoKICAgIHN0YXR1cz0kKHBhc3N3ZCAtUyAiJHVzZXJuYW1lIiAyPi9kZXYvbnVsbCB8IGF3ayAne3ByaW50ICQyfScpCgogICAgaWYgW1sgIiRzdGF0dXMiID09ICJQIiBdXTsgdGhlbgogICAgICAgIGVjaG8gIlVzZXIgaXMgYWxyZWFkeSB1bmxvY2tlZC4iCiAgICAgICAgcmV0dXJuIDAKICAgIGZpCgogICAgaWYgW1sgIiRzdGF0dXMiICE9ICJMIiBdXTsgdGhlbgogICAgICAgIGVjaG8gIkNhbm5vdCB1bmxvY2s6IHBhc3N3b3JkIGlzIG5vdCBjb25maWd1cmVkLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICByZWFkIC1ycCAiVW5sb2NrICR1c2VybmFtZT8gKHllcy9ubyk6ICIgY29uZmlybQoKICAgIGlmIFtbICIkY29uZmlybSIgIT0gInllcyIgXV07IHRoZW4KICAgICAgICBlY2hvICJDYW5jZWxsZWQuIgogICAgICAgIHJldHVybiAwCiAgICBmaQoKICAgIGlmIHBhc3N3ZCAtdSAiJHVzZXJuYW1lIjsgdGhlbgogICAgICAgIHByaW50ZiAnXDAzM1sxOzMybScKICAgICAgICBlY2hvICJTVUNDRVNTOiAkdXNlcm5hbWUgcGFzc3dvcmQgdW5sb2NrZWQhIgogICAgICAgIHByaW50ZiAnXDAzM1swbScKICAgIGVsc2UKICAgICAgICBlY2hvICJGYWlsZWQgdG8gdW5sb2NrIHVzZXIuIgogICAgICAgIHJldHVybiAxCiAgICBmaQp9Cg==' | base64 -d > /opt/csvoidx-manager/modules/unlock-user.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKc291cmNlIC9vcHQvY3N2b2lkeC1tYW5hZ2VyL21vZHVsZXMvcmVnaXN0cnkuc2gKCnJlbmV3X3NzaF91c2VyKCkgewogICAgbG9jYWwgdXNlcm5hbWUgZGF5cyBleHBpcnkKCiAgICBlY2hvICI9PT09PSBDU1ZPSURYIFNTSCBVU0VSIFJFTkVXQUwgPT09PT0iCiAgICByZWFkIC1ycCAiRW50ZXIgdXNlcm5hbWU6ICIgdXNlcm5hbWUKCiAgICBpZiBbWyAhICIkdXNlcm5hbWUiID1+IF5bYS16X11bYS16MC05Xy1dezAsMzF9JCBdXTsgdGhlbgogICAgICAgIGVjaG8gIkludmFsaWQgdXNlcm5hbWUuIgogICAgICAgIHJldHVybiAxCiAgICBmaQoKICAgIGlmICEgaWQgIiR1c2VybmFtZSIgJj4vZGV2L251bGw7IHRoZW4KICAgICAgICBlY2hvICJVc2VyIGRvZXMgbm90IGV4aXN0LiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiBbWyAiJHVzZXJuYW1lIiA9PSAicm9vdCIgfHwgIiR1c2VybmFtZSIgPT0gImNzdm9pZHgiIF1dOyB0aGVuCiAgICAgICAgZWNobyAiUHJvdGVjdGVkIHN5c3RlbSBhY2NvdW50LiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBpZiAhIGlzX21hbmFnZWRfdXNlciAiJHVzZXJuYW1lIjsgdGhlbgogICAgICAgIGVjaG8gIkFjY2VzcyBkZW5pZWQ6IE5vdCBhIENTVk9JRFggbWFuYWdlZCB1c2VyLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICByZWFkIC1ycCAiTmV3IHZhbGlkaXR5IChkYXlzIDEtMzY1KTogIiBkYXlzCgogICAgaWYgW1sgISAiJGRheXMiID1+IF5bMC05XXsxLDN9JCBdXTsgdGhlbgogICAgICAgIGVjaG8gIkludmFsaWQgdmFsaWRpdHkgcGVyaW9kLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBkYXlzPSQoKDEwIyRkYXlzKSkKCiAgICBpZiAoKCBkYXlzIDwgMSB8fCBkYXlzID4gMzY1ICkpOyB0aGVuCiAgICAgICAgZWNobyAiVmFsaWRpdHkgbXVzdCBiZSBiZXR3ZWVuIDEgYW5kIDM2NSBkYXlzLiIKICAgICAgICByZXR1cm4gMQogICAgZmkKCiAgICBleHBpcnk9JChkYXRlIC11IC1kICIrJHtkYXlzfSBkYXlzIiArJVktJW0tJWQpIHx8IHJldHVybiAxCgogICAgZWNobyAiVXNlcm5hbWU6ICR1c2VybmFtZSIKICAgIGVjaG8gIk5ldyBleHBpcnk6ICRleHBpcnkgKFVUQykiCgogICAgcmVhZCAtcnAgIkNvbmZpcm0gcmVuZXdhbD8gKHllcy9ubyk6ICIgY29uZmlybQogICAgW1sgIiRjb25maXJtIiA9PSAieWVzIiBdXSB8fCByZXR1cm4gMAoKICAgIGlmIGNoYWdlIC1FICIkZXhwaXJ5IiAiJHVzZXJuYW1lIjsgdGhlbgogICAgICAgIGVjaG8gIlNTSCBhY2NvdW50IHJlbmV3ZWQgc3VjY2Vzc2Z1bGx5LiIKICAgIGVsc2UKICAgICAgICBlY2hvICJSZW5ld2FsIGZhaWxlZC4iCiAgICAgICAgcmV0dXJuIDEKICAgIGZpCn0K' | base64 -d > /opt/csvoidx-manager/modules/renew-user.sh

printf '%s' 'IyEvdXNyL2Jpbi9lbnYgYmFzaAoKdmlld191c2VyX2JhbmR3aWR0aCgpIHsKICAgIGxvY2FsIGRpcj0iL3Zhci9saWIvY3N2b2lkeC9iYW5kd2lkdGgiCiAgICBsb2NhbCBmaWxlIHVzZXJuYW1lIGxpbWl0CgogICAgZWNobwogICAgcHJpbnRmICdcMDMzWzE7MzZtJwogICAgZWNobyAiPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PSIKICAgIGVjaG8gIiAgICAgICAgICBDU1ZPSURYIFVTRVIgQkFORFdJRFRIIgogICAgZWNobyAiPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PSIKICAgIHByaW50ZiAnXDAzM1swbScKCiAgICBwcmludGYgIiUtMjBzICUtMThzXG4iICJVU0VSTkFNRSIgIkJBTkRXSURUSCBMSU1JVCIKICAgIGVjaG8gIi0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0iCgogICAgaWYgW1sgISAtZCAiJGRpciIgXV07IHRoZW4KICAgICAgICBlY2hvICJObyBiYW5kd2lkdGggcmVjb3JkcyBmb3VuZC4iCiAgICAgICAgcmV0dXJuCiAgICBmaQoKICAgIGxvY2FsIGZvdW5kPTAKCiAgICBmb3IgZmlsZSBpbiAiJGRpciIvKi5saW1pdDsgZG8KICAgICAgICBbWyAtZiAiJGZpbGUiIF1dIHx8IGNvbnRpbnVlCgogICAgICAgIHVzZXJuYW1lPSQoYmFzZW5hbWUgIiRmaWxlIiAubGltaXQpCiAgICAgICAgbGltaXQ9JChjYXQgIiRmaWxlIikKCiAgICAgICAgaWYgW1sgIiRsaW1pdCIgPT0gIjAiIF1dOyB0aGVuCiAgICAgICAgICAgIGxpbWl0PSJVTkxJTUlURUQiCiAgICAgICAgZWxzZQogICAgICAgICAgICBsaW1pdD0iJHtsaW1pdH0gR0IiCiAgICAgICAgZmkKCiAgICAgICAgcHJpbnRmICIlLTIwcyAlLTE4c1xuIiAiJHVzZXJuYW1lIiAiJGxpbWl0IgogICAgICAgIGZvdW5kPTEKICAgIGRvbmUKCiAgICBpZiBbWyAiJGZvdW5kIiA9PSAiMCIgXV07IHRoZW4KICAgICAgICBlY2hvICJObyBiYW5kd2lkdGggcmVjb3JkcyBmb3VuZC4iCiAgICBmaQp9Cg==' | base64 -d > /opt/csvoidx-manager/modules/bandwidth-view.sh

chmod 644 /opt/csvoidx-manager/modules/*.sh
echo "[OK] SSH administration modules installed."
echo "[OK] Existing network services unchanged."

cat > /opt/csvoidx-manager/admin-menu.sh <<'MENU'
#!/usr/bin/env bash

BASE=/opt/csvoidx-manager/modules

source "$BASE/registry.sh"
source "$BASE/expiry.sh"
source "$BASE/user-list.sh"
source "$BASE/bandwidth-view.sh"

while true; do
    clear
    printf '\033[1;36m'
    echo "========================================"
    echo "       CSVOIDX SSH MANAGER v1.0"
    echo "========================================"
    printf '\033[0m'

    echo " 7. List Managed Users"
    echo "10. View User Bandwidth"
    echo "12. SSH Protocol Status"
    echo "21. WebSocket Service Status"
    echo " 0. Exit"

    read -rp "Select: " opt

    case "$opt" in
        7) csvoidx_list_users ;;
        10) view_user_bandwidth ;;
        12)
            systemctl status ssh --no-pager
            ss -lnt
            ;;
        21)
            systemctl status csvoidx-ws --no-pager
            journalctl -u csvoidx-ws -n 20 --no-pager
            ;;
        0) exit 0 ;;
        *) echo "Invalid option." ;;
    esac

    read -rp "Press Enter to continue..."
done
MENU

chmod 755 /opt/csvoidx-manager/admin-menu.sh

ln -sfn /opt/csvoidx-manager/admin-menu.sh \
    /usr/local/bin/csvoidx-admin

echo "[OK] Manager files installed."
echo "Launch: csvoidx-admin"


# PREMIUM_HEADER
cat > /opt/csvoidx-manager/header.sh <<'HEADER'
#!/usr/bin/env bash

PURPLE='\033[1;35m'
CYAN='\033[1;36m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
RED='\033[1;31m'
RESET='\033[0m'

show_header() {
    clear
    echo -e "${PURPLE}CSVOIDX Manager | v1.0.0 Premium Edition${RESET}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"

    source /etc/os-release
    echo "OS: $PRETTY_NAME"
    echo "Uptime: $(uptime -p)"
    echo "Memory: $(free -m | awk '/Mem:/ {printf "%.1f%% Used", $3/$2*100}')"
    echo "System Load: $(awk '{print $1}' /proc/loadavg)"

    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
}

pause_menu() {
    echo
    read -rp "Press Enter to continue..."
}


HEADER
python3 - <<'PATCH'
from pathlib import Path
p = Path("/opt/csvoidx-manager/admin-menu.sh")
s = p.read_text()
s = s.replace(
    "BASE=/opt/csvoidx-manager/modules",
    "source /opt/csvoidx-manager/header.sh\nBASE=/opt/csvoidx-manager/modules"
)
s = s.replace("    clear\n", "    show_header\n", 1)
p.write_text(s)
PATCH

python3 - <<'PATCH'
from pathlib import Path

p = Path("/opt/csvoidx-manager/admin-menu.sh")
s = p.read_text()

if 'source "$BASE/ssh-users.sh"' not in s:
    s = s.replace(
        'source "$BASE/bandwidth-view.sh"',
        '''source "$BASE/bandwidth-view.sh"
source "$BASE/ssh-users.sh"
source "$BASE/user-edit-delete.sh"
source "$BASE/renew-user.sh"
source "$BASE/lock-user.sh"
source "$BASE/unlock-user.sh"'''
    )

if "1. Create SSH User" not in s:
    s = s.replace(
        '    echo " 7. List Managed Users"',
        '''    echo " 1. Create SSH User"
    echo " 2. Delete SSH User"
    echo " 3. Renew SSH User"
    echo " 4. Lock SSH User"
    echo " 5. Unlock SSH User"
    echo " 6. Edit User Details"
    echo " 7. List Managed Users"'''
    )

    s = s.replace(
        '        7) csvoidx_list_users ;;',
        '''        1) create_ssh_user ;;
        2) delete_ssh_user ;;
        3) renew_ssh_user ;;
        4) lock_ssh_user ;;
        5) unlock_ssh_user ;;
        6) edit_ssh_user ;;
        7) csvoidx_list_users ;;'''
    )

p.write_text(s)
PATCH


python3 - <<'PY'
from pathlib import Path

p = Path("/opt/csvoidx-manager/admin-menu.sh")
s = p.read_text()

if "HTTP Proxy Status" not in s:
    s = s.replace(
        '    echo " 0. Exit"',
        '    echo "23. HTTP Proxy Status"\n'
        '    echo " 0. Exit"'
    )

    s = s.replace(
        '        0) exit 0 ;;',
        '''        23)
            echo "=== HTTP PROXY STATUS ==="
            systemctl status tinyproxy --no-pager
            echo "=== LISTENING PORTS ==="
            ss -lntp | grep tinyproxy || true
            echo "=== RECENT LOGS ==="
            journalctl -u tinyproxy -n 20 --no-pager
            ;;
        0) exit 0 ;;'''
    )

p.write_text(s)
PY

sed -i 's|systemctl status tinyproxy --no-pager|if systemctl cat tinyproxy.service >/dev/null 2>\&1; then systemctl status tinyproxy --no-pager; else echo "Tinyproxy: NOT INSTALLED"; fi|' /opt/csvoidx-manager/admin-menu.sh

# DOMAIN_SETUP_V1
echo
echo "========== DOMAIN CONFIGURATION =========="

while true; do
    read -rp "Enter Your Domain (or 0 to skip): " DOMAIN
    if [[ "$DOMAIN" == "0" ]]; then
        DOMAIN="NOT CONFIGURED"
        break
    fi

    if [[ "$DOMAIN" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*\.[a-zA-Z]{2,}$ ]] &&
       [[ "$DOMAIN" != *..* ]] &&
       getent ahostsv4 "$DOMAIN" >/dev/null; then
        break
    fi

    echo "[ERROR] Invalid domain or DNS not configured."
done

install -d -m 755 /etc/csvoidx
printf '%s\n' "$DOMAIN" > /etc/csvoidx/domain.conf
chmod 644 /etc/csvoidx/domain.conf

echo "[OK] Domain saved: $DOMAIN"
echo "[OK] Domain configuration completed."
echo "Launch: csvoidx-admin"

echo "[INFO] Installing web server dependencies..."

apt-get update
apt-get install -y nginx certbot python3-certbot-nginx ca-certificates

echo "[OK] Web server and SSL tools installed."
echo "[INFO] Manual domain and certificate setup required."


python3 - <<'PATCH'
from pathlib import Path

p = Path("/opt/csvoidx-manager/admin-menu.sh")
s = p.read_text()

s = s.replace(
    "systemctl status csvoidx-ws --no-pager",
    """if systemctl cat csvoidx-ws.service >/dev/null 2>&1; then
                systemctl status csvoidx-ws --no-pager || true
            else
                echo "WebSocket: NOT CONFIGURED"
            fi"""
)

s = s.replace(
    "journalctl -u csvoidx-ws -n 20 --no-pager",
    """if systemctl cat csvoidx-ws.service >/dev/null 2>&1; then
                journalctl -u csvoidx-ws -n 20 --no-pager
            fi"""
)

p.write_text(s)
PATCH

bash -n /opt/csvoidx-manager/admin-menu.sh

echo "========================================"
echo "[OK] CSVOIDX INSTALLATION COMPLETED"
echo "Launch command: csvoidx-admin"
echo "========================================"
