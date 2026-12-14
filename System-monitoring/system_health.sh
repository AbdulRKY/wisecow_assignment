#!/bin/bash
export LC_ALL=C

CPU_THRESHOLD=80
MEMORY_THRESHOLD=80
DISK_THRESHOLD=80
PROCESS_THRESHOLD=300
LOG_FILE="system_health.log"

CPU_USAGE=$(top -bn2 -d 1 | awk '/%Cpu/ {idle=$8} END {if (idle != "") printf "%.1f", 100-idle}')
MEMORY_USAGE=$(free | awk '/Mem:/ {printf "%.1f", ($2-$7)/$2*100}')
DISK_USAGE=$(df -P / | awk 'NR==2 {print $5}' | tr -d '%')
PROCESS_COUNT=$(ps -e --no-headers | wc -l)

check_health() {
    local NAME="$1"
    local USAGE="$2"
    local THRESHOLD="$3"
    local UNIT="$4"

    echo "$NAME Usage : ${USAGE}${UNIT}"
    if [[ ! "$USAGE" =~ ^[0-9]+([.][0-9]+)?$ ]]
    then
        echo "$NAME Status : UNKNOWN"
        echo "ALERT: Unable to collect $NAME metric"
    elif awk -v usage="$USAGE" -v limit="$THRESHOLD" \
        'BEGIN {exit !(usage > limit)}'
    then
        echo "$NAME Status : CRITICAL"
        echo "ALERT: $NAME exceeded ${THRESHOLD}${UNIT}"
    else
        echo "$NAME Status : NORMAL"
    fi
    echo "--------------------------------"
}

{
    echo "================================"
    echo "     SYSTEM HEALTH REPORT"
    echo "================================"
    echo "Date     : $(date)"
    echo "Hostname : $(hostname)"
    echo "Uptime   : $(uptime -p)"
    echo "--------------------------------"
    check_health "CPU" "$CPU_USAGE" "$CPU_THRESHOLD" "%"
    check_health "Memory" "$MEMORY_USAGE" "$MEMORY_THRESHOLD" "%"
    check_health "Disk" "$DISK_USAGE" "$DISK_THRESHOLD" "%"
    check_health "Process Count" "$PROCESS_COUNT" "$PROCESS_THRESHOLD" ""
    echo "Top 5 CPU Consuming Processes:"
    ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 6
    echo "================================"
    echo "Health Check Completed"
    echo "================================"
    echo ""
} | tee -a "$LOG_FILE"