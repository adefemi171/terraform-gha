#!/bin/bash
# User data of the NAT instance (nat-instance.tf), rendered by Terraform. On
# the first boot it installs nat-instance as a service that runs on every boot;
# if nat-instance fails, the instance powers off and the auto scaling group
# replaces it.
set -euo pipefail
trap 'shutdown -h now' ERR
for _ in 1 2 3; do dnf install -y iptables-nft && break; sleep 10; done
command -v iptables >/dev/null
# No SSH: SSM gives a shell when one is needed.
systemctl disable --now sshd.service || true

# networkd must leave nat-instance's routes alone when it reconfigures a link.
mkdir -p /etc/systemd/networkd.conf.d
printf '[Network]\nManageForeignRoutes=no\nManageForeignRoutingPolicyRules=no\n' \
    > /etc/systemd/networkd.conf.d/nat-instance.conf
systemctl restart systemd-networkd

cat > /usr/local/sbin/nat-instance <<'SCRIPT'
#!/bin/bash
# Attach the fixed interface the private route table points at (the VPC
# side), then forward the VPC's traffic out of the instance's own interface
# (the internet side) behind its public address.
set -euo pipefail
region='${region}' interface='${interface}' vpc='${vpc_cidr}'
inner_mac="$(printf '%s' '${mac}' | tr 'A-F' 'a-f')"

token="$(curl -sf -X PUT -H 'X-aws-ec2-metadata-token-ttl-seconds: 300' http://169.254.169.254/latest/api/token)"
imds() { curl -sf -H "X-aws-ec2-metadata-token: $token" "http://169.254.169.254/latest/meta-data/$1"; }
device() { ip -o link | awk -v mac="$1" 'index(tolower($0), mac) { sub(/:$/, "", $2); print $2; exit }'; }

instance="$(imds instance-id)"
outer="$(device "$(imds mac | tr 'A-F' 'a-f')")"
inner="$(device "$inner_mac")"
if [ -z "$inner" ]; then
    # The instance this one replaces may still hold the interface.
    for _ in $(seq 60); do
        aws ec2 attach-network-interface --region "$region" --instance-id "$instance" \
            --network-interface-id "$interface" --device-index 1 --output text && break
        sleep 10
    done
    for _ in $(seq 60); do
        inner="$(device "$inner_mac")"
        [ -z "$inner" ] || break
        sleep 2
    done
fi
[ -n "$inner" ] && [ -n "$outer" ] || { echo "no interface for $interface" >&2; exit 1; }
ip link set "$inner" up
gateway="$(ip -4 route show default dev "$outer" | awk '{ print $3; exit }')"
[ -n "$gateway" ] || { echo "no default route on $outer" >&2; exit 1; }

sysctl -qw net.ipv4.ip_forward=1 net.ipv4.conf.all.rp_filter=0 \
    "net.ipv4.conf.$inner.rp_filter=0" "net.ipv4.conf.$outer.rp_filter=0"
# Out to the internet through the internet side; replies back to the VPC
# through the VPC side, whose source/destination check is off.
ip route replace default via "$gateway" dev "$outer" metric 1
# ec2-net-utils reloads networkd every minute or two, which drops a route
# added by hand, so the VPC route is part of the inner link's networkd
# configuration as well. No reload here: it would take the links down while
# this script runs; the next ec2-net-utils reload picks the file up.
ip route replace "$vpc" via "$gateway" dev "$inner"
mkdir -p "/etc/systemd/network/70-$inner.network.d"
printf '[Route]\nDestination=%s\nGateway=%s\n' "$vpc" "$gateway" \
    > "/etc/systemd/network/70-$inner.network.d/nat-instance.conf"

iptables -P FORWARD DROP
add() { local table="$1"; shift; iptables -t "$table" -C "$@" 2>/dev/null || iptables -t "$table" -A "$@"; }
add nat POSTROUTING -s "$vpc" -o "$outer" -j MASQUERADE
add filter FORWARD -i "$inner" -o "$outer" -s "$vpc" -j ACCEPT
add filter FORWARD -i "$outer" -o "$inner" -d "$vpc" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
echo "forwarding $vpc from $inner out of $outer"
SCRIPT
chmod 0755 /usr/local/sbin/nat-instance

cat > /etc/systemd/system/nat-instance.service <<'UNIT'
[Unit]
Description=NAT instance: forward the VPC's traffic
Wants=network-online.target
After=network-online.target
FailureAction=poweroff

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/nat-instance

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now nat-instance.service
