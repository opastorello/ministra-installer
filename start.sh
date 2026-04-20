#!/bin/bash
service mysql start
service memcached start
service apache2 start

echo ""
echo "=========================================="
echo "  Ministra TV Platform 5.6.10"
echo "=========================================="
echo ""
echo "  Admin Panel:  http://localhost/stalker_portal/server/adm/"
echo "  Classic UI:   http://localhost/stalker_portal/c/"
echo "  Login:        admin / 1"
echo ""
cat /root/ministra_credentials.txt 2>/dev/null
echo ""
echo "=========================================="

exec nginx -g "daemon off;"
