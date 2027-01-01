#!/bin/bash
exec setpriv --regid=65534 --clear-groups /opt/pw-browsers/chromium-1243/chrome-linux64/chrome "$@"
