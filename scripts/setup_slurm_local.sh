#!/usr/bin/env bash
set -euo pipefail

# Configure and start a minimal single-node Slurm + Munge instance in WSL2 Ubuntu.
# Run with sudo: sudo bash scripts/setup_slurm_local.sh

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run this script with sudo: sudo bash scripts/setup_slurm_local.sh" >&2
  exit 1
fi

HOST_SHORT="$(hostname -s)"
CPUS="$(nproc)"
# Leave headroom below total RAM so slurmd never marks the node invalid
REAL_MEM_MB="$(awk '/MemTotal:/ {printf "%d", ($2 / 1024) * 0.90}' /proc/meminfo)"

mkdir -p /etc/slurm /var/spool/slurmctld /var/spool/slurmd /var/log/slurm /run/munge
chown -R slurm:slurm /var/spool/slurmctld /var/spool/slurmd /var/log/slurm 2>/dev/null || true
chown -R munge:munge /run/munge /etc/munge /var/lib/munge /var/log/munge 2>/dev/null || true
chmod 0755 /run/munge

if [[ ! -f /etc/munge/munge.key ]]; then
  create-munge-key -f
fi
chown munge:munge /etc/munge/munge.key
chmod 0400 /etc/munge/munge.key

cat > /etc/slurm/slurm.conf <<EOF
ClusterName=local-hpc-lab
SlurmctldHost=${HOST_SHORT}
MpiDefault=none
ProctrackType=proctrack/linuxproc
ReturnToService=2
SlurmctldPidFile=/run/slurm/slurmctld.pid
SlurmctldPort=6817
SlurmdPidFile=/run/slurm/slurmd.pid
SlurmdPort=6818
SlurmdSpoolDir=/var/spool/slurmd
SlurmUser=slurm
StateSaveLocation=/var/spool/slurmctld
SwitchType=switch/none
TaskPlugin=task/none
InactiveLimit=0
KillWait=30
MinJobAge=300
SlurmctldTimeout=120
SlurmdTimeout=300
Waittime=0
SchedulerType=sched/backfill
SelectType=select/cons_tres
SelectTypeParameters=CR_Core_Memory
JobCompType=jobcomp/none
JobAcctGatherType=jobacct_gather/none
SlurmctldDebug=info
SlurmctldLogFile=/var/log/slurm/slurmctld.log
SlurmdDebug=info
SlurmdLogFile=/var/log/slurm/slurmd.log

NodeName=${HOST_SHORT} CPUs=${CPUS} RealMemory=${REAL_MEM_MB} State=UNKNOWN
PartitionName=local Nodes=${HOST_SHORT} Default=YES MaxTime=INFINITE State=UP
EOF

cat > /etc/slurm/cgroup.conf <<'EOF'
CgroupPlugin=disabled
EOF

# Start munge, slurmctld, slurmd (works with or without systemd in WSL2)
pkill -x slurmd 2>/dev/null || true
pkill -x slurmctld 2>/dev/null || true
pkill -x munged 2>/dev/null || true
sleep 1

install -d -o munge -g munge -m 0755 /run/munge
install -d -o slurm -g slurm -m 0755 /run/slurm

su -s /bin/sh munge -c "/usr/sbin/munged --force"
/usr/sbin/slurmctld
/usr/sbin/slurmd || tail -n 20 /var/log/slurm/slurmd.log
sleep 2

scontrol update NodeName="${HOST_SHORT}" State=RESUME 2>/dev/null || true
sinfo
if ! pgrep -x slurmd >/dev/null; then
  echo "=== slurmd did not stay up; last log lines ===" >&2
  tail -n 20 /var/log/slurm/slurmd.log >&2
  exit 1
fi
