#!/bin/bash

APP_NAME="Wisecow"
APP_URL="https://localhost:4499"
TIMEOUT=10
LOG_FILE="application_health.log"

# -k is for the local self-signed certificate only.
HTTP_STATUS=$(curl -k -s -o /dev/null \
    -w "%{http_code}" \
    --max-time "$TIMEOUT" "$APP_URL")
CURL_EXIT=$?

if [ "$CURL_EXIT" -ne 0 ]
then
    STATUS="DOWN"
    MESSAGE="ALERT: Application is unreachable or not responding"
    EXIT_CODE=1
elif [ "$HTTP_STATUS" = "200" ]
then
    STATUS="UP"
    MESSAGE="Application is working properly"
    EXIT_CODE=0
else
    STATUS="DOWN"
    MESSAGE="ALERT: Unexpected HTTP status $HTTP_STATUS"
    EXIT_CODE=1
fi

{
    echo "======================================"
    echo "     APPLICATION HEALTH REPORT"
    echo "======================================"
    echo "Date        : $(date)"
    echo "Application : $APP_NAME"
    echo "URL         : $APP_URL"
    echo "HTTP Status : $HTTP_STATUS"
    echo "Status      : $STATUS"
    echo "$MESSAGE"
    echo "======================================"
    echo ""
} | tee -a "$LOG_FILE"

exit "$EXIT_CODE"